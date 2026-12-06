using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Administrador,Secretaria,Recepcion,Medico,Médico")]
    public class EmergenciasController : Controller
    {
        private const int MaximoDiasAnticipacion = 365;

        private readonly CitaRepository _citas;
        private readonly ILogger<EmergenciasController> _logger;

        public EmergenciasController(
            CitaRepository citas,
            ILogger<EmergenciasController> logger)
        {
            _citas = citas;
            _logger = logger;
        }

        // Pantalla principal de emergencias.

        [HttpGet]
        [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
        public async Task<IActionResult> Index(DateTime? fechaDashboard)
        {
            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            var modelo = new EmergenciasIndexViewModel();
            if (!ModelState.IsValid || fechaDashboard?.Date == DateTime.MaxValue.Date)
            {
                modelo.Error = "Seleccione una fecha válida para el dashboard.";
                return View(modelo);
            }

            try
            {
                int? medicoRestringido = null;
                if (!User.IsInRole("Administrador") && !User.IsInRole("Secretaria") && !User.IsInRole("Recepcion"))
                {
                    medicoRestringido = await _citas.ObtenerMedicoActivoEmergenciasAsync(usuarioId);
                    if (!medicoRestringido.HasValue) return Forbid();
                }
                modelo.MedicoId = medicoRestringido;
                modelo.Dashboard = await _citas.ConsultarDashboardEmergenciasAsync(
                    medicoRestringido, fechaDashboard?.Date);
                // El listado siempre contiene todas las emergencias autorizadas.
                modelo.Emergencias = await _citas.ConsultarEmergenciasAsync(modelo);
            }
            catch (Exception ex)
            {
                await RegistrarErrorAsync(usuarioId, "Consultar emergencias", ex);
                modelo.Error = "No fue posible consultar las emergencias.";
            }
            return View(modelo);
        }

        [HttpGet]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
        public async Task<IActionResult> Valoracion(int id, bool soloConsulta = false)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (id <= 0) return BadRequest();
            try
            {
                var detalle = await _citas.ObtenerValoracionEmergenciaAsync(id, usuarioId);
                if (detalle is null) return NotFound();
                ViewData["SoloConsulta"] = soloConsulta;
                return View(detalle);
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al consultar valoración: {Tipo}", ex.GetType().Name);
                TempData["ErrorValoracion"] = "No fue posible consultar la valoración.";
                return RedirectToAction(nameof(Index));
            }
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        public async Task<IActionResult> GuardarValoracion([Bind(Prefix = "Formulario")] ValoracionEmergenciaForm formulario)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (formulario.CitaId <= 0) return BadRequest();
            try
            {
                if (!ModelState.IsValid)
                {
                    var detalle = await _citas.ObtenerValoracionEmergenciaAsync(formulario.CitaId, usuarioId);
                    if (detalle is null) return NotFound();
                    if (!detalle.PuedeEditar) return RedirectToAction(nameof(Valoracion), new { id = formulario.CitaId });
                    detalle.Formulario = formulario;
                    return View("Valoracion", detalle);
                }
                int alertas = await _citas.GuardarValoracionEmergenciaAsync(formulario, usuarioId);
                TempData["Exito"] = alertas > 0
                        ? $"Valoración guardada. Alertas críticas generadas: {alertas}."
                        : "Valoración guardada correctamente.";

                return RedirectToAction(nameof(Index));
            }
            catch (UnauthorizedAccessException) { return NotFound(); }
            catch (InvalidOperationException ex) when (ex.InnerException is null)
            {
                // Mensajes de reglas de negocio, no datos clínicos.
                TempData["ErrorValoracion"] = ex.Message;
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al guardar valoración: {Tipo}", ex.GetType().Name);
                TempData["ErrorValoracion"] = "No fue posible guardar la valoración.";
            }
            return RedirectToAction(nameof(Valoracion), new { id = formulario.CitaId });
        }

        [HttpGet]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
        public async Task<IActionResult> Documentos(int id)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (id <= 0) return BadRequest();
            try
            {
                var pagina = await _citas.ConsultarDocumentosEmergenciaAsync(id, usuarioId);
                if (pagina is null) return NotFound();
                return View(pagina);
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al consultar documentos: {Tipo}", ex.GetType().Name);
                TempData["ErrorValoracion"] = "No fue posible consultar los documentos.";
                return RedirectToAction(nameof(Valoracion), new { id });
            }
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        [RequestSizeLimit(6291456)]
        [RequestFormLimits(MultipartBodyLengthLimit = 6291456)]
        public async Task<IActionResult> AdjuntarDocumento(int id, Microsoft.AspNetCore.Http.IFormFile? archivo)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (id <= 0) return BadRequest();
            try
            {
                if (archivo is null || archivo.Length <= 0 || archivo.Length > 5242880)
                    throw new InvalidOperationException("Seleccione un archivo de hasta 5 MB.");
                string nombre = System.IO.Path.GetFileName(archivo.FileName.Replace('\\', '/')).Trim();
                if (nombre.Length == 0 || nombre.Length > 255 || nombre.Any(char.IsControl))
                    throw new InvalidOperationException("El nombre del archivo no es válido.");
                string extension = System.IO.Path.GetExtension(nombre).ToLowerInvariant();
                using var memoria = new System.IO.MemoryStream();
                await archivo.CopyToAsync(memoria);
                byte[] bytes = memoria.ToArray();
                if (bytes.Length == 0 || bytes.Length > 5242880)
                    throw new InvalidOperationException("El tamaño del archivo no es válido.");
                string? tipo = TipoDocumentoEmergencia(extension, bytes);
                if (tipo is null)
                    throw new InvalidOperationException("Solo se aceptan PDF, JPG, JPEG y PNG con una firma de archivo válida.");
                await _citas.AdjuntarDocumentoEmergenciaAsync(id, usuarioId, nombre, tipo, bytes);
                TempData["ExitoDocumentos"] = "Documento adjuntado correctamente.";
            }
            catch (UnauthorizedAccessException) { return NotFound(); }
            catch (InvalidOperationException ex) when (ex.InnerException is null) { TempData["ErrorDocumentos"] = ex.Message; }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al adjuntar documento: {Tipo}", ex.GetType().Name);
                TempData["ErrorDocumentos"] = "No fue posible adjuntar el documento.";
            }
            return RedirectToAction(nameof(Documentos), new { id });
        }

        // Comprobar extensión y firma básica, no confiar en ContentType del navegador.
        private static string? TipoDocumentoEmergencia(string extension, byte[] bytes)
        {
            bool Comienza(byte[] firma) => bytes.Length >= firma.Length && bytes.Take(firma.Length).SequenceEqual(firma);
            bool Termina(byte[] firma) => bytes.Length >= firma.Length && bytes.Skip(bytes.Length - firma.Length).SequenceEqual(firma);
            if (extension == ".pdf" && Comienza(new byte[] { 37, 80, 68, 70, 45 }))
            {
                string cola = System.Text.Encoding.ASCII.GetString(bytes, Math.Max(0, bytes.Length - 1024), Math.Min(bytes.Length, 1024));
                if (cola.TrimEnd(' ', '\r', '\n', '\t').EndsWith("%%EOF", StringComparison.Ordinal)) return "application/pdf";
            }
            if ((extension == ".jpg" || extension == ".jpeg") && Comienza(new byte[] { 255, 216, 255 }) && Termina(new byte[] { 255, 217 })) return "image/jpeg";
            if (extension == ".png" && Comienza(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }) && Termina(new byte[] { 73, 69, 78, 68, 174, 66, 96, 130 })) return "image/png";
            return null;
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        public async Task<IActionResult> DesactivarDocumento(int id, int documentoId, string? motivo)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (id <= 0 || documentoId <= 0) return BadRequest();
            try
            {
                if (string.IsNullOrWhiteSpace(motivo) || motivo.Trim().Length > 500)
                    throw new InvalidOperationException("Indique un motivo válido de hasta 500 caracteres.");
                await _citas.DesactivarDocumentoEmergenciaAsync(id, documentoId, usuarioId, motivo.Trim());
                TempData["ExitoDocumentos"] = "Documento desactivado correctamente.";
            }
            catch (UnauthorizedAccessException) { return NotFound(); }
            catch (InvalidOperationException ex) when (ex.InnerException is null) { TempData["ErrorDocumentos"] = ex.Message; }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al desactivar documento: {Tipo}", ex.GetType().Name);
                TempData["ErrorDocumentos"] = "No fue posible desactivar el documento.";
            }
            return RedirectToAction(nameof(Documentos), new { id });
        }

        [HttpGet]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
        public async Task<IActionResult> DescargarDocumento(int id, int documentoId)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (id <= 0 || documentoId <= 0) return BadRequest();
            try
            {
                var archivo = await _citas.DescargarDocumentoEmergenciaAsync(id, documentoId, usuarioId);
                if (archivo is null) return NotFound();
                Response.Headers["X-Content-Type-Options"] = "nosniff";
                return File(archivo.Contenido, "application/octet-stream", archivo.Nombre);
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al descargar documento: {Tipo}", ex.GetType().Name);
                return StatusCode(500, "No fue posible descargar el documento.");
            }
        }

        [HttpGet]
        [Authorize(Roles = "Administrador,Medico,Médico")]
        [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
        public async Task<IActionResult> HojaEmergencia(int id)
        {
            if (!ObtenerUsuarioActual(out int usuarioId)) return Forbid();
            if (id <= 0) return BadRequest();
            try
            {
                var hoja = await _citas.ObtenerHojaEmergenciaAsync(id, usuarioId);
                if (hoja is null) return NotFound();
                return View(hoja);
            }
            catch (Exception ex)
            {
                _logger.LogWarning("Error al consultar hoja de emergencia: {Tipo}", ex.GetType().Name);
                TempData["ErrorValoracion"] = "No fue posible generar la hoja de emergencia.";
                return RedirectToAction(nameof(Valoracion), new { id });
            }
        }

        // Abrir formulario de registro.

        [HttpGet]
        [Authorize(Roles = "Administrador,Secretaria,Recepcion")]
        public async Task<IActionResult> Registrar()
        {
            var emergencia = new EmergenciaRegistroViewModel
            {
                Fecha = DateTime.Today
            };

            return View(
                await ConstruirRegistroAsync(emergencia));
        }

        // Cargar formulario de registro en panel modal.

        [HttpGet]
        [ResponseCache(NoStore = true,
            Location = ResponseCacheLocation.None)]
        [Authorize(Roles = "Administrador,Secretaria,Recepcion")]
        public async Task<IActionResult> RegistrarPanel()
        {
            var emergencia = new EmergenciaRegistroViewModel
            {
                Fecha = DateTime.Today
            };

            var modelo =
                await ConstruirRegistroAsync(emergencia);

            return PartialView("_Registrar", modelo);
        }

        // Consultar conflictos antes de registrar una emergencia.

        [HttpGet]
        [ResponseCache(NoStore = true,
            Location = ResponseCacheLocation.None)]
        [Authorize(Roles = "Administrador,Secretaria,Recepcion")]
        public async Task<IActionResult> ConsultarConflictos(
            int pacienteId,
            int empleadoId,
            DateTime? fecha,
            string? hora)
        {
            if (!ModelState.IsValid ||
                pacienteId <= 0 ||
                empleadoId <= 0 ||
                !fecha.HasValue ||
                string.IsNullOrWhiteSpace(hora))
            {
                return BadRequest(new
                {
                    puedeRegistrar = false,
                    mensaje = "Complete los datos para consultar los conflictos."
                });
            }

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            DateTime? inicio =
                CombinarFechaHora(fecha, hora);

            if (!inicio.HasValue || !ModelState.IsValid)
            {
                return BadRequest(new
                {
                    puedeRegistrar = false,
                    mensaje = "Seleccione una fecha y hora válidas."
                });
            }

            try
            {
                var resultado =
                    await _citas.ConsultarConflictosEmergenciaAsync(
                        pacienteId,
                        empleadoId,
                        inicio.Value);

                return Json(resultado);
            }
            catch (Exception ex)
            {
                await RegistrarErrorAsync(
                    usuarioId,
                    "Consultar conflictos de emergencia",
                    ex);

                return StatusCode(500, new
                {
                    puedeRegistrar = false,
                    mensaje = "No fue posible consultar las citas afectadas."
                });
            }
        }

        // Consultar horarios disponibles para emergencias.

        [HttpGet]
        [ResponseCache(NoStore = true,
            Location = ResponseCacheLocation.None)]
        [Authorize(Roles = "Administrador,Secretaria,Recepcion")]
        public async Task<IActionResult> HorasDisponibles(
            int empleadoId,
            DateTime? fecha,
            int pacienteId)
        {
            if (!ModelState.IsValid ||
                empleadoId <= 0 ||
                pacienteId <= 0 ||
                !fecha.HasValue)
            {
                return BadRequest(new
                {
                    mensaje = "Seleccione un paciente, médico y fecha válidos."
                });
            }

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                var resultado =
                    await _citas.ObtenerHorasEmergenciaAsync(
                        empleadoId,
                        fecha.Value,
                        pacienteId);

                return Json(resultado);
            }
            catch (Exception ex)
            {
                await RegistrarErrorAsync(
                    usuarioId,
                    "Consultar horarios de emergencias",
                    ex);

                return StatusCode(500, new
                {
                    mensaje = "No fue posible consultar los horarios médicos."
                });
            }
        }

        // Procesar formulario de registro
        [HttpPost]
        [ValidateAntiForgeryToken]
        [Authorize(Roles = "Administrador,Secretaria,Recepcion")]
        public async Task<IActionResult> Registrar(
            [Bind(Prefix = "Emergencia")]
            EmergenciaRegistroViewModel emergencia)
        {
            // 1. Verificar usuario conectado.

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            // 2. Validar motivo, fecha y hora.

            emergencia.Motivo =
                emergencia.Motivo?.Trim() ?? string.Empty;

            emergencia.FechaHora = CombinarFechaHora(
                emergencia.Fecha,
                emergencia.Hora);

            if (emergencia.Motivo.Length < 5 ||
                emergencia.Motivo.Length > 300)
            {
                ModelState.AddModelError(
                    "Emergencia.Motivo",
                    "El motivo debe tener entre 5 y 300 caracteres.");
            }

            // 3. Validar la propuesta confirmada.

            if (string.IsNullOrWhiteSpace(
                emergencia.PlanConfirmado))
            {
                ModelState.AddModelError(
                    "Emergencia.PlanConfirmado",
                    "Debe consultar los conflictos antes de registrar.");
            }

            // 4. Comprobar las validaciones del formulario.

            if (!ModelState.IsValid ||
                !emergencia.FechaHora.HasValue)
            {
                var errores = ModelState.Values
                    .SelectMany(v => v.Errors)
                    .Select(e =>
                        string.IsNullOrWhiteSpace(e.ErrorMessage)
                            ? "Existe un dato no válido."
                            : e.ErrorMessage)
                    .Distinct()
                    .ToList();

                return BadRequest(new
                {
                    exito = false,
                    mensaje = "Revise los datos de la emergencia.",
                    errores
                });
            }

            try
            {
                // 5. Ejecutar el registro definitivo.

                var resultado =
                    await _citas.RegistrarEmergenciaAsync(
                        emergencia,
                        usuarioId);

                // 6. Devolver el resultado al formulario.

                return Json(new
                {
                    exito = true,

                    mensaje =
                        "La emergencia se registró correctamente.",

                    citaId = resultado.CitaId,

                    totalReagendamientos =
                        resultado.TotalReagendamientos,

                    totalNotificaciones =
                        resultado.TotalNotificaciones,

                    citasReagendadas =
                        resultado.CitasReagendadas
                });
            }
            catch (InvalidOperationException ex)
            {
                // 7. Informar errores de reglas de negocio.

                await RegistrarErrorAsync(
                    usuarioId,
                    "Registrar emergencia",
                    ex);

                return Conflict(new
                {
                    exito = false,
                    mensaje = ex.Message
                });
            }
            catch (Exception ex)
            {
                // 8. Registrar errores inesperados.

                await RegistrarErrorAsync(
                    usuarioId,
                    "Registrar emergencia",
                    ex);

                return StatusCode(500, new
                {
                    exito = false,

                    mensaje =
                        "No fue posible registrar la emergencia."
                });
            }
        }

        // Cargar pacientes y médicos.

        private async Task<EmergenciaRegistroPaginaViewModel>
            ConstruirRegistroAsync(
                EmergenciaRegistroViewModel emergencia)
        {
            var pagina = new EmergenciaRegistroPaginaViewModel
            {
                Emergencia = emergencia
            };

            try
            {
                pagina.Pacientes =
                    await _citas.ListarPacientesActivosAsync();

                pagina.Medicos =
                    await _citas.ListarMedicosAsync(
                        soloDisponibles: true);
            }
            catch (Exception ex)
            {
                _logger.LogError(
                    ex,
                    "Error al cargar el formulario de emergencias.");

                pagina.Error =
                    "No fue posible cargar los pacientes y médicos.";

                ModelState.AddModelError(
                    string.Empty,
                    pagina.Error);
            }

            return pagina;
        }

        // Validar y combinar fecha y hora.

        private DateTime? CombinarFechaHora(
            DateTime? fecha,
            string? hora)
        {
            if (!fecha.HasValue ||
                string.IsNullOrWhiteSpace(hora))
            {
                return null;
            }

            if (!TimeSpan.TryParseExact(
                hora,
                @"hh\:mm",
                null,
                out TimeSpan valor))
            {
                ModelState.AddModelError(
                    "Emergencia.Hora",
                    "Seleccione una hora válida.");

                return null;
            }

            DateTime resultado =
                fecha.Value.Date.Add(valor);

            if (resultado <= DateTime.Now)
            {
                ModelState.AddModelError(
                    "Emergencia.Hora",
                    "La emergencia debe registrarse en una fecha y hora futuras.");

                return null;
            }

            if (resultado.Date >
                DateTime.Today.AddDays(MaximoDiasAnticipacion))
            {
                ModelState.AddModelError(
                    "Emergencia.Fecha",
                    $"La fecha no puede superar los {MaximoDiasAnticipacion} días de anticipación.");

                return null;
            }

            return resultado;
        }

        // Obtener usuario conectado.

        private bool ObtenerUsuarioActual(out int usuarioId)
        {
            return int.TryParse(
                User.FindFirstValue(ClaimTypes.NameIdentifier),
                out usuarioId)
                && usuarioId > 0;
        }

        // Registrar errores en la bitácora.

        private async Task RegistrarErrorAsync(
            int usuarioId,
            string accion,
            Exception ex)
        {
            _logger.LogError(
                ex,
                "Error en la operación {Accion}.",
                accion);

            try
            {
                await _citas.RegistrarErrorAsync(
                    usuarioId,
                    accion,
                    ex,
                    "EmergenciasController");
            }
            catch (Exception exBitacora)
            {
                _logger.LogError(
                    exBitacora,
                    "No fue posible registrar el error en BitacoraErrores.");
            }
        }
    }
}
