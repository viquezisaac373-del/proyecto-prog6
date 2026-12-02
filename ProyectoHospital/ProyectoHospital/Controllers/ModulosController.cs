using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace ProyectoHospital.Controllers
{
    // Panel de módulos disponibles según el rol del usuario.
    [Authorize(Roles = "Administrador,Medico,Médico,Secretaria,Recepcion,Cliente")]
    public class ModulosController : Controller
    {
        [HttpGet]
        public IActionResult Index() => View();
    }
}