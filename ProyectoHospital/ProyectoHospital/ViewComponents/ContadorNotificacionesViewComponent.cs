using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.ViewComponents
{
    public class ContadorNotificacionesViewComponent : ViewComponent
    {
        private readonly NotificacionRepository _notificaciones;
        private readonly ILogger<ContadorNotificacionesViewComponent> _logger;

        public ContadorNotificacionesViewComponent(
            NotificacionRepository notificaciones,
            ILogger<ContadorNotificacionesViewComponent> logger)
        {
            _notificaciones = notificaciones;
            _logger = logger;
        }

        public async Task<IViewComponentResult> InvokeAsync()
        {
            int nuevas = 0;

            if (int.TryParse(UserClaimsPrincipal.FindFirstValue(ClaimTypes.NameIdentifier), out int usuarioId))
            {
                try
                {
                    nuevas = await _notificaciones.ContarNuevasAsync(usuarioId);
                }
                catch (Exception ex)
                {
                    _logger.LogWarning(ex, "No fue posible contar las notificaciones nuevas.");
                }
            }

            return View(nuevas);
        }
    }
}
