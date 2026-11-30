using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers;

[Authorize(Roles = "Administrador,Secretaria,Recepcion")]
public sealed class VentasController : Controller
{
    private readonly VentaRepository _repo;
    private readonly ILogger<VentasController> _log;
    public VentasController(VentaRepository repo, ILogger<VentasController> log) { _repo = repo; _log = log; }

    // Un único panel MVC: las operaciones se presentan en ventanas modales Bootstrap.
    [HttpGet]
    public async Task<IActionResult> Index()
    {
        var panel = new VentasPanelViewModel();
        try
        {
            panel.Ventas = await _repo.ListarAsync();
            panel.NuevaVenta = await FormularioAsync(new VentaNuevaViewModel());
            if (User.IsInRole("Administrador"))
                panel.Inventario = await _repo.ListarConfiguracionProductosAsync();
        }
        catch (Exception ex)
        {
            _log.LogError(ex, "Fallo al consultar el panel de ventas.");
            ViewData["Error"] = "No fue posible cargar todos los datos de ventas. Revise la conexión e intente nuevamente.";
            panel.DatosDisponibles = false;
        }
        return View(panel);
    }

    [HttpGet]
    [Authorize(Roles = "Administrador")]
    public async Task<IActionResult> Productos()
    {
        try { return View(await _repo.ListarConfiguracionProductosAsync()); }
        catch (Exception ex)
        {
            _log.LogError(ex, "No fue posible consultar la configuración del catálogo.");
            TempData["Error"] = "No fue posible consultar los productos del inventario.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    [Authorize(Roles = "Administrador")]
    public async Task<IActionResult> ConfigurarProducto(ConfigurarProductoVentaViewModel form)
    {
        if (!Actor(out int actor)) return Forbid();
        if (!ModelState.IsValid)
            return ErrorOperacion("Verifique el identificador del producto y el precio indicado.", nameof(Productos));
        try
        {
            await _repo.ConfigurarProductoAsync(form, actor);
            const string mensaje = "Configuración actualizada sin alterar existencias.";
            if (EsPeticionModal()) return Json(new { exito = true, mensaje });
            TempData["Exito"] = mensaje;
        }
        catch (InvalidOperationException ex) { return ErrorOperacion(ex.Message, nameof(Productos)); }
        catch (Exception ex)
        {
            _log.LogError(ex, "Error al configurar producto #{ProductoId}", form.InventarioId);
            await AuditarErrorAsync(actor, "CONFIGURAR_PRODUCTO_VENTA", ex);
            return ErrorOperacion("No se pudo actualizar el producto.", nameof(Productos));
        }
        return RedirectToAction(nameof(Productos));
    }

    [HttpGet]
    public async Task<IActionResult> Nueva() => View(await FormularioAsync(new VentaNuevaViewModel()));

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Nueva([Bind(Prefix = "Formulario")] VentaNuevaViewModel form)
    {
        if (ModelState.IsValid)
        {
            if (!Actor(out int actor)) return Forbid();
            try
            {
                int id = await _repo.CrearAsync(form, actor, User.IsInRole("Administrador"));
                if (EsPeticionModal()) return Json(new { exito = true, id, mensaje = "Pedido registrado pendiente de pago." });
                TempData["Exito"] = $"Pedido #{id} registrado pendiente de pago; aún no descuenta inventario.";
                return RedirectToAction(nameof(Detalle), new { id });
            }
            catch (InvalidOperationException ex) { ModelState.AddModelError("", ex.Message); }
            catch (Exception ex)
            {
                _log.LogError(ex, "Error al registrar venta.");
                await AuditarErrorAsync(actor, "CREAR_VENTA", ex);
                ModelState.AddModelError("", "No se pudo registrar el pedido. Revise los datos e intente nuevamente.");
            }
        }
        if (EsPeticionModal())
        {
            var mensaje = string.Join(" ", ModelState.Values
                .SelectMany(v => v.Errors).Select(x => x.ErrorMessage).Where(x => !string.IsNullOrWhiteSpace(x)));
            return BadRequest(new { exito = false, error = string.IsNullOrWhiteSpace(mensaje)
                ? "Verifique los datos del pedido." : mensaje });
        }
        return View(await FormularioAsync(form));
    }

    [HttpGet]
    public async Task<IActionResult> Detalle(int id)
    {
        if (id < 1) return NotFound();
        try
        {
            var venta = await _repo.DetalleAsync(id);
            if (venta is null) return NotFound();
            return EsPeticionModal() ? PartialView("_DetalleVentaModal", venta) : View(venta);
        }
        catch (Exception ex)
        {
            _log.LogError(ex, "No se pudo consultar venta {VentaId}.", id);
            if (EsPeticionModal()) return StatusCode(500, "No se pudo consultar el pedido.");
            TempData["Error"] = "No se pudo consultar la venta.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Cobrar(int id, string metodoPago)
    {
        if (!Actor(out int actor)) return Forbid();
        try
        {
            await _repo.CobrarAsync(id, metodoPago, actor);
            const string mensaje = "Pago recibido registrado, comprobante interno generado e inventario descontado.";
            if (EsPeticionModal()) return Json(new { exito = true, id, mensaje });
            TempData["Exito"] = mensaje;
        }
        catch (InvalidOperationException ex) { return ErrorOperacion(ex.Message, nameof(Detalle), id); }
        catch (SqlException ex)
        {
            _log.LogWarning(ex, "Error al confirmar venta {VentaId}.", id);
            await AuditarErrorAsync(actor, "COBRAR_VENTA", ex);
            var mensaje = ex.Number switch
            {
                51038 => "No hay existencias suficientes.",
                51036 => "La venta contiene productos inactivos, no vendibles o vencidos.",
                51037 => "Ya hay salidas de inventario vinculadas a esta venta.",
                51022 or 51023 => "Esta venta ya no está pendiente.",
                _ => "No se pudo confirmar la venta. Revise el procedimiento de SQL Server."
            };
            return ErrorOperacion(mensaje, nameof(Detalle), id);
        }
        catch (Exception ex)
        {
            _log.LogError(ex, "Fallo al confirmar venta {VentaId}.", id);
            await AuditarErrorAsync(actor, "COBRAR_VENTA", ex);
            return ErrorOperacion("No se pudo confirmar el pago.", nameof(Detalle), id);
        }
        return RedirectToAction(nameof(Detalle), new { id });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Anular(int id)
    {
        if (!Actor(out int actor)) return Forbid();
        try
        {
            await _repo.AnularAsync(id, actor);
            const string mensaje = "Pedido pendiente anulado sin descontar inventario.";
            if (EsPeticionModal()) return Json(new { exito = true, id, mensaje });
            TempData["Exito"] = mensaje;
        }
        catch (InvalidOperationException ex) { return ErrorOperacion(ex.Message, nameof(Detalle), id); }
        catch (Exception ex)
        {
            _log.LogError(ex, "Error al anular venta {VentaId}.", id);
            await AuditarErrorAsync(actor, "ANULAR_VENTA", ex);
            return ErrorOperacion("No se pudo anular el pedido.", nameof(Detalle), id);
        }
        return RedirectToAction(nameof(Detalle), new { id });
    }

    private bool EsPeticionModal() =>
        string.Equals(Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest",
            StringComparison.OrdinalIgnoreCase);

    private IActionResult ErrorOperacion(string mensaje, string accion, int? id = null)
    {
        if (EsPeticionModal()) return BadRequest(new { exito = false, error = mensaje });
        TempData["Error"] = mensaje;
        return RedirectToAction(accion, id.HasValue ? new { id } : null);
    }

    private async Task AuditarErrorAsync(int actor, string accion, Exception ex)
    {
        try { await _repo.RegistrarErrorAsync(actor, accion, ex); }
        catch (Exception falloBitacora)
        {
            _log.LogError(falloBitacora, "No fue posible registrar el error de ventas en BitacoraErrores.");
        }
    }

    private bool Actor(out int id) =>
        int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out id) && id > 0;

    private async Task<VentaNuevaPaginaViewModel> FormularioAsync(VentaNuevaViewModel form)
    {
        var empleados = await _repo.EmpleadosAsync();
        if (!User.IsInRole("Administrador"))
        {
            int? propio = Actor(out int actor) ? await _repo.EmpleadoDeUsuarioAsync(actor) : null;
            empleados = propio.HasValue
                ? empleados.Where(x => x.Id == propio.Value).ToList()
                : new List<OpcionVenta>();
            if (empleados.Count == 1) form.EmpleadoId = empleados[0].Id;
        }
        return new VentaNuevaPaginaViewModel
        {
            Formulario = form,
            Clientes = await _repo.ClientesAsync(),
            Empleados = empleados,
            Productos = await _repo.ProductosAsync()
        };
    }
}
