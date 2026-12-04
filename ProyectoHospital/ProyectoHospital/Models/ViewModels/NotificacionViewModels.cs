namespace ProyectoHospital.Models.ViewModels
{
    public class NotificacionUsuario
    {
        public long NotificacionId { get; set; }
        public DateTime FechaHora { get; set; }
        public string Mensaje { get; set; } = string.Empty;
        public string? Paciente { get; set; }
        public int? CitaId { get; set; }
        public DateTime? FechaLectura { get; set; }

        public bool EsNueva => FechaLectura is null;
    }

    public class MisNotificacionesViewModel
    {
        public List<NotificacionUsuario> Notificaciones { get; set; } = new();
        public int Total { get; set; }
        public int Nuevas { get; set; }
        public bool SoloNuevas { get; set; }
        public int Pagina { get; set; } = 1;
        public int TamanoPagina { get; set; } = 20;
        public string? Error { get; set; }

        public int TotalPaginas =>
            Total == 0 ? 1 : (int)Math.Ceiling(Total / (double)TamanoPagina);
    }
}
