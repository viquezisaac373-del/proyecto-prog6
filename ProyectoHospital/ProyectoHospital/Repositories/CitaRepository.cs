using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;
using System.Text.Encodings.Web;
using System.Text.Json;

namespace ProyectoHospital.Repositories
{
    public class CitaRepository
    {
        private const string SqlConsulta = @"
            SELECT c.CitaId,
                   c.Fecha_Hora,
                   ISNULL(e.DuracionCitaMin, 0) AS DuracionMin,
                   c.TipoCita,
                   c.Estado,
                   c.Motivo,
                   c.PacienteId,
                   CONCAT(p.Nombre, N' ', p.Apellidos) AS Paciente,
                   p.Numero_Identificacion,
                   c.EmpleadoId,
                   CONCAT(e.Nombre, N' ', e.Apellidos) AS Medico,
                   e.Especialidad,
                   c.HoraLlegada,
                   c.HoraInicioAtencion,
                   c.HoraFinAtencion,
                   COUNT(*) OVER () AS TotalRegistros
            FROM dbo.Citas c
            JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
            JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
            WHERE (@Desde IS NULL OR c.Fecha_Hora >= @Desde)
              AND (@Hasta IS NULL OR c.Fecha_Hora < DATEADD(DAY, 1, @Hasta))
              AND (@Paciente IS NULL
                   OR CONCAT(p.Nombre, N' ', p.Apellidos) LIKE @Paciente ESCAPE N'\'
                   OR p.Numero_Identificacion LIKE @Paciente ESCAPE N'\')
              AND (@MedicoId IS NULL OR c.EmpleadoId = @MedicoId)
              AND (@Estado IS NULL OR c.Estado = @Estado)
            ORDER BY {0}
            OFFSET @Saltar ROWS FETCH NEXT @Tamano ROWS ONLY;";

        private static readonly Dictionary<string, string> ColumnasOrden =
            new(StringComparer.OrdinalIgnoreCase)
            {
                ["fecha"] = "c.Fecha_Hora",
                ["paciente"] = "p.Nombre {0}, p.Apellidos",
                ["medico"] = "e.Nombre {0}, e.Apellidos",
                ["tipo"] = "c.TipoCita",
                ["estado"] = "c.Estado"
            };

        private static readonly JsonSerializerOptions OpcionesJson = new()
        {
            Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping
        };

        private readonly string _connectionString;

        public CitaRepository(IConfiguration configuration)
        {
            _connectionString =
                configuration.GetConnectionString("HospitalDB")
                ?? throw new InvalidOperationException(
                    "No se configuró la conexión HospitalDB.");
        }

        public static bool EsOrdenValido(string? orden) =>
            orden is not null && ColumnasOrden.ContainsKey(orden);

        public async Task<ResultadoCitas> ConsultarAsync(FiltroCitas filtro)
        {
            string direccion = filtro.Descendente ? "DESC" : "ASC";
            string columna = ColumnasOrden[EsOrdenValido(filtro.Orden) ? filtro.Orden : "fecha"];
            string orden = $"{string.Format(columna, direccion)} {direccion}, c.CitaId {direccion}";
            string sql = string.Format(SqlConsulta, orden);

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@Desde", SqlDbType.Date).Value =
                (object?)filtro.Desde?.Date ?? DBNull.Value;
            comando.Parameters.Add("@Hasta", SqlDbType.Date).Value =
                (object?)filtro.Hasta?.Date ?? DBNull.Value;
            comando.Parameters.Add("@Paciente", SqlDbType.NVarChar, 260).Value =
                string.IsNullOrWhiteSpace(filtro.Paciente)
                    ? DBNull.Value
                    : $"%{EscaparLike(filtro.Paciente.Trim())}%";
            comando.Parameters.Add("@MedicoId", SqlDbType.Int).Value =
                (object?)filtro.MedicoId ?? DBNull.Value;
            comando.Parameters.Add("@Estado", SqlDbType.NVarChar, 30).Value =
                string.IsNullOrWhiteSpace(filtro.Estado) ? DBNull.Value : filtro.Estado;
            comando.Parameters.Add("@Saltar", SqlDbType.Int).Value =
                (filtro.Pagina - 1) * filtro.TamanoPagina;
            comando.Parameters.Add("@Tamano", SqlDbType.Int).Value = filtro.TamanoPagina;

            var resultado = new ResultadoCitas();
            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
            {
                resultado.Total = lector.GetInt32(15);
                resultado.Citas.Add(new CitaListado
                {
                    CitaId = lector.GetInt32(0),
                    FechaHora = lector.GetDateTime(1),
                    DuracionMin = Convert.ToInt32(lector.GetValue(2)),
                    TipoCita = lector.GetString(3),
                    Estado = lector.GetString(4),
                    Motivo = lector.GetString(5),
                    PacienteId = lector.GetInt32(6),
                    Paciente = lector.GetString(7),
                    Identificacion = lector.IsDBNull(8) ? null : lector.GetString(8),
                    EmpleadoId = lector.GetInt32(9),
                    Medico = lector.GetString(10),
                    Especialidad = lector.IsDBNull(11) ? null : lector.GetString(11),
                    HoraLlegada = lector.IsDBNull(12) ? null : lector.GetDateTime(12),
                    HoraInicioAtencion = lector.IsDBNull(13) ? null : lector.GetDateTime(13),
                    HoraFinAtencion = lector.IsDBNull(14) ? null : lector.GetDateTime(14)
                });
            }

            return resultado;
        }

        public async Task<List<OpcionCita>> ListarPacientesActivosAsync()
        {
            const string sql = @"
                SELECT PacienteId,
                       CONCAT(Nombre, N' ', Apellidos,
                              CASE WHEN Numero_Identificacion IS NULL THEN N''
                                   ELSE CONCAT(N' - ', Numero_Identificacion) END)
                FROM dbo.Pacientes
                WHERE Activo = 1
                ORDER BY Nombre, Apellidos, PacienteId;";

            return await ListarOpcionesAsync(sql);
        }

        public async Task<List<OpcionCita>> ListarMedicosAsync(bool soloDisponibles)
        {
            const string sql = @"
                SELECT EmpleadoId,
                       CONCAT(Nombre, N' ', Apellidos,
                              CASE WHEN Especialidad IS NULL THEN N''
                                   ELSE CONCAT(N' - ', Especialidad) END,
                              CASE WHEN @SoloDisponibles = 1
                                   THEN CONCAT(N' (', DuracionCitaMin, N' min)')
                                   WHEN Activo = 0 THEN N' (inactivo)'
                                   ELSE N'' END)
                FROM dbo.Empleados
                WHERE EsMedico = 1
                  AND (@SoloDisponibles = 0 OR (Activo = 1 AND DuracionCitaMin > 0))
                ORDER BY Nombre, Apellidos, EmpleadoId;";

            return await ListarOpcionesAsync(sql, comando =>
                comando.Parameters.Add("@SoloDisponibles", SqlDbType.Bit).Value = soloDisponibles);
        }

        public async Task<int?> ObtenerMedicoPorUsuarioAsync(int usuarioId)
        {
            const string sql = @"
                SELECT e.EmpleadoId
                FROM dbo.Usuarios u
                JOIN dbo.Empleados e ON e.EmpleadoId = u.EmpleadoId
                WHERE u.UsuarioId = @UsuarioId
                  AND u.Activo = 1
                  AND e.EsMedico = 1;";

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;

            var valor = await comando.ExecuteScalarAsync();
            return valor is null or DBNull ? null : Convert.ToInt32(valor);
        }

        public async Task<int> RegistrarAsync(CitaRegistroViewModel cita, int usuarioId)
        {
            DateTime inicio = cita.FechaHora!.Value;

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Paciente.{cita.PacienteId}", "Exclusive");
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Medico.{cita.EmpleadoId}", "Exclusive");
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Disponibilidad.{cita.EmpleadoId}.{DiaSemana(inicio)}", "Shared");

                const string sqlPaciente = @"
                    SELECT CONCAT(Nombre, N' ', Apellidos) FROM dbo.Pacientes
                    WHERE PacienteId = @PacienteId AND Activo = 1;";

                string paciente;
                await using (var comando = new SqlCommand(sqlPaciente, conexion, transaccion))
                {
                    comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = cita.PacienteId;
                    paciente = await comando.ExecuteScalarAsync() as string
                        ?? throw new InvalidOperationException("El paciente no existe o está inactivo.");
                }

                var medico = await ObtenerMedicoAsync(conexion, transaccion, cita.EmpleadoId);
                await ValidarEspacioAsync(conexion, transaccion, cita.PacienteId, cita.EmpleadoId, medico.Duracion, inicio, null);

                const string sqlInsertar = @"
                    DECLARE @Ids TABLE (CitaId INT NOT NULL);

                    INSERT INTO dbo.Citas
                        (PacienteId, EmpleadoId, UsuarioRegistroId, Fecha_Hora, TipoCita, Motivo)
                    OUTPUT INSERTED.CitaId INTO @Ids (CitaId)
                    VALUES
                        (@PacienteId, @EmpleadoId, @UsuarioId, @FechaHora, @TipoCita, @Motivo);

                    SELECT CitaId FROM @Ids;";

                int citaId;
                await using (var comando = new SqlCommand(sqlInsertar, conexion, transaccion))
                {
                    comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = cita.PacienteId;
                    comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = cita.EmpleadoId;
                    comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
                    comando.Parameters.Add("@FechaHora", SqlDbType.DateTime2).Value = inicio;
                    comando.Parameters.Add("@TipoCita", SqlDbType.NVarChar, 20).Value = cita.TipoCita;
                    comando.Parameters.Add("@Motivo", SqlDbType.NVarChar, 300).Value = cita.Motivo.Trim();
                    citaId = Convert.ToInt32(await comando.ExecuteScalarAsync());
                }

                await AuditarAsync(conexion, transaccion, usuarioId, "INSERT", citaId, null, new
                {
                    PacienteId = cita.PacienteId,
                    EmpleadoId = cita.EmpleadoId,
                    Fecha_Hora = inicio.ToString("yyyy-MM-dd HH:mm"),
                    TipoCita = cita.TipoCita,
                    Motivo = cita.Motivo.Trim()
                });

                var aviso = new DatosAviso(citaId, cita.PacienteId, paciente,
                    cita.EmpleadoId, medico.Nombre, inicio, cita.EmpleadoId, medico.Nombre, inicio, null);
                await RegistrarHistorialAsync(conexion, transaccion, citaId, null, "Programada", usuarioId);
                await NotificarAsync(conexion, transaccion, TipoAviso.Registro, aviso, usuarioId, usuarioId);

                transaccion.Commit();
                return citaId;
            }
            catch (Exception ex)
            {
                transaccion.Rollback();
                throw TraducirError(ex);
            }
        }

        public async Task<List<PacienteEnEspera>> ObtenerSalaEsperaAsync(int? medicoId)
        {
            const string sql = @"
                SELECT v.CitaId,
                       c.Fecha_Hora,
                       v.TipoCita,
                       v.Estado,
                       c.Motivo,
                       v.HoraLlegada,
                       v.HoraInicioAtencion,
                       v.MinutosEspera,
                       v.AdvertenciaRevision,
                       CONCAT(p.Nombre, N' ', p.Apellidos) AS Paciente,
                       p.Numero_Identificacion,
                       c.EmpleadoId,
                       CONCAT(e.Nombre, N' ', e.Apellidos) AS Medico
                FROM dbo.vw_EsperaCitas v
                JOIN dbo.Citas c ON c.CitaId = v.CitaId
                JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE v.Estado IN (N'EnEspera', N'EnAtencion')
                  AND CAST(v.HoraLlegada AS DATE) = CAST(SYSDATETIME() AS DATE)
                  AND (@MedicoId IS NULL OR c.EmpleadoId = @MedicoId)
                ORDER BY CASE v.Estado WHEN N'EnEspera' THEN 0 ELSE 1 END,
                         v.HoraLlegada,
                         v.CitaId;";

            var pacientes = new List<PacienteEnEspera>();

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@MedicoId", SqlDbType.Int).Value = (object?)medicoId ?? DBNull.Value;

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
            {
                pacientes.Add(new PacienteEnEspera
                {
                    CitaId = lector.GetInt32(0),
                    FechaHora = lector.GetDateTime(1),
                    TipoCita = lector.GetString(2),
                    Estado = lector.GetString(3),
                    Motivo = lector.GetString(4),
                    HoraLlegada = lector.GetDateTime(5),
                    HoraInicioAtencion = lector.IsDBNull(6) ? null : lector.GetDateTime(6),
                    MinutosEspera = Math.Max(0, lector.GetInt32(7)),
                    Advertencia = lector.GetInt32(8) == 1,
                    Paciente = lector.GetString(9),
                    Identificacion = lector.IsDBNull(10) ? null : lector.GetString(10),
                    EmpleadoId = lector.GetInt32(11),
                    Medico = lector.GetString(12)
                });
            }

            return pacientes;
        }

        public async Task<CitaResumen?> ObtenerResumenAsync(int citaId)
        {
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            return await ObtenerResumenAsync(conexion, null, citaId);
        }

        public async Task<string> ModificarAsync(CitaEdicionViewModel edicion, int usuarioId)
        {
            DateTime nueva = edicion.FechaHora!.Value;
            var original = await ObtenerResumenAsync(edicion.CitaId)
                ?? throw new InvalidOperationException("La cita no existe.");

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Paciente.{original.PacienteId}", "Exclusive");
                foreach (int id in new[] { original.EmpleadoId, edicion.EmpleadoId }.Distinct().OrderBy(id => id))
                    await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Medico.{id}", "Exclusive");
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Disponibilidad.{edicion.EmpleadoId}.{DiaSemana(nueva)}", "Shared");

                var actual = await ObtenerResumenAsync(conexion, transaccion, edicion.CitaId)
                    ?? throw new InvalidOperationException("La cita no existe.");

                ValidarModificable(actual);

                if (actual.FechaHora != edicion.FechaHoraActual || actual.EmpleadoId != edicion.EmpleadoIdActual)
                    throw new InvalidOperationException(
                        "Otra persona modificó esta cita mientras usted la editaba. Cierre y vuelva a abrirla.");

                bool cambiaFecha = actual.FechaHora != nueva;
                bool cambiaMedico = actual.EmpleadoId != edicion.EmpleadoId;
                string motivo = edicion.Motivo.Trim();
                bool cambiaDatos = actual.TipoCita != edicion.TipoCita || actual.Motivo != motivo;

                if (!cambiaFecha && !cambiaMedico && !cambiaDatos)
                    throw new InvalidOperationException("No se realizó ningún cambio en la cita.");

                string? motivoCambio = edicion.MotivoCambio?.Trim();

                if ((cambiaFecha || cambiaMedico) && string.IsNullOrWhiteSpace(motivoCambio))
                    throw new InvalidOperationException("Indique el motivo del cambio de fecha, hora o médico.");

                string medicoNuevo = actual.Medico;

                if (cambiaFecha || cambiaMedico)
                {
                    if (nueva <= DateTime.Now)
                        throw new InvalidOperationException("La cita debe programarse en una fecha y hora futuras.");

                    var medico = await ObtenerMedicoAsync(conexion, transaccion, edicion.EmpleadoId);
                    medicoNuevo = medico.Nombre;
                    await ValidarEspacioAsync(conexion, transaccion, actual.PacienteId, edicion.EmpleadoId,
                        medico.Duracion, nueva, actual.CitaId);
                }

                const string sqlActualizar = @"
                    UPDATE dbo.Citas
                    SET EmpleadoId = @EmpleadoId,
                        Fecha_Hora = @FechaHora,
                        TipoCita = @TipoCita,
                        Motivo = @Motivo
                    WHERE CitaId = @CitaId AND Estado = N'Programada';";

                await using (var comando = new SqlCommand(sqlActualizar, conexion, transaccion))
                {
                    comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = actual.CitaId;
                    comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = edicion.EmpleadoId;
                    comando.Parameters.Add("@FechaHora", SqlDbType.DateTime2).Value = nueva;
                    comando.Parameters.Add("@TipoCita", SqlDbType.NVarChar, 20).Value = edicion.TipoCita;
                    comando.Parameters.Add("@Motivo", SqlDbType.NVarChar, 300).Value = motivo;

                    if (await comando.ExecuteNonQueryAsync() != 1)
                        throw new InvalidOperationException("No fue posible actualizar la cita.");
                }

                if (cambiaFecha)
                {
                    const string sqlHistorial = @"
                        INSERT INTO dbo.ReagendamientosCitas
                            (CitaId, FechaHoraAnterior, FechaHoraNueva, Motivo, UsuarioId)
                        VALUES
                            (@CitaId, @Anterior, @Nueva, @Motivo, @UsuarioId);";

                    await using var comando = new SqlCommand(sqlHistorial, conexion, transaccion);
                    comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = actual.CitaId;
                    comando.Parameters.Add("@Anterior", SqlDbType.DateTime2).Value = actual.FechaHora;
                    comando.Parameters.Add("@Nueva", SqlDbType.DateTime2).Value = nueva;
                    comando.Parameters.Add("@Motivo", SqlDbType.NVarChar, 250).Value = motivoCambio!;
                    comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
                    await comando.ExecuteNonQueryAsync();
                }

                await AuditarAsync(conexion, transaccion, usuarioId, "UPDATE", actual.CitaId,
                    new
                    {
                        EmpleadoId = actual.EmpleadoId,
                        Fecha_Hora = actual.FechaHora.ToString("yyyy-MM-dd HH:mm"),
                        TipoCita = actual.TipoCita,
                        Motivo = actual.Motivo
                    },
                    new
                    {
                        EmpleadoId = edicion.EmpleadoId,
                        Fecha_Hora = nueva.ToString("yyyy-MM-dd HH:mm"),
                        TipoCita = edicion.TipoCita,
                        Motivo = motivo,
                        MotivoCambio = motivoCambio
                    });

                if (cambiaFecha || cambiaMedico)
                {
                    var aviso = new DatosAviso(actual.CitaId, actual.PacienteId, actual.Paciente,
                        actual.EmpleadoId, actual.Medico, actual.FechaHora,
                        edicion.EmpleadoId, medicoNuevo, nueva, motivoCambio);

                    await NotificarAsync(conexion, transaccion,
                        cambiaMedico ? TipoAviso.Reasignacion : TipoAviso.Reprogramacion,
                        aviso, usuarioId, actual.UsuarioRegistroId);
                }

                transaccion.Commit();

                return cambiaMedico ? "Cita reasignada correctamente."
                    : cambiaFecha ? "Cita reprogramada correctamente."
                    : "Cita actualizada correctamente.";
            }
            catch (Exception ex)
            {
                transaccion.Rollback();
                throw TraducirError(ex);
            }
        }

        public async Task CancelarAsync(int citaId, string motivoCancelacion, int usuarioId)
        {
            var original = await ObtenerResumenAsync(citaId)
                ?? throw new InvalidOperationException("La cita no existe.");

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Paciente.{original.PacienteId}", "Exclusive");
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Medico.{original.EmpleadoId}", "Exclusive");

                var actual = await ObtenerResumenAsync(conexion, transaccion, citaId)
                    ?? throw new InvalidOperationException("La cita no existe.");

                ValidarModificable(actual);

                string motivo = motivoCancelacion.Trim();

                const string sqlCancelar = @"
                    UPDATE dbo.Citas
                    SET Estado = N'Cancelada'
                    WHERE CitaId = @CitaId AND Estado = N'Programada';";

                await using (var comando = new SqlCommand(sqlCancelar, conexion, transaccion))
                {
                    comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;

                    if (await comando.ExecuteNonQueryAsync() != 1)
                        throw new InvalidOperationException("No fue posible cancelar la cita.");
                }

                await AuditarAsync(conexion, transaccion, usuarioId, "CANCELACION", citaId,
                    new { Estado = actual.Estado },
                    new { Estado = "Cancelada", MotivoCancelacion = motivo });

                var aviso = new DatosAviso(actual.CitaId, actual.PacienteId, actual.Paciente,
                    actual.EmpleadoId, actual.Medico, actual.FechaHora,
                    actual.EmpleadoId, actual.Medico, actual.FechaHora, motivo);

                await RegistrarHistorialAsync(conexion, transaccion, citaId, actual.Estado, "Cancelada", usuarioId);
                await NotificarAsync(conexion, transaccion, TipoAviso.Cancelacion, aviso, usuarioId, actual.UsuarioRegistroId);

                transaccion.Commit();
            }
            catch (Exception ex)
            {
                transaccion.Rollback();
                throw TraducirError(ex);
            }
        }

        public async Task RegistrarLlegadaAsync(int citaId, int usuarioId)
        {
            await CambiarEstadoAsync(citaId, usuarioId, null, "Programada", "EnEspera", async (conexion, transaccion, cita) =>
            {
                if (cita.FechaHora.Date != DateTime.Today)
                    throw new InvalidOperationException("La llegada solo se puede registrar el día de la cita.");

                const string sql = @"
                    UPDATE dbo.Citas
                    SET Estado = N'EnEspera',
                        HoraLlegada = @Ahora
                    WHERE CitaId = @CitaId AND Estado = N'Programada';";

                DateTime ahora = Truncar(DateTime.Now);
                await ActualizarAsync(conexion, transaccion, sql, cita.CitaId, ("@Ahora", ahora));

                await AuditarAsync(conexion, transaccion, usuarioId, "LLEGADA", cita.CitaId,
                    new { Estado = cita.Estado },
                    new { Estado = "EnEspera", HoraLlegada = ahora.ToString("yyyy-MM-dd HH:mm:ss") });

                var aviso = new DatosAviso(cita.CitaId, cita.PacienteId, cita.Paciente,
                    cita.EmpleadoId, cita.Medico, cita.FechaHora,
                    cita.EmpleadoId, cita.Medico, cita.FechaHora, null);
                await NotificarAsync(conexion, transaccion, TipoAviso.Llegada, aviso, usuarioId, null);
            });
        }

        public async Task IniciarAtencionAsync(int citaId, int usuarioId, int? medicoAsignado)
        {
            await CambiarEstadoAsync(citaId, usuarioId, medicoAsignado, "EnEspera", "EnAtencion", async (conexion, transaccion, cita) =>
            {
                const string sql = @"
                    UPDATE dbo.Citas
                    SET Estado = N'EnAtencion',
                        HoraInicioAtencion = @Ahora
                    WHERE CitaId = @CitaId AND Estado = N'EnEspera';";

                DateTime ahora = Truncar(DateTime.Now);
                await ActualizarAsync(conexion, transaccion, sql, cita.CitaId, ("@Ahora", ahora));

                await AuditarAsync(conexion, transaccion, usuarioId, "INICIO_ATENCION", cita.CitaId,
                    new { Estado = cita.Estado },
                    new { Estado = "EnAtencion", HoraInicioAtencion = ahora.ToString("yyyy-MM-dd HH:mm:ss") });
            });
        }

        public async Task FinalizarAtencionAsync(
            int citaId, string diagnostico, string? observaciones, int usuarioId, int? medicoAsignado)
        {
            await CambiarEstadoAsync(citaId, usuarioId, medicoAsignado, "EnAtencion", "Atendida", async (conexion, transaccion, cita) =>
            {
                const string sql = @"
                    UPDATE dbo.Citas
                    SET Estado = N'Atendida',
                        HoraFinAtencion = @Ahora,
                        Diagnostico = @Diagnostico,
                        Observaciones = @Observaciones
                    WHERE CitaId = @CitaId AND Estado = N'EnAtencion';";

                DateTime ahora = Truncar(DateTime.Now);
                await ActualizarAsync(conexion, transaccion, sql, cita.CitaId,
                    ("@Ahora", ahora),
                    ("@Diagnostico", diagnostico.Trim()),
                    ("@Observaciones", string.IsNullOrWhiteSpace(observaciones) ? DBNull.Value : observaciones.Trim()));

                await AuditarAsync(conexion, transaccion, usuarioId, "FIN_ATENCION", cita.CitaId,
                    new { Estado = cita.Estado },
                    new
                    {
                        Estado = "Atendida",
                        HoraFinAtencion = ahora.ToString("yyyy-MM-dd HH:mm:ss"),
                        Diagnostico = diagnostico.Trim(),
                        Observaciones = string.IsNullOrWhiteSpace(observaciones) ? null : observaciones.Trim()
                    });
            });
        }

        private async Task CambiarEstadoAsync(
            int citaId, int usuarioId, int? medicoAsignado, string estadoEsperado, string estadoNuevo,
            Func<SqlConnection, SqlTransaction, CitaResumen, Task> accion)
        {
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                var cita = await ObtenerResumenAsync(conexion, transaccion, citaId)
                    ?? throw new InvalidOperationException("La cita no existe.");

                if (medicoAsignado.HasValue && cita.EmpleadoId != medicoAsignado.Value)
                    throw new InvalidOperationException("Solo el médico asignado puede atender esta cita.");

                if (cita.Estado != estadoEsperado)
                    throw new InvalidOperationException(
                        $"No se puede pasar de {CitasIndexViewModel.TextoEstado(cita.Estado).ToLower()} a " +
                        $"{CitasIndexViewModel.TextoEstado(estadoNuevo).ToLower()}. " +
                        "Actualice la lista: la cita pudo cambiar de estado.");

                await accion(conexion, transaccion, cita);
                await RegistrarHistorialAsync(conexion, transaccion, citaId, cita.Estado, estadoNuevo, usuarioId);

                transaccion.Commit();
            }
            catch (Exception ex)
            {
                transaccion.Rollback();
                throw TraducirError(ex);
            }
        }

        private static async Task ActualizarAsync(
            SqlConnection conexion, SqlTransaction transaccion, string sql, int citaId,
            params (string Nombre, object Valor)[] parametros)
        {
            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;

            foreach (var (nombre, valor) in parametros)
                comando.Parameters.AddWithValue(nombre, valor);

            if (await comando.ExecuteNonQueryAsync() != 1)
                throw new InvalidOperationException("La cita cambió de estado. Actualice la lista e intente de nuevo.");
        }

        private static async Task RegistrarHistorialAsync(
            SqlConnection conexion, SqlTransaction transaccion,
            int citaId, string? estadoAnterior, string estadoNuevo, int usuarioId)
        {
            const string sql = @"
                INSERT INTO dbo.HistorialEstadosCitas
                    (CitaId, EstadoAnterior, EstadoNuevo, UsuarioId)
                VALUES
                    (@CitaId, @Anterior, @Nuevo, @UsuarioId);";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
            comando.Parameters.Add("@Anterior", SqlDbType.NVarChar, 30).Value = (object?)estadoAnterior ?? DBNull.Value;
            comando.Parameters.Add("@Nuevo", SqlDbType.NVarChar, 30).Value = estadoNuevo;
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            await comando.ExecuteNonQueryAsync();
        }

        private static DateTime Truncar(DateTime fecha) =>
            new(fecha.Year, fecha.Month, fecha.Day, fecha.Hour, fecha.Minute, fecha.Second);

        public async Task<HorasDisponiblesResultado> ObtenerHorasDisponiblesAsync(
            int empleadoId, DateTime dia, int? pacienteId, int? excluirCitaId)
        {
            var resultado = new HorasDisponiblesResultado();

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            (string Nombre, int Duracion) medico;

            try
            {
                medico = await ObtenerMedicoAsync(conexion, null, empleadoId);
            }
            catch (InvalidOperationException)
            {
                resultado.Mensaje = "El médico no está disponible para citas.";
                return resultado;
            }

            var franjas = await ObtenerFranjasAsync(conexion, null, empleadoId, DiaSemana(dia), dia.Date, medico.Duracion);

            if (franjas.Count == 0)
            {
                resultado.Mensaje = "El médico no tiene horario ese día. Revise los horarios médicos semanales.";
                return resultado;
            }

            var ocupadasMedico = await ObtenerCitasActivasAsync(conexion, null, "c.EmpleadoId = @Id", empleadoId, dia.Date, excluirCitaId);
            var ocupadasPaciente = pacienteId is > 0
                ? await ObtenerCitasActivasAsync(conexion, null, "c.PacienteId = @Id", pacienteId.Value, dia.Date, excluirCitaId)
                : new List<(DateTime Inicio, DateTime Fin)>();

            DateTime ahora = DateTime.Now;

            resultado.Horas = franjas
                .Where(f => f > ahora
                    && !SeCruza(ocupadasMedico, f, f.AddMinutes(medico.Duracion))
                    && !SeCruza(ocupadasPaciente, f, f.AddMinutes(medico.Duracion)))
                .Select(f => f.ToString("HH:mm"))
                .ToList();

            if (resultado.Horas.Count == 0)
                resultado.Mensaje = "No quedan horas disponibles para ese médico ese día.";

            return resultado;
        }

        public async Task RegistrarErrorAsync(int? usuarioId, string accion, Exception ex)
        {
            const string sql = @"
                INSERT INTO dbo.BitacoraErrores
                    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje)
                VALUES
                    (@UsuarioId, @Accion, N'CitasController', @Numero, @Severidad, @Linea, @Mensaje);";

            var sqlEx = (ex as SqlException) ?? (ex.InnerException as SqlException);

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = (object?)usuarioId ?? DBNull.Value;
            comando.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
            comando.Parameters.Add("@Numero", SqlDbType.Int).Value = (object?)sqlEx?.Number ?? DBNull.Value;
            comando.Parameters.Add("@Severidad", SqlDbType.Int).Value = (object?)sqlEx?.Class ?? DBNull.Value;
            comando.Parameters.Add("@Linea", SqlDbType.Int).Value = (object?)sqlEx?.LineNumber ?? DBNull.Value;
            comando.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value =
                ex.Message.Length <= 2000 ? ex.Message : ex.Message[..2000];

            await comando.ExecuteNonQueryAsync();
        }

        private static int DiaSemana(DateTime fecha) => ((int)fecha.DayOfWeek + 6) % 7 + 1;

        private static void ValidarModificable(CitaResumen cita)
        {
            if (cita.Estado != "Programada")
                throw new InvalidOperationException(
                    $"Solo se pueden modificar o cancelar citas programadas. Esta cita está {CitasIndexViewModel.TextoEstado(cita.Estado).ToLower()}.");

            if (cita.FechaHora <= DateTime.Now)
                throw new InvalidOperationException("No se pueden modificar ni cancelar citas cuya fecha ya pasó.");
        }

        private static Exception TraducirError(Exception ex) => ex switch
        {
            SqlException sql when sql.Number is 2601 or 2627 =>
                new InvalidOperationException("El médico ya tiene una cita registrada en esa fecha y hora.", ex),
            SqlException sql when sql.Number == 51020 =>
                new InvalidOperationException("La cita requiere un médico activo.", ex),
            SqlException sql when sql.Number >= 50000 =>
                new InvalidOperationException(sql.Message, ex),
            _ => ex
        };

        private static async Task<CitaResumen?> ObtenerResumenAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int citaId)
        {
            const string sql = @"
                SELECT c.CitaId, c.PacienteId, CONCAT(p.Nombre, N' ', p.Apellidos),
                       c.EmpleadoId, CONCAT(e.Nombre, N' ', e.Apellidos),
                       c.Fecha_Hora, c.TipoCita, c.Motivo, c.Estado, c.UsuarioRegistroId,
                       c.HoraLlegada, c.HoraInicioAtencion
                FROM dbo.Citas c WITH (UPDLOCK, HOLDLOCK)
                JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE c.CitaId = @CitaId;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;

            await using var lector = await comando.ExecuteReaderAsync();

            if (!await lector.ReadAsync())
                return null;

            return new CitaResumen
            {
                CitaId = lector.GetInt32(0),
                PacienteId = lector.GetInt32(1),
                Paciente = lector.GetString(2),
                EmpleadoId = lector.GetInt32(3),
                Medico = lector.GetString(4),
                FechaHora = lector.GetDateTime(5),
                TipoCita = lector.GetString(6),
                Motivo = lector.GetString(7),
                Estado = lector.GetString(8),
                UsuarioRegistroId = lector.IsDBNull(9) ? null : lector.GetInt32(9),
                HoraLlegada = lector.IsDBNull(10) ? null : lector.GetDateTime(10),
                HoraInicioAtencion = lector.IsDBNull(11) ? null : lector.GetDateTime(11)
            };
        }

        private static async Task<(string Nombre, int Duracion)> ObtenerMedicoAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int empleadoId)
        {
            const string sql = @"
                SELECT CONCAT(Nombre, N' ', Apellidos), DuracionCitaMin
                FROM dbo.Empleados
                WHERE EmpleadoId = @EmpleadoId AND Activo = 1 AND EsMedico = 1;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = empleadoId;

            await using var lector = await comando.ExecuteReaderAsync();

            if (!await lector.ReadAsync())
                throw new InvalidOperationException("El médico no existe, está inactivo o no es personal médico.");

            if (lector.IsDBNull(1) || Convert.ToInt32(lector.GetValue(1)) <= 0)
                throw new InvalidOperationException("El médico no tiene una duración de cita válida.");

            return (lector.GetString(0), Convert.ToInt32(lector.GetValue(1)));
        }

        private static async Task ValidarEspacioAsync(
            SqlConnection conexion, SqlTransaction transaccion,
            int pacienteId, int empleadoId, int duracion, DateTime inicio, int? excluirCitaId)
        {
            DateTime fin = inicio.AddMinutes(duracion);
            var franjas = await ObtenerFranjasAsync(conexion, transaccion, empleadoId, DiaSemana(inicio), inicio.Date, duracion);

            if (franjas.Count == 0)
                throw new InvalidOperationException(
                    "El médico no tiene horario disponible ese día. Revise los horarios médicos semanales.");

            if (!franjas.Contains(inicio))
            {
                DateTime? siguiente = franjas.Where(f => f > inicio).Select(f => (DateTime?)f).FirstOrDefault();
                throw new InvalidOperationException(siguiente is null
                    ? "La hora está fuera del horario del médico."
                    : $"La hora está fuera del horario del médico. Siguiente hora del horario: {siguiente:HH:mm}.");
            }

            var ocupadasPaciente = await ObtenerCitasActivasAsync(conexion, transaccion, "c.PacienteId = @Id", pacienteId, inicio.Date, excluirCitaId);
            var ocupadasMedico = await ObtenerCitasActivasAsync(conexion, transaccion, "c.EmpleadoId = @Id", empleadoId, inicio.Date, excluirCitaId);

            if (SeCruza(ocupadasPaciente, inicio, fin))
                throw new InvalidOperationException("El paciente ya tiene otra cita activa en ese horario.");

            if (SeCruza(ocupadasMedico, inicio, fin))
            {
                DateTime? proxima = franjas
                    .Where(f => f > inicio
                        && !SeCruza(ocupadasMedico, f, f.AddMinutes(duracion))
                        && !SeCruza(ocupadasPaciente, f, f.AddMinutes(duracion)))
                    .Select(f => (DateTime?)f)
                    .FirstOrDefault();

                throw new InvalidOperationException(proxima is null
                    ? "Horario ocupado. No hay más espacios disponibles ese día."
                    : $"Horario ocupado. Próxima hora disponible: {proxima:HH:mm}.");
            }
        }

        private static async Task AuditarAsync(
            SqlConnection conexion, SqlTransaction transaccion, int usuarioId,
            string accion, int citaId, object? anteriores, object nuevos)
        {
            const string sql = @"
                INSERT INTO dbo.BitacoraAuditoria
                    (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
                VALUES
                    (@UsuarioId, @Accion, N'Citas', @RegistroId, @Anteriores, @Nuevos, N'CitasController');";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            comando.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
            comando.Parameters.Add("@RegistroId", SqlDbType.NVarChar, 100).Value = citaId.ToString();
            comando.Parameters.Add("@Anteriores", SqlDbType.NVarChar, -1).Value =
                anteriores is null ? DBNull.Value : JsonSerializer.Serialize(anteriores, OpcionesJson);
            comando.Parameters.Add("@Nuevos", SqlDbType.NVarChar, -1).Value = JsonSerializer.Serialize(nuevos, OpcionesJson);
            await comando.ExecuteNonQueryAsync();
        }

        private enum TipoAviso { Registro, Reprogramacion, Reasignacion, Cancelacion, Llegada }

        private sealed record DatosAviso(
            int CitaId, int PacienteId, string Paciente,
            int EmpleadoAnteriorId, string MedicoAnterior, DateTime FechaAnterior,
            int EmpleadoNuevoId, string MedicoNuevo, DateTime FechaNueva, string? Motivo);

        private static async Task NotificarAsync(
            SqlConnection conexion, SqlTransaction transaccion, TipoAviso tipo,
            DatosAviso a, int actorId, int? registranteId)
        {
            string cuando(DateTime f) => $"{f:dd/MM/yyyy} a las {f:HH:mm}";
            string motivo = string.IsNullOrWhiteSpace(a.Motivo)
                ? string.Empty
                : " Motivo: " + a.Motivo.Trim().TrimEnd('.') + ".";
            string antes = cuando(a.FechaAnterior);
            string ahora = cuando(a.FechaNueva);

            var destinatarios = new Dictionary<int, string>();

            void Agregar(IEnumerable<int> usuarios, string mensaje)
            {
                foreach (int usuario in usuarios)
                    destinatarios.TryAdd(usuario, mensaje);
            }

            var medicosNuevos = await UsuariosDeMedicoAsync(conexion, transaccion, a.EmpleadoNuevoId);
            var medicosAnteriores = tipo == TipoAviso.Reasignacion
                ? await UsuariosDeMedicoAsync(conexion, transaccion, a.EmpleadoAnteriorId)
                : new List<int>();
            var clientes = tipo == TipoAviso.Llegada
                ? new List<int>()
                : await UsuariosDeClientesAsync(conexion, transaccion, a.PacienteId);
            var registrante = registranteId.HasValue ? new[] { registranteId.Value } : Array.Empty<int>();

            switch (tipo)
            {
                case TipoAviso.Llegada:
                    Agregar(new[] { actorId },
                        $"Llegada registrada: {a.Paciente} llegó a la cita #{a.CitaId} de las {a.FechaNueva:HH:mm} con {a.MedicoNuevo}.");
                    Agregar(medicosNuevos,
                        $"{a.Paciente} llegó a la cita #{a.CitaId} de las {a.FechaNueva:HH:mm} y está en espera.");
                    break;

                case TipoAviso.Registro:
                    Agregar(new[] { actorId },
                        $"Registro realizado: cita #{a.CitaId} para {a.Paciente} con {a.MedicoNuevo} el {ahora}.");
                    Agregar(medicosNuevos,
                        $"Nueva cita #{a.CitaId} en su agenda: {a.Paciente} el {ahora}.");
                    Agregar(registrante,
                        $"La cita #{a.CitaId} que usted registró para {a.Paciente} quedó programada con {a.MedicoNuevo} el {ahora}.");
                    Agregar(clientes,
                        $"Se programó una cita para {a.Paciente} con {a.MedicoNuevo} el {ahora}.");
                    break;

                case TipoAviso.Reprogramacion:
                    Agregar(new[] { actorId },
                        $"Reprogramación realizada: cita #{a.CitaId} de {a.Paciente} con {a.MedicoNuevo} del {antes} al {ahora}.{motivo}");
                    Agregar(medicosNuevos,
                        $"La cita #{a.CitaId} de {a.Paciente} en su agenda fue reprogramada del {antes} al {ahora}.{motivo}");
                    Agregar(registrante,
                        $"La cita #{a.CitaId} que usted registró para {a.Paciente} fue reprogramada del {antes} al {ahora}.{motivo}");
                    Agregar(clientes,
                        $"La cita de {a.Paciente} con {a.MedicoNuevo} fue reprogramada del {antes} al {ahora}.{motivo}");
                    break;

                case TipoAviso.Reasignacion:
                    Agregar(new[] { actorId },
                        $"Reasignación realizada: cita #{a.CitaId} de {a.Paciente}, antes con {a.MedicoAnterior} el {antes}, ahora con {a.MedicoNuevo} el {ahora}.{motivo}");
                    Agregar(medicosAnteriores,
                        $"La cita #{a.CitaId} de {a.Paciente} del {antes} fue reasignada a {a.MedicoNuevo}. Ya no está en su agenda.{motivo}");
                    Agregar(medicosNuevos,
                        $"Se le asignó la cita #{a.CitaId} de {a.Paciente} el {ahora}.{motivo}");
                    Agregar(registrante,
                        $"La cita #{a.CitaId} que usted registró para {a.Paciente} fue reasignada: antes con {a.MedicoAnterior} el {antes}, ahora con {a.MedicoNuevo} el {ahora}.{motivo}");
                    Agregar(clientes,
                        $"La cita de {a.Paciente} ahora será con {a.MedicoNuevo} el {ahora} (antes con {a.MedicoAnterior} el {antes}).{motivo}");
                    break;

                case TipoAviso.Cancelacion:
                    Agregar(new[] { actorId },
                        $"Cancelación realizada: cita #{a.CitaId} de {a.Paciente} con {a.MedicoAnterior} del {antes}.{motivo}");
                    Agregar(medicosNuevos,
                        $"La cita #{a.CitaId} de {a.Paciente} del {antes} fue cancelada y se liberó de su agenda.{motivo}");
                    Agregar(registrante,
                        $"La cita #{a.CitaId} que usted registró para {a.Paciente} del {antes} fue cancelada.{motivo}");
                    Agregar(clientes,
                        $"La cita de {a.Paciente} con {a.MedicoAnterior} del {antes} fue cancelada.{motivo}");
                    break;
            }

            const string sql = @"
                INSERT INTO dbo.BitacoraNotificaciones
                    (PacienteId, CitaId, Mensaje, EstadoEnvio, UsuarioDestinoId)
                VALUES
                    (@PacienteId, @CitaId, @Mensaje, N'Pendiente', @UsuarioDestinoId);";

            foreach (var (usuario, mensaje) in destinatarios)
            {
                await using var comando = new SqlCommand(sql, conexion, transaccion);
                comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = a.PacienteId;
                comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = a.CitaId;
                comando.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value =
                    mensaje.Length <= 2000 ? mensaje : mensaje[..2000];
                comando.Parameters.Add("@UsuarioDestinoId", SqlDbType.Int).Value = usuario;
                await comando.ExecuteNonQueryAsync();
            }
        }

        private static async Task<List<int>> UsuariosDeMedicoAsync(
            SqlConnection conexion, SqlTransaction transaccion, int empleadoId)
        {
            const string sql = @"
                SELECT UsuarioId FROM dbo.Usuarios
                WHERE EmpleadoId = @Id AND Activo = 1;";

            return await ListarIdsAsync(conexion, transaccion, sql, empleadoId);
        }

        private static async Task<List<int>> UsuariosDeClientesAsync(
            SqlConnection conexion, SqlTransaction transaccion, int pacienteId)
        {
            const string sql = @"
                IF OBJECT_ID(N'dbo.UsuarioCliente', N'U') IS NOT NULL
                    EXEC sys.sp_executesql N'
                        SELECT DISTINCT uc.UsuarioId
                        FROM dbo.ClientePaciente cp
                        JOIN dbo.UsuarioCliente uc ON uc.ClienteId = cp.ClienteId
                        JOIN dbo.Usuarios u ON u.UsuarioId = uc.UsuarioId AND u.Activo = 1
                        WHERE cp.PacienteId = @Id;',
                        N'@Id INT', @Id = @Id;";

            return await ListarIdsAsync(conexion, transaccion, sql, pacienteId);
        }

        private static async Task<List<int>> ListarIdsAsync(
            SqlConnection conexion, SqlTransaction transaccion, string sql, int id)
        {
            var ids = new List<int>();

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Id", SqlDbType.Int).Value = id;

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
                ids.Add(lector.GetInt32(0));

            return ids;
        }

        private static async Task BloquearAsync(
            SqlConnection conexion, SqlTransaction transaccion, string recurso, string modo)
        {
            const string sql = @"
                DECLARE @Resultado INT;
                EXEC @Resultado = sys.sp_getapplock
                    @Resource = @Recurso,
                    @LockMode = @Modo,
                    @LockOwner = N'Transaction',
                    @LockTimeout = 10000;
                SELECT @Resultado;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Recurso", SqlDbType.NVarChar, 255).Value = recurso;
            comando.Parameters.Add("@Modo", SqlDbType.NVarChar, 32).Value = modo;

            if (Convert.ToInt32(await comando.ExecuteScalarAsync()) < 0)
                throw new InvalidOperationException("No fue posible reservar el horario. Intente de nuevo.");
        }

        private static async Task<List<DateTime>> ObtenerFranjasAsync(
            SqlConnection conexion, SqlTransaction? transaccion,
            int empleadoId, int diaSemana, DateTime dia, int duracion)
        {
            const string sql = @"
                SELECT HoraInicio, HoraFin
                FROM dbo.DisponibilidadMedicaSemanal
                WHERE EmpleadoId = @EmpleadoId AND DiaSemana = @DiaSemana AND Activo = 1;";

            var franjas = new SortedSet<DateTime>();

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = empleadoId;
            comando.Parameters.Add("@DiaSemana", SqlDbType.Int).Value = diaSemana;

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
            {
                DateTime desde = dia.Add(lector.GetTimeSpan(0));
                DateTime hasta = dia.Add(lector.GetTimeSpan(1));

                for (DateTime f = desde; f.AddMinutes(duracion) <= hasta; f = f.AddMinutes(duracion))
                    franjas.Add(f);
            }

            return franjas.ToList();
        }

        private static async Task<List<(DateTime Inicio, DateTime Fin)>> ObtenerCitasActivasAsync(
            SqlConnection conexion, SqlTransaction? transaccion, string condicion,
            int id, DateTime dia, int? excluirCitaId)
        {
            string sql = $@"
                SELECT c.Fecha_Hora, ISNULL(NULLIF(e.DuracionCitaMin, 0), 1440)
                FROM dbo.Citas c WITH (UPDLOCK, HOLDLOCK)
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE {condicion}
                  AND (@Excluir IS NULL OR c.CitaId <> @Excluir)
                  AND c.Estado IN (N'Programada', N'EnEspera', N'EnAtencion')
                  AND c.Fecha_Hora >= DATEADD(DAY, -1, @Dia)
                  AND c.Fecha_Hora < DATEADD(DAY, 2, @Dia);";

            var citas = new List<(DateTime, DateTime)>();

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Id", SqlDbType.Int).Value = id;
            comando.Parameters.Add("@Dia", SqlDbType.DateTime2).Value = dia;
            comando.Parameters.Add("@Excluir", SqlDbType.Int).Value = (object?)excluirCitaId ?? DBNull.Value;

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
            {
                DateTime inicio = lector.GetDateTime(0);
                citas.Add((inicio, inicio.AddMinutes(Convert.ToInt32(lector.GetValue(1)))));
            }

            return citas;
        }

        private static bool SeCruza(List<(DateTime Inicio, DateTime Fin)> citas, DateTime inicio, DateTime fin) =>
            citas.Any(c => c.Inicio < fin && c.Fin > inicio);

        private async Task<List<OpcionCita>> ListarOpcionesAsync(
            string sql, Action<SqlCommand>? parametros = null)
        {
            var opciones = new List<OpcionCita>();

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            parametros?.Invoke(comando);

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
            {
                opciones.Add(new OpcionCita
                {
                    Id = lector.GetInt32(0),
                    Texto = lector.GetString(1)
                });
            }

            return opciones;
        }

        private static string EscaparLike(string valor) =>
            valor.Replace(@"\", @"\\")
                 .Replace("%", @"\%")
                 .Replace("_", @"\_")
                 .Replace("[", @"\[");
    }
}
