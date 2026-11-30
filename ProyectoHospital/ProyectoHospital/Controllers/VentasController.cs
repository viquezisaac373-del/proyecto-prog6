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

    [HttpGet]
    public async Task<IActionResult> Index()
    {
        try { return View(await _repo.ListarAsync()); }
        catch (Exception ex)
        {
            _log.LogError(ex, "Fallo de consulta de ventas.");
            ViewData["Error"] = "No fue posible consultar las ventas.";
            return View(new List<VentaResumen>());
        }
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
        {
            TempData["Error"] = "Verifique el identificador del producto y el precio indicado.";
            return RedirectToAction(nameof(Productos));
        }
        try
        {
            await _repo.ConfigurarProductoAsync(form, actor);
            TempData["Exito"] = "Configuración de venta actualizada. Las existencias no se modificaron.";
        }
        catch (InvalidOperationException ex) { TempData["Error"] = ex.Message; }
        catch (Exception ex)
        {
            _log.LogError(ex, "Error al configurar producto #{ProductoId}", form.InventarioId);
            await AuditarErrorAsync(actor, "CONFIGURAR_PRODUCTO_VENTA", ex);
            TempData["Error"] = "No se pudo actualizar el producto.";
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
        return View(await FormularioAsync(form));
    }

    [HttpGet]
    public async Task<IActionResult> Detalle(int id)
    {
        if (id < 1) return NotFound();
        try
        {
            var venta = await _repo.DetalleAsync(id);
            return venta is null ? NotFound() : View(venta);
        }
        catch (Exception ex)
        {
            _log.LogError(ex, "No se pudo consultar venta {VentaId}.", id);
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
            TempData["Exito"] = "Pago registrado, comprobante interno generado e inventario descontado.";
        }
        catch (InvalidOperationException ex) { TempData["Error"] = ex.Message; }
        catch (SqlException ex)
        {
            _log.LogWarning(ex, "Error al confirmar venta {VentaId}.", id);
            await AuditarErrorAsync(actor, "COBRAR_VENTA", ex);
            TempData["Error"] = ex.Number switch
            {
                51038 => "No hay existencias suficientes.",
                51036 => "La venta contiene productos inactivos, no vendibles o vencidos.",
                51037 => "Ya hay salidas de inventario vinculadas a esta venta.",
                51022 or 51023 => "Esta venta ya no está pendiente.",
                _ => "No se pudo confirmar la venta. Compruebe la configuración de facturación en SQL Server."
            };
        }
        catch (Exception ex)
        {
            _log.LogError(ex, "Fallo al confirmar venta.");
            await AuditarErrorAsync(actor, "COBRAR_VENTA", ex);
            TempData["Error"] = "No se pudo confirmar el pago.";
        }
        return RedirectToAction(nameof(Detalle), new { id });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Anular(int id)
    {
        if (!Actor(out int actor)) return Forbid();
        try { await _repo.AnularAsync(id, actor); TempData["Exito"] = "Pedido pendiente anulado."; }
        catch (InvalidOperationException ex) { TempData["Error"] = ex.Message; }
        catch (Exception ex) { _log.LogError(ex, "Error al anular venta."); await AuditarErrorAsync(actor, "ANULAR_VENTA", ex); TempData["Error"] = "No se pudo anular."; }
        return RedirectToAction(nameof(Detalle), new { id });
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
