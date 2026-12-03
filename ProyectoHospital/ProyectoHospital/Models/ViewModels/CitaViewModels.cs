using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels
{
    public class OpcionCita
    {
        public int Id { get; set; }
        public string Texto { get; set; } = string.Empty;
    }

    public class CitaListado
    {
        public int CitaId { get; set; }
        public DateTime FechaHora { get; set; }
        public int DuracionMin { get; set; }
        public string TipoCita { get; set; } = string.Empty;
        public string Estado { get; set; } = string.Empty;
        public string Motivo { get; set; } = string.Empty;
        public int PacienteId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public string? Identificacion { get; set; }
        public int EmpleadoId { get; set; }
        public string Medico { get; set; } = string.Empty;
        public string? Especialidad { get; set; }
        public DateTime? HoraLlegada { get; set; }
        public DateTime? HoraInicioAtencion { get; set; }
        public DateTime? HoraFinAtencion { get; set; }

        public DateTime FechaHoraFin => FechaHora.AddMinutes(DuracionMin);

        public bool PuedeRegistrarLlegada => Estado == "Programada" && FechaHora.Date == DateTime.Today;

        public bool EsModificable => Estado == "Programada" && FechaHora > DateTime.Now;
    }

    public class FiltroCitas
    {
        public DateTime? Desde { get; set; }
        public DateTime? Hasta { get; set; }
        public string? Paciente { get; set; }
        public int? MedicoId { get; set; }
        public string? Estado { get; set; }
        public int Pagina { get; set; } = 1;
        public int TamanoPagina { get; set; } = 20;
        public string Orden { get; set; } = "fecha";
        public bool Descendente { get; set; }
    }

    public class ResultadoCitas
    {
        public List<CitaListado> Citas { get; set; } = new();
        public int Total { get; set; }
    }

    public class CitaRegistroViewModel
    {
        [Display(Name = "Paciente")]
        [Range(1, int.MaxValue, ErrorMessage = "Seleccione un paciente.")]
        public int PacienteId { get; set; }

        [Display(Name = "Médico")]
        [Range(1, int.MaxValue, ErrorMessage = "Seleccione un médico.")]
        public int EmpleadoId { get; set; }

        [Display(Name = "Fecha")]
        [Required(ErrorMessage = "Indique la fecha de la cita.")]
        [DataType(DataType.Date)]
        public DateTime? Fecha { get; set; }

        [Display(Name = "Hora")]
        [Required(ErrorMessage = "Seleccione una hora disponible.")]
        public string? Hora { get; set; }

        public DateTime? FechaHora { get; set; }

        [Display(Name = "Tipo de cita")]
        [Required(ErrorMessage = "Seleccione el tipo de cita.")]
        public string TipoCita { get; set; } = "Consulta";

        [Display(Name = "Motivo")]
        [Required(ErrorMessage = "Indique el motivo de la cita.")]
        [StringLength(300, MinimumLength = 5, ErrorMessage = "El motivo debe tener entre 5 y 300 caracteres.")]
        public string Motivo { get; set; } = string.Empty;
    }

    public class CitaResumen
    {
        public int CitaId { get; set; }
        public int PacienteId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public int EmpleadoId { get; set; }
        public string Medico { get; set; } = string.Empty;
        public DateTime FechaHora { get; set; }
        public string TipoCita { get; set; } = string.Empty;
        public string Motivo { get; set; } = string.Empty;
        public string Estado { get; set; } = string.Empty;
        public int? UsuarioRegistroId { get; set; }
        public DateTime? HoraLlegada { get; set; }
        public DateTime? HoraInicioAtencion { get; set; }
    }

    public class CitaEstadoViewModel
    {
        public int CitaId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public string Medico { get; set; } = string.Empty;
        public DateTime FechaHora { get; set; }
        public string TipoCita { get; set; } = string.Empty;
        public string Motivo { get; set; } = string.Empty;
        public DateTime? HoraLlegada { get; set; }
        public DateTime? HoraInicioAtencion { get; set; }

        [Display(Name = "Diagnóstico")]
        [StringLength(500, ErrorMessage = "El diagnóstico no puede superar los 500 caracteres.")]
        public string? Diagnostico { get; set; }

        [Display(Name = "Observaciones")]
        [StringLength(1000, ErrorMessage = "Las observaciones no pueden superar los 1000 caracteres.")]
        public string? Observaciones { get; set; }

        public static CitaEstadoViewModel Desde(CitaResumen cita) => new()
        {
            CitaId = cita.CitaId,
            Paciente = cita.Paciente,
            Medico = cita.Medico,
            FechaHora = cita.FechaHora,
            TipoCita = cita.TipoCita,
            Motivo = cita.Motivo,
            HoraLlegada = cita.HoraLlegada,
            HoraInicioAtencion = cita.HoraInicioAtencion
        };
    }

    public class PacienteEnEspera
    {
        public int CitaId { get; set; }
        public DateTime FechaHora { get; set; }
        public string TipoCita { get; set; } = string.Empty;
        public string Estado { get; set; } = string.Empty;
        public string Motivo { get; set; } = string.Empty;
        public DateTime HoraLlegada { get; set; }
        public DateTime? HoraInicioAtencion { get; set; }
        public int MinutosEspera { get; set; }
        public bool Advertencia { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public string? Identificacion { get; set; }
        public int EmpleadoId { get; set; }
        public string Medico { get; set; } = string.Empty;

        public string TextoEspera => MinutosEspera < 60
            ? $"{MinutosEspera} min"
            : $"{MinutosEspera / 60} h {MinutosEspera % 60:00} min";
    }

    public class SalaEsperaViewModel
    {
        public List<PacienteEnEspera> Pacientes { get; set; } = new();
        public bool PuedeAtender { get; set; }
        public bool SoloPropias { get; set; }
        public string? Error { get; set; }
        public DateTime Actualizado { get; set; } = DateTime.Now;

        public int EnEspera => Pacientes.Count(p => p.Estado == "EnEspera");
        public int EnAtencion => Pacientes.Count(p => p.Estado == "EnAtencion");
        public int Advertencias => Pacientes.Count(p => p.Advertencia);
    }

    public class CitaEdicionViewModel
    {
        public int CitaId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public int PacienteId { get; set; }
        public DateTime FechaHoraActual { get; set; }
        public int EmpleadoIdActual { get; set; }
        public string MedicoActual { get; set; } = string.Empty;

        [Display(Name = "Médico")]
        [Range(1, int.MaxValue, ErrorMessage = "Seleccione un médico.")]
        public int EmpleadoId { get; set; }

        [Display(Name = "Fecha")]
        [Required(ErrorMessage = "Indique la fecha de la cita.")]
        [DataType(DataType.Date)]
        public DateTime? Fecha { get; set; }

        [Display(Name = "Hora")]
        [Required(ErrorMessage = "Seleccione una hora disponible.")]
        public string? Hora { get; set; }

        [Display(Name = "Tipo de cita")]
        [Required(ErrorMessage = "Seleccione el tipo de cita.")]
        public string TipoCita { get; set; } = "Consulta";

        [Display(Name = "Motivo de la cita")]
        [Required(ErrorMessage = "Indique el motivo de la cita.")]
        [StringLength(300, MinimumLength = 5, ErrorMessage = "El motivo debe tener entre 5 y 300 caracteres.")]
        public string Motivo { get; set; } = string.Empty;

        [Display(Name = "Motivo del cambio")]
        [StringLength(250, ErrorMessage = "El motivo del cambio no puede superar los 250 caracteres.")]
        public string? MotivoCambio { get; set; }

        public DateTime? FechaHora { get; set; }
    }

    public class CitaEdicionPaginaViewModel
    {
        public CitaEdicionViewModel Cita { get; set; } = new();
        public List<OpcionCita> Medicos { get; set; } = new();
    }

    public class CitaCancelacionViewModel
    {
        public int CitaId { get; set; }
        public string Paciente { get; set; } = string.Empty;
        public string Medico { get; set; } = string.Empty;
        public DateTime FechaHora { get; set; }

        [Display(Name = "Motivo de la cancelación")]
        [Required(ErrorMessage = "Indique el motivo de la cancelación.")]
        [StringLength(250, MinimumLength = 5, ErrorMessage = "El motivo debe tener entre 5 y 250 caracteres.")]
        public string MotivoCancelacion { get; set; } = string.Empty;
    }

    public class HorasDisponiblesResultado
    {
        public List<string> Horas { get; set; } = new();
        public string? Mensaje { get; set; }
    }

    public class CitaRegistroPaginaViewModel
    {
        public CitaRegistroViewModel Cita { get; set; } = new();
        public List<OpcionCita> Pacientes { get; set; } = new();
        public List<OpcionCita> Medicos { get; set; } = new();
    }

    public class CitasIndexViewModel
    {
        public FiltroCitas Filtro { get; set; } = new();
        public List<CitaListado> Citas { get; set; } = new();
        public List<OpcionCita> Medicos { get; set; } = new();
        public int Total { get; set; }
        public bool PuedeRegistrar { get; set; }
        public bool PuedeAtender { get; set; }
        public bool SoloPropias { get; set; }
        public string? Error { get; set; }
        public string? AvisoFiltro { get; set; }

        public static readonly string[] Estados =
            { "Programada", "EnEspera", "EnAtencion", "Atendida", "Cancelada", "NoAsistio" };

        public static readonly string[] TiposRegistro = { "Consulta", "Revision" };

        public bool HayFiltros =>
            Filtro.Desde.HasValue || Filtro.Hasta.HasValue
            || !string.IsNullOrWhiteSpace(Filtro.Paciente)
            || (!SoloPropias && Filtro.MedicoId.HasValue)
            || !string.IsNullOrWhiteSpace(Filtro.Estado);

        public int TotalPaginas =>
            Total == 0 ? 1 : (int)Math.Ceiling(Total / (double)Filtro.TamanoPagina);

        public int PrimerRegistro =>
            Total == 0 ? 0 : (Filtro.Pagina - 1) * Filtro.TamanoPagina + 1;

        public int UltimoRegistro =>
            Math.Min(Filtro.Pagina * Filtro.TamanoPagina, Total);

        public IEnumerable<int?> PaginasVisibles()
        {
            int actual = Filtro.Pagina;
            int ultima = TotalPaginas;
            var paginas = new SortedSet<int> { 1, ultima };

            for (int i = actual - 2; i <= actual + 2; i++)
            {
                if (i >= 1 && i <= ultima)
                    paginas.Add(i);
            }

            int? anterior = null;
            foreach (int p in paginas)
            {
                if (anterior.HasValue && p - anterior.Value > 1)
                    yield return null;

                yield return p;
                anterior = p;
            }
        }

        public Dictionary<string, string> RutaFiltros()
        {
            var ruta = new Dictionary<string, string>();

            if (Filtro.Desde.HasValue)
                ruta["desde"] = Filtro.Desde.Value.ToString("yyyy-MM-dd");
            if (Filtro.Hasta.HasValue)
                ruta["hasta"] = Filtro.Hasta.Value.ToString("yyyy-MM-dd");
            if (!string.IsNullOrWhiteSpace(Filtro.Paciente))
                ruta["paciente"] = Filtro.Paciente;
            if (!SoloPropias && Filtro.MedicoId.HasValue)
                ruta["medicoId"] = Filtro.MedicoId.Value.ToString();
            if (!string.IsNullOrWhiteSpace(Filtro.Estado))
                ruta["estado"] = Filtro.Estado;

            return ruta;
        }

        public Dictionary<string, string> RutaPagina(int pagina)
        {
            var ruta = RutaFiltros();
            ruta["orden"] = Filtro.Orden;
            ruta["dir"] = Filtro.Descendente ? "desc" : "asc";
            ruta["pagina"] = pagina.ToString();
            return ruta;
        }

        public Dictionary<string, string> RutaOrden(string columna)
        {
            bool mismaColumna = EsColumnaOrdenada(columna);
            bool descendente = mismaColumna && !Filtro.Descendente;

            var ruta = RutaFiltros();
            ruta["orden"] = columna;
            ruta["dir"] = descendente ? "desc" : "asc";
            return ruta;
        }

        public bool EsColumnaOrdenada(string columna) =>
            string.Equals(Filtro.Orden, columna, StringComparison.OrdinalIgnoreCase);

        public string Flecha(string columna)
        {
            if (!EsColumnaOrdenada(columna))
                return "↕";

            return Filtro.Descendente ? "▼" : "▲";
        }

        public static string TextoEstado(string estado) => estado switch
        {
            "EnEspera" => "En espera",
            "EnAtencion" => "En atención",
            "NoAsistio" => "No asistió",
            _ => estado
        };

        public static string TextoTipo(string tipo) => tipo switch
        {
            "Revision" => "Revisión",
            _ => tipo
        };

        public static string ClaseEstado(string estado) => estado switch
        {
            "Programada" => "bg-primary",
            "EnEspera" => "bg-warning text-dark",
            "EnAtencion" => "bg-info text-dark",
            "Atendida" => "bg-success",
            "Cancelada" => "bg-secondary",
            "NoAsistio" => "bg-danger",
            _ => "bg-light text-dark border"
        };
    }
}
