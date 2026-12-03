using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels
{
    // Modelo para registrar una emergencia
    public class EmergenciaRegistroViewModel
    {
        [Display(Name = "Paciente")]
        [Range(1, int.MaxValue,
            ErrorMessage = "Seleccione un paciente.")]
        public int PacienteId { get; set; }

        [Display(Name = "Médico")]
        [Range(1, int.MaxValue,
            ErrorMessage = "Seleccione un médico.")]
        public int EmpleadoId { get; set; }

        [Display(Name = "Fecha")]
        [Required(ErrorMessage = "Indique la fecha.")]
        [DataType(DataType.Date)]
        public DateTime? Fecha { get; set; } = DateTime.Today;

        [Display(Name = "Hora")]
        [Required(ErrorMessage = "Seleccione una hora.")]
        public string? Hora { get; set; }

        public DateTime? FechaHora { get; set; }

        public string TipoCita => "Emergencia";

        [Display(Name = "Motivo de la emergencia")]
        [Required(ErrorMessage = "Indique el motivo de la emergencia.")]
        [StringLength(300, MinimumLength = 5,
            ErrorMessage = "El motivo debe tener entre 5 y 300 caracteres.")]
        public string Motivo { get; set; } = string.Empty;
    }

    // Modelo para las citas afectadas por una emergencia
    public class EmergenciaCitaAfectada
    {
        public int CitaId { get; set; }

        public int PacienteId { get; set; }

        public string Paciente { get; set; } = string.Empty;

        public string Medico { get; set; } = string.Empty;

        public string TipoCita { get; set; } = string.Empty;

        public string Estado { get; set; } = string.Empty;

        public DateTime FechaHoraAnterior { get; set; }

        public DateTime? FechaHoraNueva { get; set; }

        public bool PuedeReagendar { get; set; }

        public string? Mensaje { get; set; }
    }

    // Modelo para los horarios de emergencia
    public class EmergenciaHorario
    {
        public string Hora { get; set; } = string.Empty;

        public bool Ocupado { get; set; }

        public bool PuedeRegistrar { get; set; }

        public string? Mensaje { get; set; }
    }

    // Resultado de la consulta de horarios
    public class EmergenciaHorariosResultado
    {
        public List<EmergenciaHorario> Horarios { get; set; } = new();

        public string? Mensaje { get; set; }
    }

    // Modelo para revisar conflictos antes de confirmar
    public class EmergenciaConflictosResultado
    {
        public bool PuedeRegistrar { get; set; }

        public List<EmergenciaCitaAfectada> CitasAfectadas
        { get; set; } = new();

        public string? Mensaje { get; set; }

        public bool TieneConflictos => CitasAfectadas.Count > 0;
    }

    // Modelo para cargar el formulario de registro
    public class EmergenciaRegistroPaginaViewModel
    {
        public EmergenciaRegistroViewModel Emergencia
        { get; set; } = new();

        public List<OpcionCita> Pacientes { get; set; } = new();

        public List<OpcionCita> Medicos { get; set; } = new();

        public List<EmergenciaCitaAfectada> CitasAfectadas
        { get; set; } = new();

        public string? Error { get; set; }
    }

    // Resultado del registro de una emergencia
    public class EmergenciaRegistroResultado
    {
        public int CitaId { get; set; }

        public int TotalReagendamientos { get; set; }

        public int TotalNotificaciones { get; set; }

        public List<EmergenciaCitaAfectada> CitasReagendadas
        { get; set; } = new();
    }

    // Modelo para el listado de emergencias
    public class EmergenciasIndexViewModel
    {
        public List<CitaListado> Emergencias { get; set; } = new();

        public List<OpcionCita> Medicos { get; set; } = new();

        public DateTime? Desde { get; set; }

        public DateTime? Hasta { get; set; }

        public string? Paciente { get; set; }

        public int? MedicoId { get; set; }

        public string? Estado { get; set; }

        public string? Error { get; set; }

        public int Total => Emergencias.Count;
    }
}