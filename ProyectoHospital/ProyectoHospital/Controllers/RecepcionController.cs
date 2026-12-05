using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;

namespace ProyectoHospital.Controllers;

// Recepción no modifica diagnósticos ni finaliza consultas.
[Authorize(Roles = "Administrador,Secretaria,Recepcion")]
[AutoValidateAntiforgeryToken]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class RecepcionController : Controller
{
    private readonly RecepcionRepository _recepcion;
    private readonly AtencionMedicaRepository _atencion;
    private readonly ILogger<RecepcionController> _logger;
    public RecepcionController(RecepcionRepository recepcion,
        AtencionMedicaRepository atencion, ILogger<RecepcionController> logger)
    {
        _recepcion = recepcion;
        _atencion = atencion;
        _logger = logger;
    }

    [HttpGet]
    public async Task<IActionResult> Index()
    {
        var vm = new RecepcionIndexViewModel();
        try { vm.Citas = await _recepcion.ListarCitasHoyAsync(); }
        catch (SqlException ex)
        {
            _logger.LogError(ex, "No se pudo consultar la sala de espera.");
            vm.Error = "No se pudo consultar la agenda; revise la vista SQL de espera.";
        }
        return View(vm);
    }

    [HttpPost]
    public async Task<IActionResult> RegistrarLlegada(int citaId)
    {
        if (citaId <= 0) return BadRequest();
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int usuarioId)
            || usuarioId <= 0) return Forbid();

        try
        {
            // Única rutina de transición, compartida con HU37.
            string estado = await _atencion.RegistrarLlegadaAsync(citaId, usuarioId);
            TempData[estado == "NoAsistio" ? "Error" : "Exito"] =
                estado == "NoAsistio"
                    ? "La cita quedó como no asistida conforme a las reglas de puntualidad."
                    : "Llegada registrada correctamente; el paciente está en espera.";
        }
        catch (SqlException ex)
        {
            _logger.LogWarning(ex, "Error de llegada de cita {CitaId}.", citaId);
            TempData["Error"] = ex.Number switch
            {
                53012 => "La cita ya no existe. Actualice la agenda.",
                53013 => "Su cuenta no tiene permisos para registrar esta llegada.",
                53014 => "El paciente se encuentra inactivo o no existe.",
                53015 => "La llegada de esta cita ya fue registrada.",
                53016 => "Solo se permite registrar llegadas de citas programadas.",
                53017 => "La llegada solo puede registrarse el día programado para la cita.",
                53018 => "La base de datos mantiene la regla antigua de 15 minutos. Reaplique la migración de llegada compartida.",
                53019 => "La cita ya figura como inasistencia.",
                _ => "No se pudo registrar la llegada. Revise estado, horario y permisos."
            };
        }
        catch (InvalidOperationException ex)
        {
            _logger.LogWarning(ex, "Resultado de llegada inesperado para cita {CitaId}.", citaId);
            TempData["Error"] = "No fue posible confirmar el registro de llegada.";
        }
        return RedirectToAction(nameof(Index));
    }
}
