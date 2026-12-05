using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;

namespace ProyectoHospital.Repositories;

// Solo lectura. El registro de llegadas reutiliza el repositorio clínico HU37.
public sealed class RecepcionRepository
{
    private readonly string _conexion;
    public RecepcionRepository(IConfiguration configuration)
    {
        _conexion = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException("Falta la conexión HospitalDB.");
    }
    public async Task<List<RecepcionCitaViewModel>> ListarCitasHoyAsync()
    {
        const string sql = @"
SELECT TOP (250) c.CitaId, c.Fecha_Hora, c.TipoCita, c.Estado,
       CONCAT(p.Nombre, N' ', p.Apellidos) AS Paciente,
       CONCAT(e.Nombre, N' ', e.Apellidos) AS Medico,
       v.HoraLlegada, v.HoraInicioAtencion,
       ISNULL(v.MinutosEspera, 0) AS MinutosEspera,
       ISNULL(v.ExcedeUnaHora, 0) AS ExcedeUnaHora,
       ISNULL(v.AdvertenciaRevision, 0) AS AdvertenciaRevision
FROM dbo.Citas c
JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
LEFT JOIN dbo.vw_EsperaCitas v ON v.CitaId = c.CitaId
WHERE (c.Estado = N'Programada'
       AND c.Fecha_Hora >= CONVERT(date, SYSDATETIME())
       AND c.Fecha_Hora < DATEADD(day, 1, CONVERT(date, SYSDATETIME())))
   OR c.Estado IN (N'EnEspera', N'EnAtencion')
ORDER BY CASE c.Estado WHEN N'EnEspera' THEN 0 WHEN N'EnAtencion' THEN 1 ELSE 2 END,
         c.Fecha_Hora, c.CitaId;";
        var citas = new List<RecepcionCitaViewModel>();
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        await using var r = await cmd.ExecuteReaderAsync();
        while (await r.ReadAsync())
            citas.Add(new RecepcionCitaViewModel
            {
                CitaId = r.GetInt32(0), FechaHora = r.GetDateTime(1),
                TipoCita = r.GetString(2), Estado = r.GetString(3),
                Paciente = r.GetString(4), Medico = r.GetString(5),
                HoraLlegada = r.IsDBNull(6) ? null : r.GetDateTime(6),
                HoraInicioAtencion = r.IsDBNull(7) ? null : r.GetDateTime(7),
                MinutosEspera = Math.Max(0, r.GetInt32(8)),
                ExcedeUnaHora = r.GetInt32(9) == 1,
                AdvertenciaRevision = r.GetInt32(10) == 1
            });
        return citas;
    }
}
