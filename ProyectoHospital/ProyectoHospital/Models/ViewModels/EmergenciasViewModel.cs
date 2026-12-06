using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels
{
    // Modelo para registrar una emergencia
    public class EmergenciaRegistroViewModel
    {
        public string? PlanConfirmado { get; set; }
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
        public string? TokenPlan { get; set; }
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
        public List<EmergenciaFila> Emergencias { get; set; } = new();

        public EmergenciasDashboard? Dashboard { get; set; }

        public string? Triaje { get; set; }

        public List<OpcionCita> Medicos { get; set; } = new();

        public DateTime? Desde { get; set; }

        public DateTime? Hasta { get; set; }

        public string? Paciente { get; set; }

        public int? MedicoId { get; set; }

        public string? Estado { get; set; }

        public string? Error { get; set; }

        public int Total => Emergencias.Count;
    }

    public class EmergenciaFila
    {
        public int CitaId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public string Medico { get; set; } = string.Empty;
        public DateTime FechaHora { get; set; }
        public string Motivo { get; set; } = string.Empty;
        public string Estado { get; set; } = string.Empty;
        public string? Triaje { get; set; }
    }

    public class EmergenciasDashboard
    {
        public DateTime? Fecha { get; set; }
        public int Total { get; set; }
        public int CriticasActivas { get; set; }
        public int EnEspera { get; set; }
        public int Atendidas { get; set; }
        public decimal? PromedioEsperaMin { get; set; }
        public List<EmergenciaTriajeTotal> Clasificaciones { get; set; } = new();
    }

    public class EmergenciaTriajeTotal
    {
        public string Nombre { get; set; } = string.Empty;
        public int Total { get; set; }
        public string Color => Nombre switch
        {
            "Rojo" => "#DC2626",
            "Naranja" => "#EA580C",
            "Amarillo" => "#CA8A04",
            "Verde" => "#16A34A",
            "Azul" => "#2563EB",
            _ => "#6C757D"
        };
    }

    public class ValoracionEmergenciaForm
    {
        [Range(1, int.MaxValue)]
        public int CitaId { get; set; }

        [Required(ErrorMessage = "Seleccione el triaje.")]
        [RegularExpression("^(Rojo|Naranja|Amarillo|Verde|Azul)$", ErrorMessage = "Clasificación no válida.")]
        public string? Triaje { get; set; }

        [StringLength(500, ErrorMessage = "El diagnóstico preliminar no puede superar 500 caracteres.")]
        public string? DiagnosticoPreliminar { get; set; }

        [StringLength(1000, ErrorMessage = "El tratamiento no puede superar 1000 caracteres.")]
        public string? TratamientoEmergencia { get; set; }

        [Required]
        public string? Version { get; set; }
    }

    public class ValoracionEmergenciaDetalle
    {
        public ValoracionEmergenciaForm Formulario { get; set; } = new();
        public int PacienteId { get; set; }
        public int EmpleadoId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public string Medico { get; set; } = string.Empty;
        public DateTime FechaHora { get; set; }
        public string Estado { get; set; } = string.Empty;
        public string Motivo { get; set; } = string.Empty;
        public bool PuedeEditar => Estado is "Programada" or "EnEspera" or "EnAtencion";
    }

    public class DocumentoEmergenciaFila
    {
        public int DocumentoId { get; set; }
        public string NombreArchivo { get; set; } = string.Empty;
        public string TipoContenido { get; set; } = string.Empty;
        public long TamanoBytes { get; set; }
        public DateTime FechaRegistro { get; set; }
        public bool Activo { get; set; }
        public string? MotivoDesactivacion { get; set; }
    }

    public class DocumentosEmergenciaPagina
    {
        public ValoracionEmergenciaDetalle Emergencia { get; set; } = new();
        public List<DocumentoEmergenciaFila> Documentos { get; set; } = new();
    }

    public class ArchivoEmergenciaDescarga
    {
        public string Nombre { get; set; } = string.Empty;
        public string Tipo { get; set; } = string.Empty;
        public byte[] Contenido { get; set; } = Array.Empty<byte>();
    }

    public class HojaEmergenciaViewModel
    {
        public ValoracionEmergenciaDetalle Emergencia { get; set; } = new();
        public string? Diagnostico { get; set; }
        public string? Observaciones { get; set; }
        public DateTime? HoraLlegada { get; set; }
        public DateTime? HoraInicio { get; set; }
        public DateTime? HoraFin { get; set; }
        public DateTime FechaEmision { get; set; }
    }
}
