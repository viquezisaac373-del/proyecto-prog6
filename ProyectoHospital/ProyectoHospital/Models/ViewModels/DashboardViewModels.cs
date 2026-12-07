namespace ProyectoHospital.Models.ViewModels;

public sealed class KpiTarjeta
{
    public string Titulo { get; init; } = string.Empty;
    public string Valor { get; init; } = "0";
    public string? Detalle { get; init; }
    public string Variante { get; init; } = "secondary";
    public string? Controller { get; init; }
    public string? Action { get; init; }
}

public sealed class DashboardAlerta
{
    public string Nivel { get; init; } = "info";
    public string Texto { get; init; } = string.Empty;
    public string? Controller { get; init; }
    public string? Action { get; init; }
}

public sealed class CitaDashboardFila
{
    public int CitaId { get; init; }
    public DateTime FechaHora { get; init; }
    public string TipoCita { get; init; } = string.Empty;
    public string Estado { get; init; } = string.Empty;
    public string? Motivo { get; init; }
    public string Paciente { get; init; } = string.Empty;
    public string Medico { get; init; } = string.Empty;
    public string? Especialidad { get; init; }
    public DateTime? HoraLlegada { get; init; }

    public int? MinutosEspera =>
        Estado == "EnEspera" && HoraLlegada.HasValue
            ? Math.Max(0, (int)(DateTime.Now - HoraLlegada.Value).TotalMinutes)
            : null;
}

public sealed class SeguimientoPendienteFila
{
    public int CitaId { get; init; }
    public string Paciente { get; init; } = string.Empty;
    public DateTime FechaControl { get; init; }
    public string? Indicaciones { get; init; }
}

public sealed class DisponibilidadMedicoFila
{
    public int EmpleadoId { get; init; }
    public string Medico { get; init; } = string.Empty;
    public string? Especialidad { get; init; }
    public int CapacidadHoy { get; init; }
    public int CitasHoy { get; init; }
    public int Libres => Math.Max(0, CapacidadHoy - CitasHoy);
}

public sealed class VisitaActivaFila
{
    public string Visitante { get; init; } = string.Empty;
    public string? Paciente { get; init; }
    public DateTime Entrada { get; init; }
    public int Minutos => Math.Max(0, (int)(DateTime.Now - Entrada).TotalMinutes);
}

public sealed class CitasDiaFila
{
    public DateTime Fecha { get; init; }
    public int Total { get; init; }
    public int Atendidas { get; init; }
}
public sealed class ConteoFila
{
    public string Nombre { get; init; } = string.Empty;
    public int Total { get; init; }
}

public sealed class ProductoAlertaFila
{
    public string Codigo { get; init; } = string.Empty;
    public string Nombre { get; init; } = string.Empty;
    public int StockActual { get; init; }
    public int StockMinimo { get; init; }
}

public sealed class DashboardAdminDatos
{
    public List<KpiTarjeta> Kpis { get; } = new();
    public List<DashboardAlerta> Alertas { get; } = new();
    public List<CitasDiaFila> CitasUltimos7Dias { get; } = new();
    public List<ProductoAlertaFila> ProductosBajoMinimo { get; } = new();
    public List<ConteoFila> CitasHoyPorEstado { get; } = new();
    public List<ConteoFila> PorEspecialidad { get; } = new();
    public List<DisponibilidadMedicoFila> MedicosHoy { get; } = new();
    public int AtendidasMes { get; set; }
    public int PacientesMes { get; set; }
}

public sealed class DashboardMedicoDatos
{
    public bool MedicoVinculado { get; set; }
    public List<KpiTarjeta> Kpis { get; } = new();
    public List<CitaDashboardFila> AgendaHoy { get; } = new();
    public List<CitaDashboardFila> EnEspera { get; } = new();
    public List<CitaDashboardFila> Emergencias { get; } = new();
    public List<SeguimientoPendienteFila> Seguimientos { get; } = new();
}

public sealed class DashboardSecretariaDatos
{
    public List<KpiTarjeta> Kpis { get; } = new();
    public List<CitaDashboardFila> Cancelaciones { get; } = new();
    public List<DisponibilidadMedicoFila> Disponibilidad { get; } = new();
}

public sealed class DashboardRecepcionDatos
{
    public List<KpiTarjeta> Kpis { get; } = new();
    public List<CitaDashboardFila> PendientesDeLlegar { get; } = new();
    public List<CitaDashboardFila> LlegadasHoy { get; } = new();
    public List<VisitaActivaFila> VisitantesDentro { get; } = new();
}

public sealed class DashboardClienteDatos
{
    public bool TieneCuentaCliente { get; set; }
    public int NotificacionesNuevas { get; set; }
    public List<CitaDashboardFila> ProximasCitas { get; } = new();
    public List<NotificacionUsuario> UltimasNotificaciones { get; } = new();
}

public sealed class ModulosDashboardViewModel
{
    public string Rol { get; init; } = string.Empty;
    public string? Error { get; set; }
    public DateTime GeneradoEn { get; } = DateTime.Now;

    public DashboardAdminDatos? Admin { get; set; }
    public DashboardMedicoDatos? Medico { get; set; }
    public DashboardSecretariaDatos? Secretaria { get; set; }
    public DashboardRecepcionDatos? Recepcion { get; set; }
    public DashboardClienteDatos? Cliente { get; set; }
}
