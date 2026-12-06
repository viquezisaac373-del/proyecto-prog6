using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using ProyectoHospital.Models.ViewModels;
using ProyectoHospital.Repositories;
using System.Security.Claims;

namespace ProyectoHospital.Controllers
{
    [Authorize(Roles = "Medico,Médico,Secretaria,Recepcion,Cliente")]
    public class NotificacionesController : Controller
    {
        private const int NotificacionesPorPagina = 20;
        private const int NotificacionesEnPanel = 10;

        private readonly NotificacionRepository _notificaciones;
        private readonly ILogger<NotificacionesController> _logger;

        public NotificacionesController(
            NotificacionRepository notificaciones,
            ILogger<NotificacionesController> logger)
        {
            _notificaciones = notificaciones;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> Index(bool nuevas = false, int pagina = 1)
        {
            var modelo = new MisNotificacionesViewModel
            {
                SoloNuevas = nuevas,
                Pagina = Math.Max(1, pagina),
                TamanoPagina = NotificacionesPorPagina
            };

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                var (lista, total) = await _notificaciones.ListarAsync(
                    usuarioId, nuevas, modelo.Pagina, modelo.TamanoPagina);

                if (lista.Count == 0 && modelo.Pagina > 1)
                {
                    modelo.Pagina = 1;
                    (lista, total) = await _notificaciones.ListarAsync(
                        usuarioId, nuevas, 1, modelo.TamanoPagina);
                }

                modelo.Notificaciones = lista;
                modelo.Total = total;
                modelo.Nuevas = await _notificaciones.ContarNuevasAsync(usuarioId);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al consultar las notificaciones del usuario {UsuarioId}.", usuarioId);
                modelo.Error = "No fue posible consultar sus notificaciones. Intente de nuevo más tarde.";
            }

            return View(modelo);
        }

        [HttpGet]
        public async Task<IActionResult> Panel()
        {
            var modelo = new MisNotificacionesViewModel { TamanoPagina = NotificacionesEnPanel };

            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                var (lista, total) = await _notificaciones.ListarAsync(usuarioId, false, 1, NotificacionesEnPanel);
                modelo.Notificaciones = lista;
                modelo.Total = total;
                modelo.Nuevas = await _notificaciones.ContarNuevasAsync(usuarioId);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al cargar el panel de notificaciones del usuario {UsuarioId}.", usuarioId);
                modelo.Error = "No fue posible cargar sus notificaciones.";
            }

            return PartialView("_Panel", modelo);
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> MarcarVista(long id, bool nuevas = false, int pagina = 1)
        {
            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                await _notificaciones.MarcarVistaAsync(id, usuarioId);

                if (EsAjax())
                    return Json(new { ok = true, nuevas = await _notificaciones.ContarNuevasAsync(usuarioId) });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al marcar la notificación {NotificacionId} como vista.", id);

                if (EsAjax())
                    return Json(new { ok = false });

                TempData["Error"] = "No fue posible marcar la notificación como vista.";
            }

            return RedirectToAction(nameof(Index), new { nuevas, pagina });
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> MarcarTodas(bool nuevas = false)
        {
            if (!ObtenerUsuarioActual(out int usuarioId))
                return Forbid();

            try
            {
                int marcadas = await _notificaciones.MarcarTodasAsync(usuarioId);

                if (EsAjax())
                    return Json(new { ok = true, nuevas = 0 });

                TempData["Exito"] = marcadas == 1
                    ? "Se marcó 1 notificación como vista."
                    : $"Se marcaron {marcadas} notificaciones como vistas.";
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error al marcar todas las notificaciones como vistas.");

                if (EsAjax())
                    return Json(new { ok = false });

                TempData["Error"] = "No fue posible marcar las notificaciones como vistas.";
            }

            return RedirectToAction(nameof(Index), new { nuevas });
        }

        private bool EsAjax() =>
            string.Equals(Request.Headers["X-Requested-With"], "XMLHttpRequest", StringComparison.Ordinal);

        private bool ObtenerUsuarioActual(out int usuarioId) =>
            int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out usuarioId);
    }
}
