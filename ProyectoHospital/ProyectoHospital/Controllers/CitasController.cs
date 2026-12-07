using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Administrador,Medico,Médico,Secretaria,Recepcion")]
    public class CitasController : Controller
    {
        private const int CitasPorPagina = 20;
        private const int MaximoDiasAnticipacion = 365;
        private const string RolesGestion = "Administrador,Secretaria,Recepcion";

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
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> Registrar()
        {
            var cita = new CitaRegistroViewModel
            {
                Fecha = DateTime.Today.AddDays(1)
            };

            return Formulario("Registrar", "_Registrar", await ConstruirRegistroAsync(cita));
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> Registrar([Bind(Prefix = "Cita")] CitaRegistroViewModel cita)
        {
            cita.Motivo = cita.Motivo?.Trim() ?? string.Empty;
            ValidarTipo(cita.TipoCita);
            cita.FechaHora = CombinarFechaHora(cita.Fecha, cita.Hora);

            if (!ModelState.IsValid)
                return Formulario("Registrar", "_Registrar", await ConstruirRegistroAsync(cita));

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                int citaId = await _citas.RegistrarAsync(cita, usuarioId);

                TempData["Exito"] =
                    $"Cita #{citaId} registrada para el {cita.FechaHora!.Value:dd/MM/yyyy} a las {cita.FechaHora.Value:HH:mm}.";

                if (EsAjax())
                    return Json(new { ok = true });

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
                await RegistrarErrorAsync(usuarioId, "REGISTRAR_CITA", ex);
                ModelState.AddModelError(string.Empty,
                    "No fue posible registrar la cita. Intente de nuevo o contacte al administrador.");
            }

            return Formulario("Registrar", "_Registrar", await ConstruirRegistroAsync(cita));
        }

        [HttpGet]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> Editar(int id)
        {
            var resumen = await _citas.ObtenerResumenAsync(id);

            if (resumen is null)
                return Aviso("La cita solicitada no existe.");

            if (resumen.Estado != "Programada" || resumen.FechaHora <= DateTime.Now)
                return Aviso("Solo se pueden modificar citas programadas cuya fecha no ha pasado.");

            var cita = new CitaEdicionViewModel
            {
                CitaId = resumen.CitaId,
                PacienteId = resumen.PacienteId,
                Paciente = resumen.Paciente,
                FechaHoraActual = resumen.FechaHora,
                EmpleadoIdActual = resumen.EmpleadoId,
                MedicoActual = resumen.Medico,
                EmpleadoId = resumen.EmpleadoId,
                Fecha = resumen.FechaHora.Date,
                Hora = resumen.FechaHora.ToString("HH:mm"),
                TipoCita = resumen.TipoCita,
                Motivo = resumen.Motivo
            };

            return Formulario("Editar", "_Editar", await ConstruirEdicionAsync(cita));
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> Editar([Bind(Prefix = "Cita")] CitaEdicionViewModel cita)
        {
            cita.Motivo = cita.Motivo?.Trim() ?? string.Empty;
            cita.MotivoCambio = string.IsNullOrWhiteSpace(cita.MotivoCambio) ? null : cita.MotivoCambio.Trim();
            ValidarTipo(cita.TipoCita);
            cita.FechaHora = CombinarFechaHora(cita.Fecha, cita.Hora, permitirActual: cita.FechaHoraActual);

            bool cambiaAgenda = cita.FechaHora.HasValue &&
                (cita.FechaHora.Value != cita.FechaHoraActual || cita.EmpleadoId != cita.EmpleadoIdActual);

            if (cambiaAgenda && cita.MotivoCambio is null)
                ModelState.AddModelError("Cita.MotivoCambio", "Indique el motivo del cambio de fecha, hora o médico.");
            else if (cita.MotivoCambio is { Length: < 5 })
                ModelState.AddModelError("Cita.MotivoCambio", "El motivo del cambio debe tener al menos 5 caracteres.");

            if (!ModelState.IsValid)
                return Formulario("Editar", "_Editar", await ConstruirEdicionAsync(cita));

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                TempData["Exito"] = $"Cita #{cita.CitaId}: " + await _citas.ModificarAsync(cita, usuarioId);

                if (EsAjax())
                    return Json(new { ok = true });

                return RedirectToAction(nameof(Index));
            }
            catch (InvalidOperationException ex)
            {
                ModelState.AddModelError(string.Empty, ex.Message);
            }
            catch (Exception ex)
            {
                await RegistrarErrorAsync(usuarioId, "MODIFICAR_CITA", ex);
                ModelState.AddModelError(string.Empty,
                    "No fue posible modificar la cita. Intente de nuevo o contacte al administrador.");
            }

            return Formulario("Editar", "_Editar", await ConstruirEdicionAsync(cita));
        }

        [HttpGet]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> Cancelar(int id)
        {
            var resumen = await _citas.ObtenerResumenAsync(id);

            if (resumen is null)
                return Aviso("La cita solicitada no existe.");

            if (resumen.Estado != "Programada" || resumen.FechaHora <= DateTime.Now)
                return Aviso("Solo se pueden cancelar citas programadas cuya fecha no ha pasado.");

            return Formulario("Cancelar", "_Cancelar", new CitaCancelacionViewModel
            {
                CitaId = resumen.CitaId,
                Paciente = resumen.Paciente,
                Medico = resumen.Medico,
                FechaHora = resumen.FechaHora
            });
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> Cancelar(CitaCancelacionViewModel cita)
        {
            cita.MotivoCancelacion = cita.MotivoCancelacion?.Trim() ?? string.Empty;

            if (cita.MotivoCancelacion.Length is > 0 and < 5)
                ModelState.AddModelError(nameof(cita.MotivoCancelacion), "El motivo debe tener entre 5 y 250 caracteres.");

            if (!ModelState.IsValid)
                return Formulario("Cancelar", "_Cancelar", cita);

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                await _citas.CancelarAsync(cita.CitaId, cita.MotivoCancelacion, usuarioId);
                TempData["Exito"] = $"Cita #{cita.CitaId} cancelada. El horario quedó libre.";

                if (EsAjax())
                    return Json(new { ok = true });

                return RedirectToAction(nameof(Index));
            }
            catch (InvalidOperationException ex)
            {
                ModelState.AddModelError(string.Empty, ex.Message);
            }
            catch (Exception ex)
            {
                await RegistrarErrorAsync(usuarioId, "CANCELAR_CITA", ex);
                ModelState.AddModelError(string.Empty,
                    "No fue posible cancelar la cita. Intente de nuevo o contacte al administrador.");
            }

            return Formulario("Cancelar", "_Cancelar", cita);
        }

        [HttpGet]
        [Authorize(Roles = RolesGestion)]
        [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
        public async Task<IActionResult> HorasDisponibles(int medicoId, DateTime? fecha, int? pacienteId, int? excluirCitaId)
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
                return Json(await _citas.ObtenerHorasDisponiblesAsync(
                    medicoId, fecha.Value.Date, pacienteId, excluirCitaId));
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

        private IActionResult Formulario(string vista, string parcial, object modelo) =>
            EsAjax() ? PartialView(parcial, modelo) : View(vista, modelo);

        private IActionResult Aviso(string mensaje)
        {
            if (EsAjax())
                return PartialView("_Aviso", mensaje);

            TempData["Error"] = mensaje;
            return RedirectToAction(nameof(Index));
        }

        private bool EsAjax() =>
            string.Equals(Request.Headers["X-Requested-With"], "XMLHttpRequest", StringComparison.Ordinal);

        private void ValidarTipo(string? tipo)
        {
            if (!CitasIndexViewModel.TiposRegistro.Contains(tipo))
                ModelState.AddModelError("Cita.TipoCita", "Seleccione un tipo de cita válido.");
        }

        private DateTime? CombinarFechaHora(DateTime? fecha, string? hora, DateTime? permitirActual = null)
        {
            if (!fecha.HasValue || string.IsNullOrWhiteSpace(hora))
                return null;

            if (!TimeSpan.TryParseExact(hora, @"hh\:mm", null, out TimeSpan valor))
            {
                ModelState.AddModelError("Cita.Hora", "Seleccione una hora válida.");
                return null;
            }

            DateTime resultado = fecha.Value.Date.Add(valor);

            if (resultado == permitirActual)
                return resultado;

            if (resultado <= DateTime.Now)
            {
                ModelState.AddModelError("Cita.Hora", "La cita debe programarse en una fecha y hora futuras.");
                return null;
            }

            if (resultado.Date > DateTime.Today.AddDays(MaximoDiasAnticipacion))
            {
                ModelState.AddModelError("Cita.Fecha",
                    $"La cita no puede programarse con más de {MaximoDiasAnticipacion} días de anticipación.");
                return null;
            }

            return resultado;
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

        private async Task<CitaEdicionPaginaViewModel> ConstruirEdicionAsync(CitaEdicionViewModel cita)
        {
            var pagina = new CitaEdicionPaginaViewModel { Cita = cita };

            try
            {
                pagina.Medicos = await _citas.ListarMedicosAsync(soloDisponibles: true);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al cargar los médicos para editar la cita.");
                ModelState.AddModelError(string.Empty,
                    "No fue posible cargar los médicos. Intente de nuevo más tarde.");
            }

            return pagina;
        }

        private async Task RegistrarErrorAsync(int usuarioId, string accion, Exception ex)
        {
            _logger.LogError(ex, "Error en la operación {Accion}.", accion);

            try
            {
                await _citas.RegistrarErrorAsync(usuarioId, accion, ex);
            }
            catch (Exception exBitacora)
            {
                _logger.LogError(exBitacora, "No fue posible registrar el error en BitacoraErrores.");
            }
        }

        private bool PuedeGestionar() =>
            User.IsInRole("Administrador") || User.IsInRole("Secretaria") || User.IsInRole("Recepcion");

        private bool ObtenerUsuarioActual(out int usuarioId) =>
            int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out usuarioId);

        private async Task<int?> ObtenerMedicoActualAsync()
        {
            if (!ObtenerUsuarioActual(out int usuarioId))
                return null;

            return await _citas.ObtenerMedicoPorUsuarioAsync(usuarioId);
        }
    }
}
