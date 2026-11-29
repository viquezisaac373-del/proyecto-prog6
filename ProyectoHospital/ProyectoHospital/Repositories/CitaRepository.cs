using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;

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
                resultado.Total = lector.GetInt32(12);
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
                    Especialidad = lector.IsDBNull(11) ? null : lector.GetString(11)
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
            int diaSemana = ((int)inicio.DayOfWeek + 6) % 7 + 1;

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Paciente.{cita.PacienteId}", "Exclusive");
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Citas.Medico.{cita.EmpleadoId}", "Exclusive");
                await BloquearAsync(conexion, transaccion, $"Hospinomenal.Disponibilidad.{cita.EmpleadoId}.{diaSemana}", "Shared");

                const string sqlPaciente = @"
                    SELECT COUNT(1) FROM dbo.Pacientes
                    WHERE PacienteId = @PacienteId AND Activo = 1;";

                await using (var comando = new SqlCommand(sqlPaciente, conexion, transaccion))
                {
                    comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = cita.PacienteId;
                    if (Convert.ToInt32(await comando.ExecuteScalarAsync()) != 1)
                        throw new InvalidOperationException("El paciente no existe o está inactivo.");
                }

                const string sqlMedico = @"
                    SELECT DuracionCitaMin FROM dbo.Empleados
                    WHERE EmpleadoId = @EmpleadoId AND Activo = 1 AND EsMedico = 1;";

                int duracion;
                await using (var comando = new SqlCommand(sqlMedico, conexion, transaccion))
                {
                    comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = cita.EmpleadoId;
                    var valor = await comando.ExecuteScalarAsync();

                    if (valor is null)
                        throw new InvalidOperationException("El médico no existe, está inactivo o no es personal médico.");
                    if (valor is DBNull || Convert.ToInt32(valor) <= 0)
                        throw new InvalidOperationException("El médico no tiene una duración de cita válida.");

                    duracion = Convert.ToInt32(valor);
                }

                DateTime fin = inicio.AddMinutes(duracion);
                var franjas = await ObtenerFranjasAsync(conexion, transaccion, cita.EmpleadoId, diaSemana, inicio.Date, duracion);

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

                var ocupadasPaciente = await ObtenerCitasActivasAsync(conexion, transaccion, "c.PacienteId = @Id", cita.PacienteId, inicio.Date);
                var ocupadasMedico = await ObtenerCitasActivasAsync(conexion, transaccion, "c.EmpleadoId = @Id", cita.EmpleadoId, inicio.Date);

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

                const string sqlInsertar = @"
                    INSERT INTO dbo.Citas
                        (PacienteId, EmpleadoId, UsuarioRegistroId, Fecha_Hora, TipoCita, Motivo)
                    OUTPUT INSERTED.CitaId
                    VALUES
                        (@PacienteId, @EmpleadoId, @UsuarioId, @FechaHora, @TipoCita, @Motivo);";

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

                const string sqlAuditoria = @"
                    INSERT INTO dbo.BitacoraAuditoria
                        (UsuarioId, Accion, Tabla_Modificada, RegistroId, VNuevos, Objeto)
                    VALUES
                        (@UsuarioId, N'INSERT', N'Citas', @RegistroId, @Detalle, N'CitasController');";

                await using (var comando = new SqlCommand(sqlAuditoria, conexion, transaccion))
                {
                    comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
                    comando.Parameters.Add("@RegistroId", SqlDbType.NVarChar, 100).Value = citaId.ToString();
                    comando.Parameters.Add("@Detalle", SqlDbType.NVarChar, -1).Value =
                        $"PacienteId={cita.PacienteId}; EmpleadoId={cita.EmpleadoId}; " +
                        $"Fecha={inicio:yyyy-MM-dd HH:mm}; Tipo={cita.TipoCita}";
                    await comando.ExecuteNonQueryAsync();
                }

                transaccion.Commit();
                return citaId;
            }
            catch (SqlException ex) when (ex.Number is 2601 or 2627)
            {
                transaccion.Rollback();
                throw new InvalidOperationException("El médico ya tiene una cita registrada en esa fecha y hora.", ex);
            }
            catch (SqlException ex) when (ex.Number == 51020)
            {
                transaccion.Rollback();
                throw new InvalidOperationException("La cita requiere un médico activo.", ex);
            }
            catch
            {
                transaccion.Rollback();
                throw;
            }
        }

        public async Task<HorasDisponiblesResultado> ObtenerHorasDisponiblesAsync(
            int empleadoId, DateTime dia, int? pacienteId)
        {
            var resultado = new HorasDisponiblesResultado();
            int diaSemana = ((int)dia.DayOfWeek + 6) % 7 + 1;

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            const string sqlMedico = @"
                SELECT DuracionCitaMin FROM dbo.Empleados
                WHERE EmpleadoId = @EmpleadoId AND Activo = 1 AND EsMedico = 1;";

            int duracion;
            await using (var comando = new SqlCommand(sqlMedico, conexion))
            {
                comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = empleadoId;
                var valor = await comando.ExecuteScalarAsync();

                if (valor is null or DBNull || Convert.ToInt32(valor) <= 0)
                {
                    resultado.Mensaje = "El médico no está disponible para citas.";
                    return resultado;
                }

                duracion = Convert.ToInt32(valor);
            }

            var franjas = await ObtenerFranjasAsync(conexion, null, empleadoId, diaSemana, dia.Date, duracion);

            if (franjas.Count == 0)
            {
                resultado.Mensaje = "El médico no tiene horario ese día. Revise los horarios médicos semanales.";
                return resultado;
            }

            var ocupadasMedico = await ObtenerCitasActivasAsync(conexion, null, "c.EmpleadoId = @Id", empleadoId, dia.Date);
            var ocupadasPaciente = pacienteId is > 0
                ? await ObtenerCitasActivasAsync(conexion, null, "c.PacienteId = @Id", pacienteId.Value, dia.Date)
                : new List<(DateTime Inicio, DateTime Fin)>();

            DateTime ahora = DateTime.Now;

            resultado.Horas = franjas
                .Where(f => f > ahora
                    && !SeCruza(ocupadasMedico, f, f.AddMinutes(duracion))
                    && !SeCruza(ocupadasPaciente, f, f.AddMinutes(duracion)))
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

            var sqlEx = ex as SqlException;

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
            SqlConnection conexion, SqlTransaction? transaccion, string condicion, int id, DateTime dia)
        {
            string sql = $@"
                SELECT c.Fecha_Hora, ISNULL(NULLIF(e.DuracionCitaMin, 0), 1440)
                FROM dbo.Citas c WITH (UPDLOCK, HOLDLOCK)
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE {condicion}
                  AND c.Estado IN (N'Programada', N'EnEspera', N'EnAtencion')
                  AND c.Fecha_Hora >= DATEADD(DAY, -1, @Dia)
                  AND c.Fecha_Hora < DATEADD(DAY, 2, @Dia);";

            var citas = new List<(DateTime, DateTime)>();

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Id", SqlDbType.Int).Value = id;
            comando.Parameters.Add("@Dia", SqlDbType.DateTime2).Value = dia;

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
