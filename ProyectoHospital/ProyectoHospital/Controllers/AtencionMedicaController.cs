using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Administrador,Medico,Médico")]
    [AutoValidateAntiforgeryToken]
    [ResponseCache(
        NoStore = true,
        Location = ResponseCacheLocation.None)]
    public class AtencionMedicaController : Controller
    {
        private readonly AtencionMedicaRepository _atencion;
        private readonly CitaRepository _citas;
        private readonly ILogger<AtencionMedicaController> _logger;

        public AtencionMedicaController(
            AtencionMedicaRepository atencion,
            CitaRepository citas,
            ILogger<AtencionMedicaController> logger)
        {
            _atencion = atencion;
            _citas = citas;
            _logger = logger;
        }

        // =================================================
        // 1. IDENTIFICAR USUARIO AUTENTICADO
        // =================================================

        private int? ObtenerUsuarioId()
        {
            string? valor =
                User.FindFirstValue(ClaimTypes.NameIdentifier);

            return int.TryParse(valor, out int usuarioId)
                && usuarioId > 0
                ? usuarioId
                : null;
        }

        // =================================================
        // 2. LISTAR CITAS DEL MEDICO
        // =================================================

        [HttpGet]
        public async Task<IActionResult> Index(DateTime? fecha)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            DateTime fechaConsulta =
                fecha?.Date ?? DateTime.Today;

            if (!ModelState.IsValid ||
                fechaConsulta == DateTime.MaxValue.Date)
            {
                return BadRequest("La fecha indicada no es válida.");
            }

            ViewData["Fecha"] = fechaConsulta;

            try
            {
                var citas = await _atencion.ListarAsync(
                    usuarioId.Value,
                    fechaConsulta);

                return View(citas);
            }
            catch (Exception ex)
            {
                RegistrarError("LISTAR_CITAS_MEDICAS", ex);

                ViewData["Error"] =
                    "No fue posible consultar las citas médicas.";

                return View(new List<CitaAtencionResumen>());
            }
        }

        // =================================================
        // 3. ABRIR FORMULARIO DE ATENCION
        // =================================================

        [HttpGet]
        public async Task<IActionResult> Atender(int id)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (id <= 0)
                return BadRequest();

            try
            {
                var detalle =
                    await _atencion.ObtenerDetalleAsync(
                        id,
                        usuarioId.Value);

                if (detalle is null)
                    return NotFound();

                await CargarEnfermedadesAsync(usuarioId.Value);

                return View(detalle);
            }
            catch (Exception ex)
            {
                RegistrarError("CONSULTAR_ATENCION", ex);

                TempData["Error"] =
                    "No fue posible consultar la atención médica.";

                return RedirectToAction(nameof(Index));
            }
        }

        // =================================================
        // 4. REGISTRAR LLEGADA DEL PACIENTE
        // =================================================

        [HttpPost]
        public async Task<IActionResult> RegistrarLlegada(int id)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (id <= 0)
                return BadRequest();

            try
            {
                string estado =
                    await _atencion.RegistrarLlegadaAsync(
                        id,
                        usuarioId.Value);

                if (estado == "NoAsistio")
                {
                    TempData["Error"] =
                        "El paciente perdió la cita por llegar " +
                        "después de la hora programada.";
                }
                else
                {
                    TempData["Exito"] =
                        "La llegada del paciente se registró correctamente.";
                }
            }
            catch (SqlException ex)
            {
                RegistrarError("REGISTRAR_LLEGADA", ex);

                if (EsErrorAutorizacion(ex.Number))
                    return Forbid();

                TempData["Error"] =
                    ObtenerMensajeSeguro(ex);
            }
            catch (Exception ex)
            {
                RegistrarError("REGISTRAR_LLEGADA", ex);

                TempData["Error"] =
                    "No fue posible registrar la llegada del paciente.";
            }

            return RedirectToAction(
                nameof(Atender),
                new { id });
        }

        // =================================================
        // 5. INICIAR ATENCION MEDICA
        // =================================================

        [HttpPost]
        public Task<IActionResult> IniciarAtencion(int id)
        {
            return EjecutarCambioAsync(
                id,
                "INICIAR_ATENCION",
                "La atención médica se inició correctamente.",
                usuarioId =>
                    _atencion.IniciarAtencionAsync(
                        id,
                        usuarioId));
        }

        // =================================================
        // 6. GUARDAR INFORMACION CLINICA
        // =================================================

        [HttpPost]
        public async Task<IActionResult> GuardarInformacion(
            [Bind(Prefix = "Formulario")]
            AtencionMedicaFormViewModel modelo)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (modelo.CitaId <= 0)
                return BadRequest();

            try
            {
                if (!ModelState.IsValid)
                {
                    return await MostrarFormularioAsync(
                        modelo,
                        usuarioId.Value);
                }

                await _atencion.RegistrarInformacionClinicaAsync(
                    modelo,
                    usuarioId.Value);

                TempData["Exito"] =
                    "La información clínica se guardó correctamente.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id = modelo.CitaId });
            }
            catch (SqlException ex)
            {
                RegistrarError(
                    "GUARDAR_INFORMACION_CLINICA",
                    ex);

                if (EsErrorAutorizacion(ex.Number))
                    return Forbid();

                ModelState.AddModelError(
                    string.Empty,
                    ObtenerMensajeSeguro(ex));

                return await MostrarFormularioAsync(
                    modelo,
                    usuarioId.Value);
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "GUARDAR_INFORMACION_CLINICA",
                    ex);

                TempData["Error"] =
                    "No fue posible guardar la información clínica.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id = modelo.CitaId });
            }
        }

        // =================================================
        // 7. FINALIZAR ATENCION MEDICA
        // =================================================

        [HttpPost]
        public Task<IActionResult> FinalizarAtencion(int id)
        {
            return EjecutarCambioAsync(
                id,
                "FINALIZAR_ATENCION",
                "La atención finalizó y el historial médico fue actualizado.",
                usuarioId =>
                    _atencion.FinalizarAtencionAsync(
                        id,
                        usuarioId));
        }

        // =================================================
        // 8. CONSULTAR EXPEDIENTE CLINICO
        // =================================================

        [HttpGet]
        public async Task<IActionResult> Expediente(int id)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (id <= 0)
                return BadRequest();

            try
            {
                var expediente =
                    await _atencion.ConsultarExpedienteAsync(
                        id,
                        usuarioId.Value);

                return View(expediente);
            }
            catch (SqlException ex)
            {
                RegistrarError(
                    "CONSULTAR_EXPEDIENTE_CLINICO",
                    ex);

                if (EsErrorAutorizacion(ex.Number))
                    return Forbid();

                TempData["Error"] =
                    ObtenerMensajeSeguro(ex);

                return RedirectToAction(
                    nameof(Atender),
                    new { id });
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "CONSULTAR_EXPEDIENTE_CLINICO",
                    ex);

                TempData["Error"] =
                    "No fue posible consultar el expediente clínico.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id });
            }
        }

        // BUSCADOR DE EXPEDIENTES CLINICOS.

        [HttpGet]
        public IActionResult BuscarExpediente()
        {
            return View(new BuscarExpedienteViewModel());
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> BuscarExpediente(
            [Bind("TipoBusqueda,Buscar")]
    BuscarExpedienteViewModel modelo)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            modelo.BusquedaRealizada = true;
            modelo.Resultados = new();

            if (string.IsNullOrWhiteSpace(modelo.Buscar))
            {
                ModelState.AddModelError(
                    nameof(modelo.Buscar),
                    "Debe ingresar un valor para buscar.");
            }

            if (!ModelState.IsValid)
                return View(modelo);

            try
            {
                modelo.Resultados =
                    await _atencion.BuscarExpedientesAsync(
                        modelo.TipoBusqueda,
                        modelo.Buscar!.Trim(),
                        usuarioId.Value);

                return View(modelo);
            }
            catch (SqlException ex)
            {
                RegistrarError(
                    "BUSCAR_EXPEDIENTES_CLINICOS",
                    ex);

                if (EsErrorAutorizacion(ex.Number) ||
                    ex.Number == 53093 ||
                    ex.Number == 54810)
                {
                    return Forbid();
                }

                ModelState.AddModelError(
                    string.Empty,
                    ex.Number is >= 54811 and <= 54813
                        ? ex.Message
                        : "No fue posible buscar los expedientes.");

                return View(modelo);
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "BUSCAR_EXPEDIENTES_CLINICOS",
                    ex);

                ModelState.AddModelError(
                    string.Empty,
                    "No fue posible buscar los expedientes.");

                return View(modelo);
            }
        }


        // CONSULTAR EXPEDIENTE DIRECTAMENTE POR PACIENTE.

        [HttpGet]
        public async Task<IActionResult> ExpedientePorPaciente(
            int id)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (id <= 0)
                return BadRequest();

            try
            {
                var expediente =
                    await _atencion.ConsultarExpedienteAsync(
                        citaId: null,
                        usuarioId: usuarioId.Value,
                        pacienteId: id);

                return View("Expediente", expediente);
            }
            catch (SqlException ex)
            {
                RegistrarError(
                    "CONSULTAR_EXPEDIENTE_CLINICO",
                    ex);

                if (EsErrorAutorizacion(ex.Number) ||
                    ex.Number == 53093)
                {
                    return Forbid();
                }

                TempData["Error"] =
                    ObtenerMensajeSeguro(ex);

                return RedirectToAction(
                    nameof(BuscarExpediente));
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "CONSULTAR_EXPEDIENTE_CLINICO",
                    ex);

                TempData["Error"] =
                    "No fue posible consultar el expediente clínico.";

                return RedirectToAction(
                    nameof(BuscarExpediente));
            }
        }

        // =================================================
        // 9. ABRIR FORMULARIO DE SEGUIMIENTO
        // =================================================

        [HttpGet]
        public async Task<IActionResult> Seguimiento(int id)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (id <= 0)
                return BadRequest();

            try
            {
                var detalle =
                    await _atencion.ObtenerDetalleAsync(
                        id,
                        usuarioId.Value);

                if (detalle is null)
                    return NotFound();

                string? error =
                    ValidarCitaParaSeguimiento(detalle.Cita);

                if (error is not null)
                {
                    TempData["Error"] = error;

                    return RedirectToAction(
                        nameof(Atender),
                        new { id });
                }

                ViewData["Cita"] = detalle.Cita;

                return View(new SeguimientoMedicoViewModel
                {
                    CitaOrigenId = id
                });
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "CONSULTAR_SEGUIMIENTO",
                    ex);

                TempData["Error"] =
                    "No fue posible consultar el seguimiento.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id });
            }
        }

        // =================================================
        // 10. PROGRAMAR CITA DE SEGUIMIENTO
        // =================================================

        [HttpPost]
        public async Task<IActionResult> Seguimiento(
            SeguimientoMedicoViewModel modelo)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (modelo.CitaOrigenId <= 0)
                return BadRequest();

            try
            {
                // Obtener paciente y médico desde SQL Server.
                // No confiar en identificadores enviados por el formulario.

                var detalle =
                    await _atencion.ObtenerDetalleAsync(
                        modelo.CitaOrigenId,
                        usuarioId.Value);

                if (detalle is null)
                    return NotFound();

                ViewData["Cita"] = detalle.Cita;

                string? error =
                    ValidarCitaParaSeguimiento(detalle.Cita);

                if (error is not null)
                {
                    TempData["Error"] = error;

                    return RedirectToAction(
                        nameof(Atender),
                        new { id = modelo.CitaOrigenId });
                }

                // Validaciones de fecha.

                if (modelo.FechaHora.HasValue)
                {
                    DateTime fecha = modelo.FechaHora.Value;

                    if (fecha <= DateTime.Now)
                    {
                        ModelState.AddModelError(
                            nameof(modelo.FechaHora),
                            "La fecha del seguimiento debe ser futura.");
                    }

                    if (detalle.Cita.FechaControlSugerida.HasValue &&
                        fecha.Date <
                        detalle.Cita.FechaControlSugerida.Value.Date)
                    {
                        ModelState.AddModelError(
                            nameof(modelo.FechaHora),
                            "La fecha no puede ser anterior al control sugerido.");
                    }

                    if (fecha.Date > DateTime.Today.AddDays(365))
                    {
                        ModelState.AddModelError(
                            nameof(modelo.FechaHora),
                            "El seguimiento no puede superar los 365 días.");
                    }
                }

                if (!ModelState.IsValid)
                    return View(modelo);

                // Reutilizar el registro de citas existente.

                var nuevaCita = new CitaRegistroViewModel
                {
                    PacienteId = detalle.Cita.PacienteId,
                    EmpleadoId = detalle.Cita.EmpleadoId,
                    FechaHora = modelo.FechaHora,
                    TipoCita = "Revision",
                    Motivo = "Control médico de seguimiento"
                };

                int nuevaCitaId = await _citas.RegistrarAsync(
                    nuevaCita,
                    usuarioId.Value,
                    modelo.CitaOrigenId);

                TempData["Exito"] =
                    $"La cita de seguimiento #{nuevaCitaId} " +
                    "se programó correctamente.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id = modelo.CitaOrigenId });
            }
            catch (InvalidOperationException ex)
            {
                RegistrarError(
                    "PROGRAMAR_SEGUIMIENTO",
                    ex);

                ModelState.AddModelError(
                    string.Empty,
                    ObtenerMensajeSeguimiento(ex));

                if (ViewData["Cita"] is CitaAtencionResumen)
                    return View(modelo);

                TempData["Error"] =
                    "No fue posible consultar el seguimiento.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id = modelo.CitaOrigenId });
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "PROGRAMAR_SEGUIMIENTO",
                    ex);

                TempData["Error"] =
                    "No fue posible programar la cita de seguimiento.";

                return RedirectToAction(
                    nameof(Atender),
                    new { id = modelo.CitaOrigenId });
            }
        }

        // =================================================
        // 11. CONSULTAR HORAS DISPONIBLES
        // =================================================

        [HttpGet]
        public async Task<IActionResult> HorasDisponibles(
            int id,
            DateTime? fecha)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (id <= 0 ||
                !fecha.HasValue ||
                !ModelState.IsValid)
            {
                return BadRequest(new
                {
                    mensaje = "Debe seleccionar una fecha válida."
                });
            }

            DateTime dia = fecha.Value.Date;

            if (dia < DateTime.Today ||
                dia > DateTime.Today.AddDays(365))
            {
                return BadRequest(new
                {
                    mensaje = "La fecha está fuera del período permitido."
                });
            }

            try
            {
                var detalle =
                    await _atencion.ObtenerDetalleAsync(
                        id,
                        usuarioId.Value);

                if (detalle is null)
                    return NotFound();

                string? error =
                    ValidarCitaParaSeguimiento(detalle.Cita);

                if (error is not null)
                {
                    return BadRequest(new
                    {
                        mensaje = error
                    });
                }

                if (detalle.Cita.FechaControlSugerida.HasValue &&
                    dia <
                    detalle.Cita.FechaControlSugerida.Value.Date)
                {
                    return BadRequest(new
                    {
                        mensaje =
                            "Seleccione una fecha igual o posterior al control sugerido."
                    });
                }

                var resultado =
                    await _citas.ObtenerHorasDisponiblesAsync(
                        detalle.Cita.EmpleadoId,
                        dia,
                        detalle.Cita.PacienteId,
                        null);

                return Json(resultado);
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "CONSULTAR_HORAS_SEGUIMIENTO",
                    ex);

                return StatusCode(503, new
                {
                    mensaje =
                        "No fue posible consultar la disponibilidad médica."
                });
            }
        }

        // =================================================
        // 12. VALIDAR CITA PARA SEGUIMIENTO
        // =================================================

        private static string? ValidarCitaParaSeguimiento(
            CitaAtencionResumen cita)
        {
            if (cita.Estado != "Atendida" ||
                !cita.HoraFinAtencion.HasValue)
            {
                return "La cita original debe estar finalizada.";
            }

            if (!cita.RequiereControl ||
                !cita.FechaControlSugerida.HasValue)
            {
                return "La cita original no requiere seguimiento.";
            }

            if (cita.TieneSeguimientoActivo)
            {
                return "La cita ya tiene un seguimiento activo.";
            }

            return null;
        }

        // =================================================
        // 13. EJECUTAR CAMBIOS DE ESTADO
        // =================================================

        private async Task<IActionResult> EjecutarCambioAsync(
            int citaId,
            string accion,
            string mensajeExito,
            Func<int, Task> operacion)
        {
            int? usuarioId = ObtenerUsuarioId();

            if (!usuarioId.HasValue)
                return Forbid();

            if (citaId <= 0)
                return BadRequest();

            try
            {
                await operacion(usuarioId.Value);

                TempData["Exito"] = mensajeExito;
            }
            catch (SqlException ex)
            {
                RegistrarError(accion, ex);

                if (EsErrorAutorizacion(ex.Number))
                    return Forbid();

                TempData["Error"] =
                    ObtenerMensajeSeguro(ex);
            }
            catch (Exception ex)
            {
                RegistrarError(accion, ex);

                TempData["Error"] =
                    "No fue posible completar la operación.";
            }

            return RedirectToAction(
                nameof(Atender),
                new { id = citaId });
        }

        // =================================================
        // 14. CARGAR CATALOGO DE ENFERMEDADES
        // =================================================

        private async Task CargarEnfermedadesAsync(
            int usuarioId)
        {
            ViewData["Enfermedades"] =
                await _atencion.ListarEnfermedadesAsync(
                    usuarioId);
        }

        // =================================================
        // 15. RESTAURAR FORMULARIO ANTE VALIDACIONES
        // =================================================

        private async Task<IActionResult> MostrarFormularioAsync(
            AtencionMedicaFormViewModel modelo,
            int usuarioId)
        {
            try
            {
                var detalle =
                    await _atencion.ObtenerDetalleAsync(
                        modelo.CitaId,
                        usuarioId);

                if (detalle is null)
                    return NotFound();

                await CargarEnfermedadesAsync(usuarioId);

                if (detalle.Cita.Estado != "EnAtencion")
                {
                    return RedirectToAction(
                        nameof(Atender),
                        new { id = modelo.CitaId });
                }

                return View(
                    "Atender",
                    new AtencionMedicaDetalle(
                        detalle.Cita,
                        modelo));
            }
            catch (Exception ex)
            {
                RegistrarError(
                    "RESTAURAR_FORMULARIO_CLINICO",
                    ex);

                TempData["Error"] =
                    "No fue posible recuperar el formulario.";

                return RedirectToAction(nameof(Index));
            }
        }

        // =================================================
        // 16. VALIDAR ERRORES DE AUTORIZACION
        // =================================================

        private static bool EsErrorAutorizacion(int numero)
        {
            return numero is
                53010 or 53013 or
                53020 or 53023 or
                53040 or 53043 or
                53070 or 53073 or
                53090 or 53093;
        }

        // =================================================
        // 17. MOSTRAR MENSAJES SQL SEGUROS
        // =================================================

        private static string ObtenerMensajeSeguro(
            SqlException ex)
        {
            // Mostrar únicamente errores de negocio conocidos.
            // No mostrar errores internos de SQL Server.

            bool errorConocido =
                ex.Number is >= 53010 and <= 53019 ||
                ex.Number is >= 53020 and <= 53030 ||
                ex.Number is >= 53040 and <= 53055 ||
                ex.Number is >= 53070 and <= 53085 ||
                ex.Number is >= 53090 and <= 53095;

            return errorConocido
                ? ex.Message
                : "No fue posible completar la operación médica.";
        }

        // =================================================
        // 18. MENSAJES DE SEGUIMIENTO
        // =================================================

        private static string ObtenerMensajeSeguimiento(
            InvalidOperationException ex)
        {
            string[] mensajesPermitidos =
            {
                "El paciente no existe o está inactivo.",
                "El médico no existe, está inactivo o no es personal médico.",
                "El médico no tiene una duración de cita válida.",
                "La cita de origen no es válida.",
                "La cita de origen no existe.",
                "No está autorizado para programar este seguimiento.",
                "El seguimiento debe pertenecer al mismo paciente.",
                "El seguimiento debe asignarse al médico responsable.",
                "La cita original debe estar finalizada.",
                "La cita original no requiere seguimiento.",
                "La fecha del seguimiento debe ser futura.",
                "La fecha no cumple con el control médico indicado.",
                "La cita ya tiene un seguimiento activo.",
                "El médico no tiene horario disponible ese día. Revise los horarios médicos semanales.",
                "La hora está fuera del horario del médico.",
                "El paciente ya tiene otra cita activa en ese horario.",
                "Horario ocupado. No hay más espacios disponibles ese día.",
                "El médico ya tiene una cita registrada en esa fecha y hora.",
                "La cita requiere un médico activo.",
                "No fue posible reservar el horario. Intente de nuevo."
            };

            if (mensajesPermitidos.Contains(ex.Message))
                return ex.Message;

            if (ex.InnerException is null &&
                (ex.Message.StartsWith(
                    "Horario ocupado. Próxima hora disponible:",
                    StringComparison.Ordinal) ||
                 ex.Message.StartsWith(
                    "La hora está fuera del horario del médico. Siguiente hora del horario:",
                    StringComparison.Ordinal)))
            {
                return ex.Message;
            }

            return "No fue posible programar el seguimiento. " +
                   "Revise la disponibilidad e intente nuevamente.";
        }

        // =================================================
        // 19. REGISTRAR ERRORES TECNICOS
        // =================================================

        private void RegistrarError(
            string accion,
            Exception ex)
        {
            var errorSql =
                ex as SqlException ??
                ex.InnerException as SqlException;

            // Evitar incluir información clínica sensible
            // en los registros técnicos de la aplicación.

            _logger.LogWarning(
                "Error en atención médica. " +
                "Acción: {Accion}. " +
                "UsuarioId: {UsuarioId}. " +
                "Tipo: {TipoError}. " +
                "NumeroSQL: {NumeroSQL}.",
                accion,
                ObtenerUsuarioId(),
                ex.GetType().Name,
                errorSql?.Number);
        }
    }
}