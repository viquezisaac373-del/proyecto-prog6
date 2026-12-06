using System;
using System.Collections.Generic;
using System.Linq;

namespace ProyectoHospital.Models.ViewModels;

public sealed class RecepcionCitaViewModel
{
    public int CitaId { get; set; }
    public DateTime FechaHora { get; set; }
    public string TipoCita { get; set; } = "";
    public string Estado { get; set; } = "";
    public string Paciente { get; set; } = "";
    public string Medico { get; set; } = "";
    public DateTime? HoraLlegada { get; set; }
    public DateTime? HoraInicioAtencion { get; set; }
    public int MinutosEspera { get; set; }
    public bool ExcedeUnaHora { get; set; }
    public bool AdvertenciaRevision { get; set; }
    public bool PuedeRegistrarLlegada => Estado == "Programada" && FechaHora.Date == DateTime.Today;
}
public sealed class RecepcionIndexViewModel
{
    public List<RecepcionCitaViewModel> Citas { get; set; } = new();
    public string? Error { get; set; }
    public int Programadas => Citas.Count(x => x.Estado == "Programada");
    public int EnEspera => Citas.Count(x => x.Estado == "EnEspera");
    public int EnAtencion => Citas.Count(x => x.Estado == "EnAtencion");
    public int AlertasRevision => Citas.Count(x => x.Estado == "EnEspera" && x.AdvertenciaRevision);
}
