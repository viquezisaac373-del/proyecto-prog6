using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels
{
    // FORMULARIO DE INFORMACION CLINICA.

    public class AtencionMedicaFormViewModel : IValidatableObject
    {
        [Range(1, int.MaxValue)]
        public int CitaId { get; set; }

        [Required(ErrorMessage = "El diagnóstico es obligatorio.")]
        [StringLength(500)]
        [Display(Name = "Diagnóstico")]
        public string Diagnostico { get; set; } = string.Empty;

        [StringLength(1000)]
        public string? Observaciones { get; set; }

        [StringLength(1000)]
        [Display(Name = "Resultados de la consulta")]
        public string? ResultadosConsulta { get; set; }

        [Range(1, int.MaxValue)]
        [Display(Name = "Enfermedad diagnosticada")]
        public int? EnfermedadId { get; set; }

        [Display(Name = "¿Requiere control médico?")]
        public bool RequiereControl { get; set; }

        [DataType(DataType.Date)]
        [Display(Name = "Fecha de control sugerida")]
        public DateTime? FechaControlSugerida { get; set; }

        [StringLength(500)]
        [Display(Name = "Indicaciones de control")]
        public string? IndicacionesControl { get; set; }

        public IEnumerable<ValidationResult> Validate(
            ValidationContext validationContext)
        {
            if (RequiereControl && !FechaControlSugerida.HasValue)
            {
                yield return new ValidationResult(
                    "Debe indicar la fecha del control médico.",
                    new[] { nameof(FechaControlSugerida) });
            }

            if (!RequiereControl &&
                (FechaControlSugerida.HasValue ||
                 !string.IsNullOrWhiteSpace(IndicacionesControl)))
            {
                yield return new ValidationResult(
                    "No debe indicar datos de control si no requiere seguimiento.",
                    new[]
                    {
                        nameof(FechaControlSugerida),
                        nameof(IndicacionesControl)
                    });
            }
        }
    }

    // RESUMEN DE CITA MEDICA.

    public record CitaAtencionResumen(
        int CitaId,
        int PacienteId,
        int EmpleadoId,
        string Paciente,
        DateTime FechaHora,
        string TipoCita,
        string Estado,
        string Motivo,
        DateTime? HoraLlegada,
        DateTime? HoraInicioAtencion,
        DateTime? HoraFinAtencion,
        bool RequiereControl,
        DateTime? FechaControlSugerida,
        bool TieneSeguimientoActivo
    );

    // DETALLE DE LA ATENCION ACTUAL.

    public record AtencionMedicaDetalle(
        CitaAtencionResumen Cita,
        AtencionMedicaFormViewModel Formulario
    )
    {
        public string? NombreEnfermedad { get; init; }
    }

    // CATALOGO DE ENFERMEDADES.

    public record EnfermedadAtencionOpcion(
        int EnfermedadId,
        string Nombre,
        string? CodigoCIE10
    );

    // DATOS DEL PACIENTE.

    public record ExpedientePaciente(
        int PacienteId,
        string Nombre,
        string Apellidos,
        string TipoSangre,
        bool Activo
    );

    // HISTORIAL MEDICO.

    public record ExpedienteHistorial(
        int HistorialId,
        int PacienteId,
        int? CitaId,
        int? NacimientoId,
        string TipoRegistro,
        string Descripcion,
        DateTime FechaRegistro
    );

    // CONSULTAS MEDICAS ANTERIORES.

    public record ExpedienteConsulta(
        int CitaId,
        int PacienteId,
        int EmpleadoId,
        string Medico,
        DateTime FechaHora,
        string TipoCita,
        string Motivo,
        string Estado,
        DateTime? HoraLlegada,
        DateTime? HoraInicioAtencion,
        DateTime? HoraFinAtencion,
        string? Diagnostico,
        string? Observaciones,
        string? ResultadosConsulta,
        int? EnfermedadId,
        string? Enfermedad,
        bool RequiereControl,
        DateTime? FechaControlSugerida,
        string? IndicacionesControl
    );

    // EPISODIOS DE ENFERMEDADES.

    public record ExpedienteEnfermedad(
        int EpisodioId,
        int PacienteId,
        int EnfermedadId,
        string Enfermedad,
        string? CodigoCIE10,
        DateTime FechaIdentificacion,
        bool Activa,
        string Estado
    );

    // EXPEDIENTE CLINICO COMPLETO.

    public class ExpedienteClinicoViewModel
    {
        public int? CitaId { get; set; }

        public ExpedientePaciente? Paciente { get; set; }

        public List<ExpedienteHistorial> Historial { get; set; }
            = new();

        public List<ExpedienteConsulta> Consultas { get; set; }
            = new();

        public List<ExpedienteEnfermedad> Enfermedades { get; set; }
            = new();
    }

    // FORMULARIO DE PROGRAMACION DE SEGUIMIENTO.

    public class SeguimientoMedicoViewModel
    {
        [Range(1, int.MaxValue)]
        public int CitaOrigenId { get; set; }

        [Required(ErrorMessage = "Debe seleccionar una fecha y hora.")]
        [Display(Name = "Fecha y hora del seguimiento")]
        public DateTime? FechaHora { get; set; }
    }
}