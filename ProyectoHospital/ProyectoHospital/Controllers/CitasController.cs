using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Administrador,Medico,Médico,Secretaria")]
    public class CitasController : Controller
    {
        private const int CitasPorPagina = 20;
        private const int MaximoDiasAnticipacion = 365;

        private readonly CitaRepository _citas;
        private readonly ILogger<CitasController> _logger;

        public CitasController(CitaRepository citas, ILogger<CitasController> logger)
        {
            _citas = citas;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> Index(
            DateTime? desde = null,
            DateTime? hasta = null,
            string? paciente = null,
            int? medicoId = null,
            string? estado = null,
            string? orden = null,
            string? dir = null,
            int pagina = 1)
        {
            var modelo = new CitasIndexViewModel
            {
                PuedeRegistrar = PuedeGestionar(),
                Filtro = new FiltroCitas
                {
                    Desde = desde,
                    Hasta = hasta,
                    Paciente = paciente?.Trim(),
                    MedicoId = medicoId,
                    Estado = CitasIndexViewModel.Estados.Contains(estado) ? estado : null,
                    Orden = CitaRepository.EsOrdenValido(orden) ? orden!.ToLowerInvariant() : "fecha",
                    Descendente = string.Equals(dir, "desc", StringComparison.OrdinalIgnoreCase),
                    Pagina = Math.Max(1, pagina),
                    TamanoPagina = CitasPorPagina
                }
            };

            if (desde.HasValue && hasta.HasValue && desde.Value.Date > hasta.Value.Date)
            {
                modelo.AvisoFiltro = "La fecha inicial no puede ser posterior a la fecha final.";
                return View(modelo);
            }

            if (modelo.Filtro.Paciente?.Length > 100)
            {
                modelo.AvisoFiltro = "El texto para buscar el paciente no puede superar los 100 caracteres.";
                return View(modelo);
            }

            try
            {
                if (!PuedeGestionar())
                {
                    int? medicoPropio = await ObtenerMedicoActualAsync();

                    if (medicoPropio is null)
                    {
                        modelo.SoloPropias = true;
                        modelo.Error = "Su usuario no está vinculado a un médico activo. Solicite al administrador que lo vincule.";
                        return View(modelo);
                    }

                    modelo.SoloPropias = true;
                    modelo.Filtro.MedicoId = medicoPropio;
                }
                else
                {
                    modelo.Medicos = await _citas.ListarMedicosAsync(soloDisponibles: false);
                }

                var resultado = await _citas.ConsultarAsync(modelo.Filtro);

                if (resultado.Citas.Count == 0 && modelo.Filtro.Pagina > 1)
                {
                    modelo.Filtro.Pagina = 1;
                    resultado = await _citas.ConsultarAsync(modelo.Filtro);
                }

                modelo.Citas = resultado.Citas;
                modelo.Total = resultado.Total;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al consultar las citas.");
                modelo.Error = "No fue posible consultar las citas. Intente de nuevo o contacte al administrador.";
            }

            return View(modelo);
        }

        [HttpGet]
        [Authorize(Roles = "Administrador,Secretaria")]
        public async Task<IActionResult> Registrar()
        {
            var cita = new CitaRegistroViewModel
            {
                Fecha = DateTime.Today.AddDays(1)
            };

            return View(await ConstruirRegistroAsync(cita));
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = "Administrador,Secretaria")]
        public async Task<IActionResult> Registrar([Bind(Prefix = "Cita")] CitaRegistroViewModel cita)
        {
            ValidarRegistro(cita);

            if (!ModelState.IsValid)
                return View(await ConstruirRegistroAsync(cita));

            if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int usuarioId))
                return Forbid();

            try
            {
                int citaId = await _citas.RegistrarAsync(cita, usuarioId);

                TempData["Exito"] =
                    $"Cita #{citaId} registrada para el {cita.FechaHora.Value:dd/MM/yyyy} a las {cita.FechaHora.Value:HH:mm}.";

                return RedirectToAction(nameof(Index), new
                {
                    desde = cita.FechaHora.Value.ToString("yyyy-MM-dd"),
                    hasta = cita.FechaHora.Value.ToString("yyyy-MM-dd")
                });
            }
            catch (InvalidOperationException ex)
            {
                ModelState.AddModelError(string.Empty, ex.Message);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al registrar la cita.");

                try
                {
                    await _citas.RegistrarErrorAsync(usuarioId, "REGISTRAR_CITA", ex);
                }
                catch (Exception exBitacora)
                {
                    _logger.LogError(exBitacora, "No fue posible registrar el error en BitacoraErrores.");
                }

                ModelState.AddModelError(string.Empty,
                    "No fue posible registrar la cita. Intente de nuevo o contacte al administrador.");
            }

            return View(await ConstruirRegistroAsync(cita));
        }

        private void ValidarRegistro(CitaRegistroViewModel cita)
        {
            cita.Motivo = cita.Motivo?.Trim() ?? string.Empty;

            if (!CitasIndexViewModel.TiposRegistro.Contains(cita.TipoCita))
                ModelState.AddModelError("Cita.TipoCita", "Seleccione un tipo de cita válido.");

            cita.FechaHora = null;

            if (!cita.Fecha.HasValue || string.IsNullOrWhiteSpace(cita.Hora))
                return;

            if (!TimeSpan.TryParseExact(cita.Hora, @"hh\:mm", null, out TimeSpan hora))
            {
                ModelState.AddModelError("Cita.Hora", "Seleccione una hora válida.");
                return;
            }

            DateTime fecha = cita.Fecha.Value.Date.Add(hora);

            if (fecha <= DateTime.Now)
                ModelState.AddModelError("Cita.Hora", "La cita debe programarse en una fecha y hora futuras.");
            else if (fecha.Date > DateTime.Today.AddDays(MaximoDiasAnticipacion))
                ModelState.AddModelError("Cita.Fecha",
                    $"La cita no puede programarse con más de {MaximoDiasAnticipacion} días de anticipación.");
            else
                cita.FechaHora = fecha;
        }

        [HttpGet]
        [Authorize(Roles = "Administrador,Secretaria")]
        public async Task<IActionResult> HorasDisponibles(int medicoId, DateTime? fecha, int? pacienteId)
        {
            if (medicoId <= 0 || !fecha.HasValue)
                return Json(new HorasDisponiblesResultado { Mensaje = "Seleccione el médico y la fecha." });

            if (fecha.Value.Date < DateTime.Today)
                return Json(new HorasDisponiblesResultado { Mensaje = "La fecha no puede ser anterior a hoy." });

            if (fecha.Value.Date > DateTime.Today.AddDays(MaximoDiasAnticipacion))
                return Json(new HorasDisponiblesResultado
                {
                    Mensaje = $"La cita no puede programarse con más de {MaximoDiasAnticipacion} días de anticipación."
                });

            try
            {
                return Json(await _citas.ObtenerHorasDisponiblesAsync(medicoId, fecha.Value.Date, pacienteId));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al consultar las horas disponibles.");
                return Json(new HorasDisponiblesResultado
                {
                    Mensaje = "No fue posible consultar las horas disponibles. Intente de nuevo."
                });
            }
        }

        private async Task<CitaRegistroPaginaViewModel> ConstruirRegistroAsync(CitaRegistroViewModel cita)
        {
            var pagina = new CitaRegistroPaginaViewModel { Cita = cita };

            try
            {
                pagina.Pacientes = await _citas.ListarPacientesActivosAsync();
                pagina.Medicos = await _citas.ListarMedicosAsync(soloDisponibles: true);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al cargar pacientes y médicos para la cita.");
                ModelState.AddModelError(string.Empty,
                    "No fue posible cargar los pacientes y médicos. Intente de nuevo más tarde.");
            }

            return pagina;
        }

        private bool PuedeGestionar() =>
            User.IsInRole("Administrador") || User.IsInRole("Secretaria");

        private async Task<int?> ObtenerMedicoActualAsync()
        {
            if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int usuarioId))
                return null;

            return await _citas.ObtenerMedicoPorUsuarioAsync(usuarioId);
        }
    }
}
