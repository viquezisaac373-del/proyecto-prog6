using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using ProyectoHospital.Services;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    // HU09: Controlador del mantenimiento de pacientes.
    // Provisionalmente, HU09 solo admite administradores hasta definir
    // la matriz de permisos por roles hospitalarios con el equipo.
    [Authorize(Roles = "Administrador")]
    public class PacientesController : Controller
    {
        private readonly PacienteRepository _pacientes;
        private readonly ILogger<PacientesController> _logger;

        // Los servicios son proporcionados por ASP.NET Core.
        public PacientesController(
            PacienteRepository pacientes,
            ILogger<PacientesController> logger)
        {
            _pacientes = pacientes;
            _logger = logger;
        }

        // GET: /Pacientes
        // Consulta los pacientes registrados y muestra el listado.
        [HttpGet]
        public async Task<IActionResult> Index()
        {
            var pacientes = await _pacientes.ListarAsync();

            return View(pacientes);
        }

        // GET: /Pacientes/Create
        // Muestra el formulario de registro.
        [HttpGet]
        public IActionResult Create()
        {
            return View(new PacienteFormViewModel());
        }

        // POST: /Pacientes/Create
        // Recibe los datos del formulario y registra al paciente.
        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Create(
            PacienteFormViewModel modelo)
        {
            if (modelo.PacienteId != 0) return BadRequest();

            // ND se reserva al flujo especializado de recién nacidos.
            // No basta ocultarlo en el selector: se valida también en POST.
            if (modelo.TipoSangre == "ND")
                ModelState.AddModelError(nameof(modelo.TipoSangre),
                    "Para el alta general debe seleccionar una tipificación registrada.");

            // Validar los datos recibidos antes de enviarlos a SQL Server.
            if (!ModelState.IsValid)
            {
                return View(modelo);
            }
            // Obtener la identidad del usuario autenticado.
            // Nunca confiar en un UsuarioId enviado desde el formulario.
            if (!int.TryParse(
                    User.FindFirstValue(ClaimTypes.NameIdentifier),
                    out int usuarioId) || usuarioId <= 0)
            {
                _logger.LogWarning(
                    "Intento de registrar un paciente sin UsuarioId válido.");

                return Forbid();
            }
            try
            {
                // Ejecutar usp_RegistrarPaciente mediante el repositorio.
                int pacienteId = await _pacientes.RegistrarAsync(modelo, usuarioId);

                // Mostrar confirmación después del registro.
                TempData["MensajeExito"] =
                    $"Paciente registrado correctamente. ID: {pacienteId}.";

                // Regresar al listado para comprobar el resultado.
                return RedirectToAction(nameof(Index));
            }
            // HU09 - T03
            // SQL Server utiliza los errores 2601 y 2627
            // cuando se intenta registrar un valor que debe ser único.
            catch (SqlException ex)
                when (ex.Number == 2601 || ex.Number == 2627)
            {
                // Registrar el evento sin mostrar detalles técnicos al usuario.
                await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                    .RegistrarAsync(HttpContext, "IDENTIFICACION_DUPLICADA", ex);

                // Mostrar el mensaje junto al campo correspondiente.
                ModelState.AddModelError(
                    nameof(modelo.NumeroIdentificacion),
                    "Ya existe un paciente registrado con esta identificación.");

                // Conservar los datos del formulario para su corrección.
                return View(modelo);
            }
            catch (SqlException ex)
            {
                // Registrar el error para diagnóstico sin exponer
                // detalles internos de SQL Server al usuario.
                await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                    .RegistrarAsync(HttpContext, "FALLO_REGISTRO_PACIENTE", ex);

                ModelState.AddModelError(
                    string.Empty,
                    "No fue posible registrar al paciente. " +
                    "Verifique los datos o contacte al administrador.");

                return View(modelo);
            }
            catch (Exception ex)
            {
                await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                    .RegistrarAsync(HttpContext, "FALLO_REGISTRO_PACIENTE", ex);

                ModelState.AddModelError(
                    string.Empty,
                    "Ocurrió un error al procesar el registro.");

                return View(modelo);
            }
        }

        // GET: /Pacientes/Edit/3
        // Recupera el paciente y reutiliza el formulario existente.
        [HttpGet]
        public async Task<IActionResult> Edit(int id)
        {
            var modelo = await _pacientes.ObtenerParaEdicionAsync(id);

            if (modelo == null)
            {
                await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                    .RegistrarAsync(HttpContext, "EDICION_PACIENTE_NO_DISPONIBLE");
                TempData["MensajeError"] = "El paciente no existe o está inactivo. Si corresponde, reactívelo antes de editar.";
                return RedirectToAction(nameof(Index));
            }

            return View("Create", modelo);
        }

        // POST: /Pacientes/Edit
        // Guarda los cambios realizados al paciente.
        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Edit(PacienteFormViewModel modelo)
        {
            if (modelo.PacienteId <= 0)
                return BadRequest();

            if (!ModelState.IsValid)
                return View("Create", modelo);
            // Obtener el identificador del usuario autenticado.
            if (!int.TryParse(
                    User.FindFirstValue(ClaimTypes.NameIdentifier),
                    out int usuarioId) || usuarioId <= 0)
            {
                _logger.LogWarning(
                    "Intento de editar un paciente sin UsuarioId válido.");

                return Forbid();
            }
            try
            {
                bool actualizado = await _pacientes.ActualizarAsync(
                    modelo,
                    usuarioId);

                if (!actualizado)
                {
                    await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                        .RegistrarAsync(HttpContext, "EDICION_PACIENTE_NO_DISPONIBLE");
                    TempData["MensajeError"] = "El paciente no está disponible para edición. Revise su estado.";
                    return RedirectToAction(nameof(Index));
                }

                TempData["MensajeExito"] =
                    "Los datos del paciente se actualizaron correctamente.";

                return RedirectToAction(nameof(Index));
            }
            catch (SqlException ex)
                when (ex.Number == 2601 || ex.Number == 2627)
            {
                ModelState.AddModelError(
                    nameof(modelo.NumeroIdentificacion),
                    "Ya existe otro paciente con esta identificación.");

                return View("Create", modelo);
            }
            catch (SqlException ex)
            {
                await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                    .RegistrarAsync(HttpContext, "FALLO_EDICION_PACIENTE", ex);

                ModelState.AddModelError(
                    string.Empty,
                    "No se pudieron guardar los cambios.");

                return View("Create", modelo);
            }
        }

        // POST: /Pacientes/Desactivar/3
        // No elimina registros de la base de datos.
        [HttpPost]
        [ValidateAntiForgeryToken]
        public Task<IActionResult> Desactivar(int id) => CambiarEstadoPacienteAsync(id, false);

        [HttpPost]
        [ValidateAntiForgeryToken]
        public Task<IActionResult> Reactivar(int id) => CambiarEstadoPacienteAsync(id, true);

        private async Task<IActionResult> CambiarEstadoPacienteAsync(int id, bool activar)
        {
            // Obtener el identificador del usuario autenticado.
            if (!int.TryParse(
                    User.FindFirstValue(ClaimTypes.NameIdentifier),
                    out int usuarioId) || usuarioId <= 0)
            {
                _logger.LogWarning(
                    "Intento de desactivar un paciente sin UsuarioId válido.");

                return Forbid();
            }

            try
            {
                bool resultado = await _pacientes.CambiarEstadoAsync(id, activar, usuarioId);
                if (!resultado)
                    await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                        .RegistrarAsync(HttpContext, "CAMBIO_ESTADO_PACIENTE_NO_DISPONIBLE");

                TempData[resultado ? "MensajeExito" : "MensajeError"] =
                    resultado
                        ? (activar ? "Paciente reactivado correctamente." : "Paciente desactivado correctamente.")
                        : "El paciente no existe o ya tiene el estado solicitado.";
            }
            catch (SqlException ex)
            {
                string referencia = await HttpContext.RequestServices.GetRequiredService<RegistroIncidentesHttp>()
                    .RegistrarAsync(HttpContext, "FALLO_ESTADO_PACIENTE", ex);

                TempData["MensajeError"] =
                    $"No fue posible cambiar el estado del paciente. Referencia: {referencia}.";
            }

            return RedirectToAction(nameof(Index));
        }

    }
}