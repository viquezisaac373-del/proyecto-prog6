using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using System.Security.Claims;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;

namespace ProyectoHospital.Controllers;

[Authorize(Roles = "Administrador,Medico,Médico")]
public class MedicacionController : Controller
{
    private readonly MedicacionRepository _repo;

    public MedicacionController(MedicacionRepository repo)
    {
        _repo = repo;
    }

    // NUEVO: esta acción faltaba y es la que usan los enlaces
    [HttpGet]
    public async Task<IActionResult> Index()
    {
        var lista = await _repo.ListarAsync();
        return View(lista);
    }

    [HttpGet]
    public async Task<IActionResult> Crear()
    {
        var form = new MedicacionFormViewModel();
        await CargarListasAsync(form);
        return View(form);
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Crear(MedicacionFormViewModel form)
    {
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int usuarioId) || usuarioId <= 0)
            return Forbid();

        if (!ModelState.IsValid)
        {
            await CargarListasAsync(form);
            return View(form);
        }

        try
        {
            await _repo.CrearAsync(form, usuarioId);
            TempData["Exito"] = "La asociación se registró correctamente.";
            return RedirectToAction(nameof(Crear));
        }
        catch (SqlException ex) when (
            ex.Number == 50001 ||
            ex.Number == 50002 ||
            ex.Number == 50003 ||
            ex.Number == 2601 ||
            ex.Number == 2627)
        {
            ModelState.AddModelError(
                string.Empty,
                ex.Number switch
                {
                    50001 => "La enfermedad no existe o está inactiva.",
                    50002 => "El medicamento no existe o está inactivo.",
                    _ => "Este medicamento ya está asociado a esta enfermedad."
                });
        }

        await CargarListasAsync(form);
        return View(form);
    }

    private async Task CargarListasAsync(MedicacionFormViewModel form)
    {
        var enfermedades = await _repo.ListarEnfermedadesAsync();
        var medicamentos = await _repo.ListarMedicamentosAsync();

        form.Enfermedades = enfermedades
            .Select(e => new Microsoft.AspNetCore.Mvc.Rendering.SelectListItem
            {
                Value = e.Id.ToString(),
                Text = e.Nombre
            }).ToList();

        form.Medicamentos = medicamentos
            .Select(m => new Microsoft.AspNetCore.Mvc.Rendering.SelectListItem
            {
                Value = m.Id.ToString(),
                Text = m.Nombre
            }).ToList();
    }
}