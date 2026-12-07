using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;

namespace ProyectoHospital.Repositories;
public sealed class DashboardRepository
{
    private readonly string _cadena;

    public DashboardRepository(IConfiguration configuration)
    {
        _cadena = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException("No se configuró la conexión HospitalDB.");
    }
    private static int DiaSemanaIso(DateTime fecha) => ((int)fecha.DayOfWeek + 6) % 7 + 1;

    private async Task<SqlConnection> AbrirAsync()
    {
        var cn = new SqlConnection(_cadena);
        try { await cn.OpenAsync(); return cn; }
        catch { await cn.DisposeAsync(); throw; }
    }

    private static SqlCommand Comando(SqlConnection cn, string sql, DateTime? hoy = null)
    {
        var cmd = new SqlCommand(sql, cn);
        if (hoy.HasValue)
        {
            cmd.Parameters.Add("@Hoy", SqlDbType.DateTime2).Value = hoy.Value.Date;
            cmd.Parameters.Add("@Manana", SqlDbType.DateTime2).Value = hoy.Value.Date.AddDays(1);
        }
        return cmd;
    }

    private static string? Texto(SqlDataReader r, int i) => r.IsDBNull(i) ? null : r.GetString(i);

    private static CitaDashboardFila LeerCita(SqlDataReader r) => new()
    {
        CitaId = r.GetInt32(0),
        FechaHora = r.GetDateTime(1),
        TipoCita = r.GetString(2),
        Estado = r.GetString(3),
        Motivo = Texto(r, 4),
        Paciente = r.GetString(5),
        Medico = r.GetString(6),
        Especialidad = Texto(r, 7),
        HoraLlegada = r.IsDBNull(8) ? null : r.GetDateTime(8)
    };

    private const string ColumnasCita = @"
        c.CitaId, c.Fecha_Hora, c.TipoCita, c.Estado, c.Motivo,
        CONCAT(p.Nombre, N' ', p.Apellidos) AS Paciente,
        CONCAT(e.Nombre, N' ', e.Apellidos) AS Medico,
        e.Especialidad, c.HoraLlegada";

    private const string JoinsCita = @"
        FROM dbo.Citas c
        JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
        JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId";
    public async Task<DashboardAdminDatos> ObtenerAdminAsync()
    {
        var hoy = DateTime.Today;
        var d = new DashboardAdminDatos();
        await using var cn = await AbrirAsync();

        const string sqlKpi = @"
SELECT
 (SELECT COUNT(*) FROM dbo.Pacientes WHERE Activo = 1),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado <> N'Cancelada'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado = N'EnEspera'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado = N'Atendida'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado IN (N'Cancelada', N'NoAsistio')),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND TipoCita = N'Emergencia' AND Estado <> N'Cancelada'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND TipoCita = N'Emergencia' AND Estado IN (N'Programada', N'EnEspera', N'EnAtencion')),
 (SELECT COUNT(*) FROM dbo.RegistroVisitas WHERE FechaHoraSalida IS NULL),
 (SELECT COUNT(*) FROM dbo.Nacimientos WHERE Activo = 1 AND Fecha_Hora_Nacimiento >= DATEFROMPARTS(YEAR(@Hoy), MONTH(@Hoy), 1)),
 (SELECT COUNT(*) FROM dbo.Usuarios WHERE Activo = 1),
 (SELECT COUNT(*) FROM dbo.Inventario i
    JOIN dbo.vw_StockInventario s ON s.InventarioId = i.InventarioId
   WHERE i.Activo = 1 AND s.BajoMinimo = 1),
 (SELECT COUNT(*) FROM dbo.Inventario
   WHERE Activo = 1 AND FechaVencimiento IS NOT NULL
     AND FechaVencimiento >= CONVERT(DATE, @Hoy) AND FechaVencimiento <= DATEADD(DAY, 30, CONVERT(DATE, @Hoy))),
 (SELECT COUNT(*) FROM dbo.Inventario
   WHERE Activo = 1 AND FechaVencimiento IS NOT NULL AND FechaVencimiento < CONVERT(DATE, @Hoy)),
 (SELECT COUNT(*) FROM dbo.Citas
   WHERE Estado = N'EnEspera' AND HoraLlegada IS NOT NULL AND HoraLlegada < DATEADD(MINUTE, -60, SYSDATETIME()));";

        int pacientes, citasHoy, enEspera, atendidas, canceladas, emergHoy, emergActivas,
            visitantes, nacMes, usuarios, bajoMin, porVencer, vencidos, esperaLarga;

        await using (var cmd = Comando(cn, sqlKpi, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            await r.ReadAsync();
            pacientes = r.GetInt32(0); citasHoy = r.GetInt32(1); enEspera = r.GetInt32(2);
            atendidas = r.GetInt32(3); canceladas = r.GetInt32(4); emergHoy = r.GetInt32(5);
            emergActivas = r.GetInt32(6); visitantes = r.GetInt32(7); nacMes = r.GetInt32(8);
            usuarios = r.GetInt32(9); bajoMin = r.GetInt32(10); porVencer = r.GetInt32(11);
            vencidos = r.GetInt32(12); esperaLarga = r.GetInt32(13);
        }

        d.Kpis.Add(new KpiTarjeta { Titulo = "Pacientes activos", Valor = pacientes.ToString("N0"), Variante = "info", Controller = "Pacientes", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Citas de hoy", Valor = citasHoy.ToString(), Detalle = $"{atendidas} atendidas · {enEspera} en espera", Variante = "success", Controller = "Citas", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Emergencias de hoy", Valor = emergHoy.ToString(), Detalle = $"{emergActivas} activas", Variante = emergActivas > 0 ? "danger" : "secondary", Controller = "Emergencias", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Cancelaciones / inasistencias hoy", Valor = canceladas.ToString(), Variante = canceladas > 0 ? "warning" : "secondary" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Visitantes en el hospital", Valor = visitantes.ToString(), Variante = "info", Controller = "Visitantes", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Nacimientos del mes", Valor = nacMes.ToString(), Variante = "secondary", Controller = "RecienNacidos", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Usuarios activos", Valor = usuarios.ToString(), Variante = "secondary", Controller = "Usuarios", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Inventario bajo el mínimo", Valor = bajoMin.ToString(), Detalle = $"{porVencer} por vencer (30 días) · {vencidos} vencidos", Variante = (bajoMin > 0 || vencidos > 0) ? "warning" : "success", Controller = "Medicamentos", Action = "Index" });

        if (emergActivas > 0)
            d.Alertas.Add(new DashboardAlerta { Nivel = "danger", Texto = $"{emergActivas} emergencia(s) activa(s) hoy.", Controller = "Emergencias", Action = "Index" });
        if (esperaLarga > 0)
            d.Alertas.Add(new DashboardAlerta { Nivel = "danger", Texto = $"{esperaLarga} paciente(s) llevan más de 60 minutos esperando.", Controller = "AtencionMedica", Action = "Index" });
        if (bajoMin > 0)
            d.Alertas.Add(new DashboardAlerta { Nivel = "warning", Texto = $"{bajoMin} producto(s) con stock igual o inferior al mínimo.", Controller = "Medicamentos", Action = "Index" });
        if (vencidos > 0)
            d.Alertas.Add(new DashboardAlerta { Nivel = "danger", Texto = $"{vencidos} producto(s) activo(s) con fecha de vencimiento pasada.", Controller = "Medicamentos", Action = "Index" });
        if (porVencer > 0)
            d.Alertas.Add(new DashboardAlerta { Nivel = "warning", Texto = $"{porVencer} producto(s) vencen en los próximos 30 días.", Controller = "Medicamentos", Action = "Index" });

        const string sqlProd = @"
SELECT TOP 5 s.Codigo, s.Nombre_del_Producto, s.StockActual, s.StockMinimo
FROM dbo.vw_StockInventario s
JOIN dbo.Inventario i ON i.InventarioId = s.InventarioId
WHERE i.Activo = 1 AND s.BajoMinimo = 1
ORDER BY (s.StockActual - s.StockMinimo), s.Nombre_del_Producto;";
        await using (var cmd = Comando(cn, sqlProd))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            while (await r.ReadAsync())
                d.ProductosBajoMinimo.Add(new ProductoAlertaFila
                {
                    Codigo = r.GetString(0),
                    Nombre = r.GetString(1),
                    StockActual = r.GetInt32(2),
                    StockMinimo = r.GetInt32(3)
                });
        }

        const string sqlSerie = @"
SELECT CONVERT(DATE, Fecha_Hora) AS Dia, COUNT(*) AS Total,
       SUM(CASE WHEN Estado = N'Atendida' THEN 1 ELSE 0 END) AS Atendidas
FROM dbo.Citas
WHERE Fecha_Hora >= DATEADD(DAY, -6, @Hoy) AND Fecha_Hora < @Manana AND Estado <> N'Cancelada'
GROUP BY CONVERT(DATE, Fecha_Hora);";
        var porDia = new Dictionary<DateTime, (int Total, int Atendidas)>();
        await using (var cmd = Comando(cn, sqlSerie, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            while (await r.ReadAsync())
                porDia[r.GetDateTime(0).Date] = (r.GetInt32(1), r.GetInt32(2));
        }
        for (int i = 6; i >= 0; i--)
        {
            var dia = hoy.AddDays(-i);
            var valor = porDia.GetValueOrDefault(dia);
            d.CitasUltimos7Dias.Add(new CitasDiaFila { Fecha = dia, Total = valor.Total, Atendidas = valor.Atendidas });
        }

        const string sqlResumen = @"
SELECT Estado, COUNT(*) FROM dbo.Citas
WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana GROUP BY Estado;
SELECT COALESCE(NULLIF(e.Especialidad, N''), N'Sin especialidad'), COUNT(*)
FROM dbo.Citas c JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
WHERE c.Fecha_Hora >= DATEADD(DAY, -29, @Hoy) AND c.Fecha_Hora < @Manana
  AND c.Estado <> N'Cancelada'
GROUP BY COALESCE(NULLIF(e.Especialidad, N''), N'Sin especialidad');
SELECT COUNT(*), COUNT(DISTINCT PacienteId) FROM dbo.Citas
WHERE Estado = N'Atendida' AND Fecha_Hora >= DATEFROMPARTS(YEAR(@Hoy), MONTH(@Hoy), 1)
  AND Fecha_Hora < @Manana;";
        await using (var cmd = Comando(cn, sqlResumen, hoy))
        await using (var lector = await cmd.ExecuteReaderAsync())
        {
            while (await lector.ReadAsync())
                d.CitasHoyPorEstado.Add(new ConteoFila { Nombre = lector.GetString(0), Total = lector.GetInt32(1) });
            await lector.NextResultAsync();
            while (await lector.ReadAsync())
                d.PorEspecialidad.Add(new ConteoFila { Nombre = lector.GetString(0), Total = lector.GetInt32(1) });
            await lector.NextResultAsync();
            if (await lector.ReadAsync())
            {
                d.AtendidasMes = lector.GetInt32(0);
                d.PacientesMes = lector.GetInt32(1);
            }
        }

        return d;
    }
    public async Task<DashboardMedicoDatos> ObtenerMedicoAsync(int usuarioId)
    {
        var hoy = DateTime.Today;
        var d = new DashboardMedicoDatos();
        await using var cn = await AbrirAsync();

        int? medicoId;
        const string sqlMedico = @"
SELECT e.EmpleadoId
FROM dbo.Usuarios u
JOIN dbo.Empleados e ON e.EmpleadoId = u.EmpleadoId
WHERE u.UsuarioId = @U AND u.Activo = 1 AND e.EsMedico = 1 AND e.Activo = 1;";
        await using (var cmd = Comando(cn, sqlMedico))
        {
            cmd.Parameters.Add("@U", SqlDbType.Int).Value = usuarioId;
            var o = await cmd.ExecuteScalarAsync();
            medicoId = o is null or DBNull ? null : Convert.ToInt32(o);
        }

        if (medicoId is null)
            return d;

        d.MedicoVinculado = true;

        string sqlAgenda = $@"
SELECT {ColumnasCita} {JoinsCita}
WHERE c.EmpleadoId = @M AND c.Fecha_Hora >= @Hoy AND c.Fecha_Hora < @Manana AND c.Estado <> N'Cancelada'
ORDER BY c.Fecha_Hora;";
        await using (var cmd = Comando(cn, sqlAgenda, hoy))
        {
            cmd.Parameters.Add("@M", SqlDbType.Int).Value = medicoId.Value;
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync()) d.AgendaHoy.Add(LeerCita(r));
        }

        d.EnEspera.AddRange(d.AgendaHoy.Where(c => c.Estado == "EnEspera")
            .OrderBy(c => c.HoraLlegada ?? c.FechaHora));
        d.Emergencias.AddRange(d.AgendaHoy.Where(c =>
            c.TipoCita == "Emergencia" && c.Estado is "Programada" or "EnEspera" or "EnAtencion"));

        const string sqlSeg = @"
SELECT TOP 10 c.CitaId, CONCAT(p.Nombre, N' ', p.Apellidos), c.FechaControlSugerida, c.IndicacionesControl
FROM dbo.Citas c
JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
WHERE c.EmpleadoId = @M AND c.RequiereControl = 1 AND c.FechaControlSugerida IS NOT NULL
  AND c.Estado = N'Atendida'
  AND c.FechaControlSugerida <= DATEADD(DAY, 14, CONVERT(DATE, @Hoy))
  AND NOT EXISTS (SELECT 1 FROM dbo.SeguimientosCitas s JOIN dbo.Citas f ON f.CitaId = s.CitaSeguimientoId WHERE s.CitaOrigenId = c.CitaId AND f.Estado NOT IN (N'Cancelada', N'NoAsistio'))
ORDER BY c.FechaControlSugerida;";
        await using (var cmd = Comando(cn, sqlSeg, hoy))
        {
            cmd.Parameters.Add("@M", SqlDbType.Int).Value = medicoId.Value;
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync())
                d.Seguimientos.Add(new SeguimientoPendienteFila
                {
                    CitaId = r.GetInt32(0),
                    Paciente = r.GetString(1),
                    FechaControl = r.GetDateTime(2),
                    Indicaciones = Texto(r, 3)
                });
        }

        int total = d.AgendaHoy.Count;
        int atendidas = d.AgendaHoy.Count(c => c.Estado == "Atendida");
        int enAtencion = d.AgendaHoy.Count(c => c.Estado == "EnAtencion");
        int pendientes = d.AgendaHoy.Count(c => c.Estado == "Programada");

        d.Kpis.Add(new KpiTarjeta { Titulo = "Citas de hoy", Valor = total.ToString(), Detalle = $"{pendientes} programadas", Variante = "info", Controller = "AtencionMedica", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Pacientes en espera", Valor = d.EnEspera.Count.ToString(), Variante = d.EnEspera.Any(c => c.MinutosEspera > 60) ? "danger" : (d.EnEspera.Count > 0 ? "warning" : "secondary"), Controller = "AtencionMedica", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "En atención / atendidas", Valor = $"{enAtencion} / {atendidas}", Variante = "success" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Emergencias activas", Valor = d.Emergencias.Count.ToString(), Variante = d.Emergencias.Count > 0 ? "danger" : "secondary" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Seguimientos pendientes", Valor = d.Seguimientos.Count.ToString(), Detalle = "control sugerido ≤ 14 días", Variante = d.Seguimientos.Count > 0 ? "warning" : "secondary" });

        return d;
    }
    public async Task<DashboardSecretariaDatos> ObtenerSecretariaAsync()
    {
        var hoy = DateTime.Today;
        var d = new DashboardSecretariaDatos();
        await using var cn = await AbrirAsync();

        const string sqlKpi = @"
SELECT
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado <> N'Cancelada'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Manana AND Fecha_Hora < DATEADD(DAY, 1, @Manana) AND Estado <> N'Cancelada'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado = N'Programada'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= DATEADD(DAY, -6, @Hoy) AND Fecha_Hora < @Manana AND Estado = N'Cancelada'),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= DATEADD(DAY, -6, @Hoy) AND Fecha_Hora < @Manana AND Estado = N'NoAsistio');";
        int hoyN, mananaN, programadasHoy, canc7, noAsis7;
        await using (var cmd = Comando(cn, sqlKpi, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            await r.ReadAsync();
            hoyN = r.GetInt32(0); mananaN = r.GetInt32(1); programadasHoy = r.GetInt32(2);
            canc7 = r.GetInt32(3); noAsis7 = r.GetInt32(4);
        }

        string sqlCanc = $@"
SELECT TOP 8 {ColumnasCita} {JoinsCita}
WHERE c.Estado IN (N'Cancelada', N'NoAsistio')
  AND c.Fecha_Hora >= DATEADD(DAY, -6, @Hoy) AND c.Fecha_Hora < DATEADD(DAY, 7, @Hoy)
ORDER BY c.Fecha_Hora DESC;";
        await using (var cmd = Comando(cn, sqlCanc, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            while (await r.ReadAsync()) d.Cancelaciones.Add(LeerCita(r));
        }

        const string sqlDisp = @"
SELECT e.EmpleadoId,
       CONCAT(e.Nombre, N' ', e.Apellidos) AS Medico,
       e.Especialidad,
       CAST(ISNULL(SUM(DATEDIFF(MINUTE, b.HoraInicio, b.HoraFin)), 0) AS INT) AS MinutosDisponibles,
       CAST(ISNULL(e.DuracionCitaMin, 0) AS INT) AS Duracion,
       (SELECT COUNT(*) FROM dbo.Citas c
         WHERE c.EmpleadoId = e.EmpleadoId
           AND c.Fecha_Hora >= @Hoy AND c.Fecha_Hora < @Manana
           AND c.Estado <> N'Cancelada') AS CitasHoy
FROM dbo.Empleados e
LEFT JOIN dbo.DisponibilidadMedicaSemanal b
       ON b.EmpleadoId = e.EmpleadoId AND b.Activo = 1 AND b.DiaSemana = @Dia
WHERE e.EsMedico = 1 AND e.Activo = 1
GROUP BY e.EmpleadoId, e.Nombre, e.Apellidos, e.Especialidad, e.DuracionCitaMin
ORDER BY e.Nombre, e.Apellidos;";
        await using (var cmd = Comando(cn, sqlDisp, hoy))
        {
            cmd.Parameters.Add("@Dia", SqlDbType.Int).Value = DiaSemanaIso(hoy);
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync())
            {
                int minutos = r.GetInt32(3);
                int dur = r.GetInt32(4);
                d.Disponibilidad.Add(new DisponibilidadMedicoFila
                {
                    EmpleadoId = r.GetInt32(0),
                    Medico = r.GetString(1),
                    Especialidad = Texto(r, 2),
                    CapacidadHoy = dur > 0 ? minutos / dur : 0,
                    CitasHoy = r.GetInt32(5)
                });
            }
        }

        int medicosHoy = d.Disponibilidad.Count(x => x.CapacidadHoy > 0);
        d.Kpis.Add(new KpiTarjeta { Titulo = "Citas de hoy", Valor = hoyN.ToString(), Detalle = $"{programadasHoy} programadas", Variante = "info", Controller = "Citas", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Citas de mañana", Valor = mananaN.ToString(), Variante = "secondary", Controller = "Citas", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Cancelaciones (7 días)", Valor = canc7.ToString(), Variante = canc7 > 0 ? "warning" : "secondary" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "No asistió (7 días)", Valor = noAsis7.ToString(), Variante = noAsis7 > 0 ? "warning" : "secondary" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Médicos con horario hoy", Valor = medicosHoy.ToString(), Detalle = $"{d.Disponibilidad.Sum(x => x.Libres)} espacios libres", Variante = "success", Controller = "DisponibilidadMedica", Action = "Index" });

        return d;
    }
    public async Task<DashboardRecepcionDatos> ObtenerRecepcionAsync()
    {
        var hoy = DateTime.Today;
        var d = new DashboardRecepcionDatos();
        await using var cn = await AbrirAsync();

        string sqlPend = $@"
SELECT TOP 10 {ColumnasCita} {JoinsCita}
WHERE c.Fecha_Hora >= @Hoy AND c.Fecha_Hora < @Manana
  AND c.Estado = N'Programada' AND c.HoraLlegada IS NULL
ORDER BY c.Fecha_Hora;";
        await using (var cmd = Comando(cn, sqlPend, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            while (await r.ReadAsync()) d.PendientesDeLlegar.Add(LeerCita(r));
        }

        string sqlLleg = $@"
SELECT TOP 10 {ColumnasCita} {JoinsCita}
WHERE c.HoraLlegada >= @Hoy AND c.HoraLlegada < @Manana
ORDER BY c.HoraLlegada DESC;";
        await using (var cmd = Comando(cn, sqlLleg, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            while (await r.ReadAsync()) d.LlegadasHoy.Add(LeerCita(r));
        }

        const string sqlKpi = @"
SELECT
 (SELECT COUNT(*) FROM dbo.Citas WHERE HoraLlegada >= @Hoy AND HoraLlegada < @Manana),
 (SELECT COUNT(*) FROM dbo.Citas WHERE Fecha_Hora >= @Hoy AND Fecha_Hora < @Manana AND Estado = N'Programada' AND HoraLlegada IS NULL);";
        int llegadas, pendientes;
        await using (var cmd = Comando(cn, sqlKpi, hoy))
        await using (var r = await cmd.ExecuteReaderAsync())
        {
            await r.ReadAsync();
            llegadas = r.GetInt32(0); pendientes = r.GetInt32(1);
        }

        d.Kpis.Add(new KpiTarjeta { Titulo = "Pacientes llegados hoy", Valor = llegadas.ToString(), Variante = "success", Controller = "Citas", Action = "Index" });
        d.Kpis.Add(new KpiTarjeta { Titulo = "Pendientes de llegar", Valor = pendientes.ToString(), Variante = pendientes > 0 ? "info" : "secondary", Controller = "Citas", Action = "Index" });

        return d;
    }
    public async Task<DashboardClienteDatos> ObtenerClienteAsync(int usuarioId)
    {
        var d = new DashboardClienteDatos();
        await using var cn = await AbrirAsync();

        int? clienteId;
        await using (var cmd = Comando(cn, "SELECT uc.ClienteId FROM dbo.UsuarioCliente uc JOIN dbo.Clientes cl ON cl.ClienteId = uc.ClienteId AND cl.Activo = 1 JOIN dbo.Usuarios u ON u.UsuarioId = uc.UsuarioId AND u.Activo = 1 WHERE uc.UsuarioId = @U;"))
        {
            cmd.Parameters.Add("@U", SqlDbType.Int).Value = usuarioId;
            var o = await cmd.ExecuteScalarAsync();
            clienteId = o is null or DBNull ? null : Convert.ToInt32(o);
        }

        if (clienteId is null)
            return d;

        d.TieneCuentaCliente = true;

        string sql = $@"
SELECT TOP 5 {ColumnasCita}
FROM dbo.ClientePaciente cp
JOIN dbo.Citas c ON c.PacienteId = cp.PacienteId
JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
WHERE cp.ClienteId = @C AND p.Activo = 1 AND c.Fecha_Hora >= @Ahora
  AND c.Estado IN (N'Programada', N'EnEspera')
ORDER BY c.Fecha_Hora;";
        await using (var cmd = Comando(cn, sql))
        {
            cmd.Parameters.Add("@C", SqlDbType.Int).Value = clienteId.Value;
            cmd.Parameters.Add("@Ahora", SqlDbType.DateTime2).Value = DateTime.Now;
            await using var r = await cmd.ExecuteReaderAsync();
            while (await r.ReadAsync()) d.ProximasCitas.Add(LeerCita(r));
        }

        return d;
    }
}