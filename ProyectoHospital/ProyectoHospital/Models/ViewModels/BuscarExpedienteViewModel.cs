using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels
{
    public class BuscarExpedienteViewModel
    {
        [Required]
        [Display(Name = "Buscar por")]
        public string TipoBusqueda { get; set; } = "Nombre";

        [StringLength(250)]
        [Display(Name = "Buscar")]
        public string? Buscar { get; set; }

        public bool BusquedaRealizada { get; set; }

        public List<ExpedienteBusquedaResultado> Resultados
        { get; set; } = new();
    }

    public record ExpedienteBusquedaResultado(
        int PacienteId,
        string? NumeroIdentificacion,
        string NombreCompleto,
        string TipoSangre,
        int? CitaId,
        DateTime? FechaUltimaCita,
        string? EstadoCita
    );
}