using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Administrador,Secretaria,Recepcion")]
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

        // Pantalla principal de emergencias
        [HttpGet]
        public IActionResult Index()
        {
            var modelo = new EmergenciasIndexViewModel();

            return View(modelo);
        }

        // Abrir formulario de registro
        [HttpGet]
        public async Task<IActionResult> Registrar()
        {
            var emergencia = new EmergenciaRegistroViewModel
            {
                Fecha = DateTime.Today
            };

            return View(
                await ConstruirRegistroAsync(emergencia));
        }

        // Cargar formulario de registro en panel modal
        [HttpGet]
        [ResponseCache(NoStore = true,
            Location = ResponseCacheLocation.None)]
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

        // Procesar formulario de registro
        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Registrar(
            [Bind(Prefix = "Emergencia")]
            EmergenciaRegistroViewModel emergencia)
        {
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

            if (!ModelState.IsValid)
            {
                return View(
                    await ConstruirRegistroAsync(emergencia));
            }

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            // El registro permanecera bloqueado hasta
            // implementar la prioridad y el reagendamiento.
            ModelState.AddModelError(
                string.Empty,
                "El registro prioritario de emergencias todavía no está habilitado.");

            return View(
                await ConstruirRegistroAsync(emergencia));
        }

        // Cargar pacientes y medicos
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

        // Validar y combinar fecha y hora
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

        // Obtener usuario conectado
        private bool ObtenerUsuarioActual(out int usuarioId)
        {
            return int.TryParse(
                User.FindFirstValue(ClaimTypes.NameIdentifier),
                out usuarioId)
                && usuarioId > 0;
        }

        // Registrar errores en la bitacora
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
                    ex);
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