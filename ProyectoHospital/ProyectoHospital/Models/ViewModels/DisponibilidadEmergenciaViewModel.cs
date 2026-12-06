namespace ProyectoHospital.Models.ViewModels
{
    public class DisponibilidadEmergenciaViewModel
    {
        public List<HoraEmergenciaOpcion> Horas { get; set; } = new();

        public string? Mensaje { get; set; }
    }

    public class HoraEmergenciaOpcion
    {
        public string Hora { get; set; } = string.Empty;

        public string Estado { get; set; } = "Bloqueada";

        public string Mensaje { get; set; } = string.Empty;

        public bool PuedeSeleccionar =>
            Estado == "Libre" ||
            Estado == "RequiereReagendamiento";
    }
}