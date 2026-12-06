using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.Entities;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers;

[Authorize(Roles = "Cliente")]
public sealed class CuentaClienteController : Controller
{
    private readonly ClienteCuentaRepository _clientes;
    private readonly ClienteComprasRepository _compras;
    private readonly IPasswordHasher<UsuarioRecord> _hasher;
    private readonly ILogger<CuentaClienteController> _logger;

    public CuentaClienteController(
        ClienteCuentaRepository clientes,
        ClienteComprasRepository compras,
        IPasswordHasher<UsuarioRecord> hasher,
        ILogger<CuentaClienteController> logger)
    {
        _clientes = clientes;
        _compras = compras;
        _hasher = hasher;
        _logger = logger;
    }

    [HttpGet]
    [AllowAnonymous]
    public IActionResult Registrar()
    {
        if (User.Identity?.IsAuthenticated == true)
            return RedirectToAction("Index", "Home");
        return View(new RegistroClienteViewModel());
    }

    [HttpPost]
    [AllowAnonymous]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Registrar(RegistroClienteViewModel modelo)
    {
        if (User.Identity?.IsAuthenticated == true)
            return BadRequest("Cierre la sesión actual antes de registrar una nueva cuenta.");

        string identificacion = modelo.NumeroIdentificacion?.Trim() ?? string.Empty;
        if (modelo.TipoIdentificacion == "Cedula" &&
            !FormatosIdentidadContacto.CedulaValida(identificacion))
            ModelState.AddModelError(nameof(modelo.NumeroIdentificacion),
                "La cédula física debe tener 9 dígitos y comenzar entre 1 y 9.");

        if (modelo.TipoIdentificacion == "DIMEX" &&
            !FormatosIdentidadContacto.DimexValido(identificacion))
            ModelState.AddModelError(nameof(modelo.NumeroIdentificacion),
                "El DIMEX debe tener 11 o 12 dígitos e iniciar con 1.");

        if (!modelo.AceptaTratamiento)
            ModelState.AddModelError(nameof(modelo.AceptaTratamiento),
                "Debe aceptar el tratamiento de datos indicado.");

        if (!ModelState.IsValid)
            return View(modelo);

        try
        {
            string usuario = modelo.NombreUsuario.Trim();
            string hash = _hasher.HashPassword(
                new UsuarioRecord { NombreUsuario = usuario }, modelo.Clave);
            modelo.NumeroIdentificacion = FormatosIdentidadContacto.NormalizarIdentificacion(identificacion);
            modelo.Telefono = FormatosIdentidadContacto.NormalizarTelefonoCR(modelo.Telefono);
            await _clientes.RegistrarAsync(modelo, hash);
            TempData["Exito"] = "Cuenta de cliente creada. Puede iniciar sesión.";
            return RedirectToAction("Login", "Account");
        }
        catch (InvalidOperationException ex)
        {
            ModelState.AddModelError(string.Empty, ex.Message);
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            ModelState.AddModelError(string.Empty, "Ya existe un usuario o cliente con esos datos.");
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "No fue posible registrar al cliente.");
            ModelState.AddModelError(string.Empty, "No se pudo completar el registro. Intente nuevamente.");
        }

        modelo.Clave = string.Empty;
        modelo.ConfirmacionClave = string.Empty;
        ModelState.Remove(nameof(modelo.Clave));
        ModelState.Remove(nameof(modelo.ConfirmacionClave));
        return View(modelo);
    }

    [HttpGet]
    public async Task<IActionResult> MiCuenta()
    {
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int id) || id <= 0)
            return Forbid();

        var cuenta = await _clientes.ObtenerMiCuentaAsync(id);
        if (cuenta is null) return CuentaSinVinculo();
        return View(cuenta);
    }

    [HttpGet]
    public async Task<IActionResult> Catalogo()
    {
        if (!Actor(out int usuarioId)) return Forbid();
        if (await _clientes.ObtenerMiCuentaAsync(usuarioId) is null)
            return CuentaSinVinculo();
        try
        {
            return View(new ClienteCatalogoPaginaViewModel
            {
                Productos = await _compras.CatalogoAsync(),
                Pedidos = await _compras.MisComprasAsync(usuarioId),
                ImpuestoPct = _compras.ImpuestoPct
            });
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "No se pudo cargar el catálogo del cliente.");
            ViewData["Error"] = "No se pudo cargar el catálogo y los pedidos. Revise la migración de integración.";
            return View(new ClienteCatalogoPaginaViewModel { DatosDisponibles = false });
        }
    }

    [HttpGet]
    public async Task<IActionResult> DetalleCompra(int id)
    {
        if (!Actor(out int actor)) return Forbid();
        if (id <= 0) return NotFound();
        try
        {
            var compra = await _compras.DetallePropioAsync(actor, id);
            return compra is null ? NotFound() : PartialView("_DetalleCompra", compra);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error al consultar compra {VentaId}.", id);
            return StatusCode(500, "No fue posible consultar el pedido.");
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> RegistrarCompra([Bind(Prefix = "Formulario")] CompraClienteFormulario form)
    {
        if (!Actor(out int actor)) return Forbid();
        if (!ModelState.IsValid)
            return BadRequest(new { exito = false, error = "Verifique los productos y las cantidades." });
        try
        {
            int id = await _compras.CrearPedidoAsync(actor, form.Lineas);
            return Json(new { exito = true, id, mensaje = "Pedido pendiente registrado. Confirme el pago desde el detalle." });
        }
        catch (InvalidOperationException ex) { return BadRequest(new { exito = false, error = ex.Message }); }
        catch (Exception ex)
        {
            _logger.LogError(ex, "No se pudo registrar pedido de cliente.");
            await ErrorBitacoraAsync(actor, "REGISTRAR_COMPRA", ex);
            return StatusCode(500, new { exito = false, error = "No fue posible registrar el pedido." });
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> PagarCompra(int id, string metodoPago)
    {
        if (!Actor(out int actor)) return Forbid();
        try
        {
            await _compras.ConfirmarPagoDemoAsync(actor, id, metodoPago);
            return Json(new { exito = true, id, mensaje = "Pago de demostración confirmado; comprobante generado." });
        }
        catch (InvalidOperationException ex) { return BadRequest(new { exito = false, error = ex.Message }); }
        catch (SqlException ex)
        {
            _logger.LogWarning(ex, "Fallo al confirmar pago de demostración {VentaId}.", id);
            await ErrorBitacoraAsync(actor, "PAGAR_COMPRA", ex);
            return BadRequest(new { exito = false, error = ex.Number switch
            {
                51038 => "Existencias insuficientes.",
                51036 => "Un artículo ya no puede venderse.",
                51022 or 51023 => "Este pedido ya no está pendiente.",
                _ => "No se pudo confirmar el pago."
            } });
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error al confirmar compra {VentaId}.", id);
            await ErrorBitacoraAsync(actor, "PAGAR_COMPRA", ex);
            return StatusCode(500, new { exito = false, error = "No se pudo confirmar el pago." });
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> AnularCompra(int id)
    {
        if (!Actor(out int actor)) return Forbid();
        try
        {
            await _compras.AnularPendienteAsync(actor, id);
            return Json(new { exito = true, id, mensaje = "Pedido pendiente anulado." });
        }
        catch (InvalidOperationException ex) { return BadRequest(new { exito = false, error = ex.Message }); }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error al anular compra {VentaId}.", id);
            await ErrorBitacoraAsync(actor, "ANULAR_COMPRA", ex);
            return StatusCode(500, new { exito = false, error = "No se pudo anular el pedido." });
        }
    }

    private IActionResult CuentaSinVinculo()
    {
        Response.StatusCode = 403;
        return View("SinVinculacion");
    }

    private bool Actor(out int id) =>
        int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out id) && id > 0;

    private async Task ErrorBitacoraAsync(int actor, string accion, Exception ex)
    {
        try { await _compras.RegistrarErrorAsync(actor, accion, ex); }
        catch (Exception fallo) { _logger.LogError(fallo, "No fue posible auditar el error de compra."); }
    }
}
