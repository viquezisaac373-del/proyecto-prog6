using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers;
public static class RolesMedicamentos
{
    public const string Consulta = "Administrador,Medico,Médico,Secretaria";
    public const string Escritura = "Administrador";
    public const string CambioEstado = "Administrador";
}

[Authorize(Roles = RolesMedicamentos.Consulta)]
public sealed class MedicamentosController : Controller
{
    private static readonly string[] ViasHabituales =
    {
        "Oral", "Intravenosa", "Intramuscular", "Subcutánea", "Tópica", "Oftálmica",
        "Ótica", "Nasal", "Inhalatoria", "Sublingual", "Rectal", "Vaginal"
    };

    private readonly MedicamentosRepository _repo;
    private readonly ILogger<MedicamentosController> _logger;

    public MedicamentosController(MedicamentosRepository repo, ILogger<MedicamentosController> logger)
    {
        _repo = repo;
        _logger = logger;
    }

    [HttpGet]
    public async Task<IActionResult> Index(
        string? q, string? estado = "todos", string? receta = "todos", bool bajoMinimo = false)
    {
        string estadoValido = estado is "inactivos" or "todos" ? estado : "activos";
        string recetaValida = receta is "si" or "no" ? receta : "todos";

        var vm = new MedicamentosIndexViewModel
        {
            Texto = q,
            Estado = estadoValido,
            Receta = recetaValida,
            BajoMinimo = bajoMinimo,
            PuedeCrear = PuedeEscribir(),
            PuedeEditar = PuedeEscribir()
        };

        bool? activo = estadoValido switch { "activos" => true, "inactivos" => false, _ => null };
        bool? requiereReceta = recetaValida switch { "si" => true, "no" => false, _ => null };

        try
        {
            vm.Resultados = await _repo.BuscarAsync(q, activo, requiereReceta, bajoMinimo);
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al buscar medicamentos");
            ModelState.AddModelError(string.Empty, "No se pudo consultar el catálogo de medicamentos.");
        }

        return View(vm);
    }

    [HttpGet]
    public async Task<IActionResult> Detalle(int id)
    {
        try
        {
            var medicamento = await _repo.ObtenerAsync(id);
            if (medicamento is null) return NotFound();

            return View(new MedicamentoDetalleViewModel
            {
                Medicamento = medicamento,
                Uso = await _repo.ObtenerUsoAsync(id),
                PuedeEditar = PuedeEscribir(),
                PuedeCambiarEstado = User.IsInRole("Administrador")
            });
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al consultar medicamento #{Id}", id);
            TempData["Error"] = "No se pudo consultar el medicamento.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpGet]
    [Authorize(Roles = RolesMedicamentos.Escritura)]
    public async Task<IActionResult> Crear() =>
        await VistaFormularioAsync(new MedicamentoFormViewModel());

    [HttpPost]
    [ValidateAntiForgeryToken]
    [Authorize(Roles = RolesMedicamentos.Escritura)]
    public async Task<IActionResult> Crear(MedicamentoFormViewModel form)
    {
        if (!ModelState.IsValid) return await VistaFormularioAsync(form);
        if (!TryActor(out int actor)) return Forbid();

        try
        {
            int id = await _repo.CrearAsync(form, actor);
            TempData["Exito"] = $"Medicamento #{id} registrado correctamente.";
            return RedirectToAction(nameof(Detalle), new { id });
        }
        catch (InvalidOperationException ex)
        {
            ModelState.AddModelError(string.Empty, ex.Message);
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al registrar medicamento");
            ModelState.AddModelError(string.Empty, "No se pudo registrar el medicamento.");
        }

        return await VistaFormularioAsync(form);
    }

    [HttpGet]
    [Authorize(Roles = RolesMedicamentos.Escritura)]
    public async Task<IActionResult> Editar(int id)
    {
        try
        {
            var m = await _repo.ObtenerAsync(id);
            if (m is null) return NotFound();

            return await VistaFormularioAsync(new MedicamentoFormViewModel
            {
                Id = m.MedicamentoId,
                Huella = m.Huella,
                Nombre = m.Nombre,
                Codigo = m.Codigo,
                Descripcion = m.Descripcion,
                Presentacion = m.Presentacion,
                ViaAdministracion = m.ViaAdministracion,
                FrecuenciaHoras = m.FrecuenciaHoras,
                IndicacionesUso = m.IndicacionesUso,
                Restricciones = m.Restricciones,
                RequiereReceta = m.RequiereReceta,
                StockMinimo = m.StockMinimo,
                PrecioVenta = m.PrecioVenta,
                Vendible = m.Vendible,
                FechaVencimiento = m.FechaVencimiento
            });
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al abrir edición de medicamento #{Id}", id);
            TempData["Error"] = "No se pudo cargar el medicamento.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [Authorize(Roles = RolesMedicamentos.Escritura)]
    public async Task<IActionResult> Editar(int id, MedicamentoFormViewModel form)
    {
        form.Id = id; // la ruta manda, no el campo oculto
        if (!ModelState.IsValid) return await VistaFormularioAsync(form);
        if (!TryActor(out int actor)) return Forbid();

        try
        {
            await _repo.ActualizarAsync(form, actor);
            TempData["Exito"] = "Cambios guardados correctamente.";
            return RedirectToAction(nameof(Detalle), new { id });
        }
        catch (KeyNotFoundException ex)
        {
            TempData["Error"] = ex.Message;
            return RedirectToAction(nameof(Index));
        }
        catch (InvalidOperationException ex)
        {
            ModelState.AddModelError(string.Empty, ex.Message);
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al editar medicamento #{Id}", id);
            ModelState.AddModelError(string.Empty, "No se pudieron guardar los cambios.");
        }

        return await VistaFormularioAsync(form);
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [Authorize(Roles = RolesMedicamentos.CambioEstado)]
    public async Task<IActionResult> CambiarEstado(int id, bool activar)
    {
        if (!TryActor(out int actor)) return Forbid();

        try
        {
            await _repo.CambiarEstadoAsync(id, activar, actor);
            TempData["Exito"] = activar ? "Medicamento reactivado." : "Medicamento desactivado.";
        }
        catch (KeyNotFoundException ex)
        {
            TempData["Error"] = ex.Message;
            return RedirectToAction(nameof(Index));
        }
        catch (InvalidOperationException ex)
        {
            TempData["Error"] = ex.Message;
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al cambiar estado de medicamento #{Id}", id);
            TempData["Error"] = "No se pudo cambiar el estado del medicamento.";
        }

        return RedirectToAction(nameof(Detalle), new { id });
    }

    private bool PuedeEscribir() => User.IsInRole("Administrador");

    private bool TryActor(out int usuarioId) =>
        int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out usuarioId)
        && usuarioId > 0;

    private async Task<IActionResult> VistaFormularioAsync(MedicamentoFormViewModel form)
    {
        var vias = new List<string>(ViasHabituales);
        try
        {
            foreach (var via in await _repo.ListarViasAsync())
                if (!vias.Contains(via, StringComparer.OrdinalIgnoreCase))
                    vias.Add(via);
        }
        catch (SqlException ex)
        {
            _logger.LogWarning(ex, "No se pudieron cargar las vías de administración");
        }

        form.ViasSugeridas = vias;
        return View("Formulario", form);
    }
}