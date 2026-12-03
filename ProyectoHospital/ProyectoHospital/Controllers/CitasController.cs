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
        private const string RolesAtencion = "Administrador,Medico,Médico";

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
                PuedeAtender = PuedeAtender(),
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
        public async Task<IActionResult> SalaEspera()
        {
            var modelo = new SalaEsperaViewModel { PuedeAtender = PuedeAtender() };

            try
            {
                int? medico = null;

                if (!PuedeGestionar())
                {
                    medico = await ObtenerMedicoActualAsync();
                    modelo.SoloPropias = true;

                    if (medico is null)
                    {
                        modelo.Error = "Su usuario no está vinculado a un médico activo. Solicite al administrador que lo vincule.";
                        return SalaEsperaResultado(modelo);
                    }
                }

                modelo.Pacientes = await _citas.ObtenerSalaEsperaAsync(medico);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al consultar la sala de espera.");
                modelo.Error = "No fue posible consultar la sala de espera. Intente de nuevo o contacte al administrador.";
            }

            return SalaEsperaResultado(modelo);
        }

        private IActionResult SalaEsperaResultado(SalaEsperaViewModel modelo) =>
            EsAjax() ? PartialView("_SalaEspera", modelo) : View(modelo);

        [HttpGet]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> RegistrarLlegada(int id)
        {
            var cita = await _citas.ObtenerResumenAsync(id);

            if (cita is null)
                return Aviso("La cita solicitada no existe.");

            if (cita.Estado != "Programada" || cita.FechaHora.Date != DateTime.Today)
                return Aviso("Solo se puede registrar la llegada de citas programadas para hoy.");

            return Accion("_Llegada", "Registrar llegada", CitaEstadoViewModel.Desde(cita));
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = RolesGestion)]
        public async Task<IActionResult> RegistrarLlegada(int citaId, string? confirmar)
        {
            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            return await EjecutarCambioAsync(citaId, usuarioId, "REGISTRAR_LLEGADA", "_Llegada", "Registrar llegada",
                () => _citas.RegistrarLlegadaAsync(citaId, usuarioId),
                $"Cita #{citaId}: llegada registrada. El paciente está en espera.");
        }

        [HttpGet]
        [Authorize(Roles = RolesAtencion)]
        public async Task<IActionResult> IniciarAtencion(int id)
        {
            var cita = await _citas.ObtenerResumenAsync(id);

            if (cita is null)
                return Aviso("La cita solicitada no existe.");

            if (cita.Estado != "EnEspera")
                return Aviso("Solo se puede iniciar la atención de pacientes en espera.");

            if (!await PuedeAtenderCitaAsync(cita))
                return Aviso("Solo el médico asignado puede atender esta cita.");

            return Accion("_IniciarAtencion", "Iniciar atención", CitaEstadoViewModel.Desde(cita));
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = RolesAtencion)]
        public async Task<IActionResult> IniciarAtencion(int citaId, string? confirmar)
        {
            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            int? medico = await MedicoRestringidoAsync();

            if (medico == 0)
                return Aviso("Su usuario no está vinculado a un médico activo.");

            return await EjecutarCambioAsync(citaId, usuarioId, "INICIAR_ATENCION", "_IniciarAtencion", "Iniciar atención",
                () => _citas.IniciarAtencionAsync(citaId, usuarioId, medico),
                $"Cita #{citaId}: atención iniciada.");
        }

        [HttpGet]
        [Authorize(Roles = RolesAtencion)]
        public async Task<IActionResult> FinalizarAtencion(int id)
        {
            var cita = await _citas.ObtenerResumenAsync(id);

            if (cita is null)
                return Aviso("La cita solicitada no existe.");

            if (cita.Estado != "EnAtencion")
                return Aviso("Solo se puede finalizar una cita que está en atención.");

            if (!await PuedeAtenderCitaAsync(cita))
                return Aviso("Solo el médico asignado puede atender esta cita.");

            return Accion("_FinalizarAtencion", "Finalizar atención", CitaEstadoViewModel.Desde(cita));
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = RolesAtencion)]
        public async Task<IActionResult> FinalizarAtencion(CitaEstadoViewModel cita)
        {
            cita.Diagnostico = cita.Diagnostico?.Trim();
            cita.Observaciones = string.IsNullOrWhiteSpace(cita.Observaciones) ? null : cita.Observaciones.Trim();

            if (string.IsNullOrEmpty(cita.Diagnostico))
                ModelState.AddModelError(nameof(cita.Diagnostico), "Indique el diagnóstico de la atención.");
            else if (cita.Diagnostico.Length < 5)
                ModelState.AddModelError(nameof(cita.Diagnostico), "El diagnóstico debe tener al menos 5 caracteres.");

            if (!ModelState.IsValid)
                return Accion("_FinalizarAtencion", "Finalizar atención", cita);

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            int? medico = await MedicoRestringidoAsync();

            if (medico == 0)
                return Aviso("Su usuario no está vinculado a un médico activo.");

            return await EjecutarCambioAsync(cita.CitaId, usuarioId, "FINALIZAR_ATENCION", "_FinalizarAtencion", "Finalizar atención",
                () => _citas.FinalizarAtencionAsync(cita.CitaId, cita.Diagnostico!, cita.Observaciones, usuarioId, medico),
                $"Cita #{cita.CitaId}: atención finalizada.",
                cita);
        }

        private async Task<IActionResult> EjecutarCambioAsync(
            int citaId, int usuarioId, string operacion, string parcial, string titulo,
            Func<Task> cambio, string exito, CitaEstadoViewModel? formulario = null)
        {
            try
            {
                await cambio();
                TempData["Exito"] = exito;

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
                await RegistrarErrorAsync(usuarioId, operacion, ex);
                ModelState.AddModelError(string.Empty,
                    "No fue posible actualizar la cita. Intente de nuevo o contacte al administrador.");
            }

            var cita = await _citas.ObtenerResumenAsync(citaId);

            if (cita is null)
                return Aviso("La cita solicitada no existe.");

            var modelo = CitaEstadoViewModel.Desde(cita);
            modelo.Diagnostico = formulario?.Diagnostico;
            modelo.Observaciones = formulario?.Observaciones;

            return Accion(parcial, titulo, modelo);
        }

        private IActionResult Accion(string parcial, string titulo, CitaEstadoViewModel modelo)
        {
            if (EsAjax())
                return PartialView(parcial, modelo);

            ViewData["Title"] = titulo;
            ViewData["Parcial"] = parcial;
            return View("Accion", modelo);
        }

        private async Task<bool> PuedeAtenderCitaAsync(CitaResumen cita)
        {
            int? medico = await MedicoRestringidoAsync();
            return medico is null || medico == cita.EmpleadoId;
        }

        private async Task<int?> MedicoRestringidoAsync()
        {
            if (User.IsInRole("Administrador"))
                return null;

            return await ObtenerMedicoActualAsync() ?? 0;
        }

        [HttpGet]
        [Authorize(Roles = RolesGestion)]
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

        private bool PuedeAtender() =>
            User.IsInRole("Administrador") || User.IsInRole("Medico") || User.IsInRole("Médico");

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
