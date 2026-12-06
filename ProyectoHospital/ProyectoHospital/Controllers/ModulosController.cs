using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Administrador,Medico,Médico,Secretaria,Recepcion,Cliente")]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public class ModulosController : Controller
    {
        private readonly DashboardRepository _dashboard;
        private readonly NotificacionRepository _notificaciones;
        private readonly ILogger<ModulosController> _logger;

        public ModulosController(
            DashboardRepository dashboard,
            NotificacionRepository notificaciones,
            ILogger<ModulosController> logger)
        {
            _dashboard = dashboard;
            _notificaciones = notificaciones;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> Index()
        {
            string rol =
                User.IsInRole("Administrador") ? "Administrador" :
                (User.IsInRole("Medico") || User.IsInRole("Médico")) ? "Medico" :
                User.IsInRole("Secretaria") ? "Secretaria" :
                User.IsInRole("Recepcion") ? "Recepcion" : "Cliente";

            var modelo = new ModulosDashboardViewModel { Rol = rol };

            try
            {
                if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int usuarioId) || usuarioId <= 0)
                    return Forbid();

                switch (rol)
                {
                    case "Administrador":
                        modelo.Admin = await _dashboard.ObtenerAdminAsync();
                        break;
                    case "Medico":
                        modelo.Medico = await _dashboard.ObtenerMedicoAsync(usuarioId);
                        break;
                    case "Secretaria":
                        modelo.Secretaria = await _dashboard.ObtenerSecretariaAsync();
                        break;
                    case "Recepcion":
                        modelo.Recepcion = await _dashboard.ObtenerRecepcionAsync();
                        break;
                    default:
                        modelo.Cliente = await _dashboard.ObtenerClienteAsync(usuarioId);
                        modelo.Cliente.NotificacionesNuevas =
                            await _notificaciones.ContarNuevasAsync(usuarioId);
                        var (lista, _) = await _notificaciones.ListarAsync(usuarioId, false, 1, 5);
                        modelo.Cliente.UltimasNotificaciones.AddRange(lista);
                        break;
                }
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "No fue posible cargar el dashboard del rol {Rol}.", rol);
                modelo.Error = "No fue posible cargar los indicadores. Los módulos siguen disponibles.";
            }

            return View(modelo);
        }
    }
}