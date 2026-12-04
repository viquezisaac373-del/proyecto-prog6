using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers;
public static class RolesEnfermedades
{
    public const string Consulta = "Administrador,Medico,Médico,Secretaria";
    public const string Escritura = "Administrador,Medico,Médico";
    public const string CambioEstado = "Administrador";
}

[Authorize(Roles = RolesEnfermedades.Consulta)]
public sealed class EnfermedadesController : Controller
{
    private readonly EnfermedadesRepository _repo;
    private readonly ILogger<EnfermedadesController> _logger;

    public EnfermedadesController(EnfermedadesRepository repo, ILogger<EnfermedadesController> logger)
    {
        _repo = repo;
        _logger = logger;
    }

    [HttpGet]
    public async Task<IActionResult> Index(string? q, string? especialidad, string? estado = "todas")
    {
        string estadoValido = estado is "inactivas" or "todas" ? estado : "activas";
        var vm = new EnfermedadesIndexViewModel
        {
            Texto = q,
            Especialidad = especialidad,
            Estado = estadoValido,
            PuedeCrear = PuedeEscribir(),
            PuedeEditar = PuedeEscribir()
        };

        bool? activa = estadoValido switch { "activas" => true, "inactivas" => false, _ => null };

        try
        {
            vm.Resultados = await _repo.BuscarAsync(q, especialidad, activa);
            vm.Especialidades = await _repo.ListarEspecialidadesAsync();
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al buscar enfermedades");
            ModelState.AddModelError(string.Empty, "No se pudo consultar el catálogo de enfermedades.");
        }

        return View(vm);
    }

    [HttpGet]
    public async Task<IActionResult> Detalle(int id)
    {
        try
        {
            var enfermedad = await _repo.ObtenerAsync(id);
            if (enfermedad is null) return NotFound();

            return View(new EnfermedadDetalleViewModel
            {
                Enfermedad = enfermedad,
                Uso = await _repo.ObtenerUsoAsync(id),
                PuedeEditar = PuedeEscribir(),
                PuedeCambiarEstado = User.IsInRole("Administrador")
            });
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al consultar enfermedad #{Id}", id);
            TempData["Error"] = "No se pudo consultar la enfermedad.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpGet]
    [Authorize(Roles = RolesEnfermedades.Escritura)]
    public async Task<IActionResult> Crear() =>
        await VistaFormularioAsync(new EnfermedadFormViewModel());

    [HttpPost]
    [ValidateAntiForgeryToken]
    [Authorize(Roles = RolesEnfermedades.Escritura)]
    public async Task<IActionResult> Crear(EnfermedadFormViewModel form)
    {
        if (!ModelState.IsValid) return await VistaFormularioAsync(form);
        if (!TryActor(out int actor)) return Forbid();

        try
        {
            int id = await _repo.CrearAsync(form, actor);
            TempData["Exito"] = $"Enfermedad #{id} registrada correctamente.";
            return RedirectToAction(nameof(Detalle), new { id });
        }
        catch (InvalidOperationException ex)
        {
            ModelState.AddModelError(string.Empty, ex.Message);
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al registrar enfermedad");
            ModelState.AddModelError(string.Empty, "No se pudo registrar la enfermedad.");
        }

        return await VistaFormularioAsync(form);
    }

    [HttpGet]
    [Authorize(Roles = RolesEnfermedades.Escritura)]
    public async Task<IActionResult> Editar(int id)
    {
        try
        {
            var e = await _repo.ObtenerAsync(id);
            if (e is null) return NotFound();

            return await VistaFormularioAsync(new EnfermedadFormViewModel
            {
                Id = e.EnfermedadId,
                Huella = e.Huella,
                Nombre = e.Nombre,
                CodigoCIE10 = e.CodigoCIE10,
                Especialidad = e.Especialidad ?? string.Empty,
                Descripcion = e.Descripcion,
                Sintomas = e.Sintomas,
                TratamientoGeneral = e.TratamientoGeneral,
                Prevencion = e.Prevencion
            });
        }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "Fallo SQL al abrir edición de enfermedad #{Id}", id);
            TempData["Error"] = "No se pudo cargar la enfermedad.";
            return RedirectToAction(nameof(Index));
        }
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [Authorize(Roles = RolesEnfermedades.Escritura)]
    public async Task<IActionResult> Editar(int id, EnfermedadFormViewModel form)
    {
        form.Id = id;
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
            _logger.LogError(ex, "Fallo SQL al editar enfermedad #{Id}", id);
            ModelState.AddModelError(string.Empty, "No se pudieron guardar los cambios.");
        }

        return await VistaFormularioAsync(form);
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [Authorize(Roles = RolesEnfermedades.CambioEstado)]
    public async Task<IActionResult> CambiarEstado(int id, bool activar)
    {
        if (!TryActor(out int actor)) return Forbid();

        try
        {
            await _repo.CambiarEstadoAsync(id, activar, actor);
            TempData["Exito"] = activar ? "Enfermedad reactivada." : "Enfermedad desactivada.";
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
            _logger.LogError(ex, "Fallo SQL al cambiar estado de enfermedad #{Id}", id);
            TempData["Error"] = "No se pudo cambiar el estado de la enfermedad.";
        }

        return RedirectToAction(nameof(Detalle), new { id });
    }

    private bool PuedeEscribir() =>
        User.IsInRole("Administrador") || User.IsInRole("Medico") || User.IsInRole("Médico");

    private bool TryActor(out int usuarioId) =>
        int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out usuarioId)
        && usuarioId > 0;

    private async Task<IActionResult> VistaFormularioAsync(EnfermedadFormViewModel form)
    {
        try
        {
            form.EspecialidadesSugeridas = await _repo.ListarEspecialidadesAsync();
        }
        catch (SqlException ex)
        {
            _logger.LogWarning(ex, "No se pudieron cargar las especialidades sugeridas");
        }

        return View("Formulario", form);
    }
}