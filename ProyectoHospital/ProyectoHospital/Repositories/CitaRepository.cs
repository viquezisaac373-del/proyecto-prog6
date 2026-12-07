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

        // Listado exclusivo de emergencias. No modifica la consulta general de citas.
        public async Task<List<EmergenciaFila>> ConsultarEmergenciasAsync(
            EmergenciasIndexViewModel filtro)
        {
            const string sql = @"
                SELECT c.CitaId, CONCAT(p.Nombre, N' ', p.Apellidos),
                       CONCAT(e.Nombre, N' ', e.Apellidos), c.Fecha_Hora,
                       c.Motivo, c.Estado, c.Triaje
                FROM dbo.Citas c
                JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE c.TipoCita = N'Emergencia'
                  AND (@Desde IS NULL OR c.Fecha_Hora >= @Desde)
                  AND (@Hasta IS NULL OR c.Fecha_Hora < DATEADD(DAY, 1, @Hasta))
                  AND (@MedicoId IS NULL OR c.EmpleadoId = @MedicoId)
                  AND (@Estado IS NULL OR c.Estado = @Estado)
                  AND (@Triaje IS NULL OR c.Triaje = @Triaje
                       OR (@Triaje = N'SinClasificar' AND c.Triaje IS NULL))
                  AND (@Paciente IS NULL
                       OR CONCAT(p.Nombre, N' ', p.Apellidos) LIKE @Paciente ESCAPE N'\'
                       OR p.Numero_Identificacion LIKE @Paciente ESCAPE N'\')
                ORDER BY c.Fecha_Hora DESC, c.CitaId DESC;";

            var filas = new List<EmergenciaFila>();
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@Desde", SqlDbType.Date).Value =
                (object?)filtro.Desde?.Date ?? DBNull.Value;
            comando.Parameters.Add("@Hasta", SqlDbType.Date).Value =
                (object?)filtro.Hasta?.Date ?? DBNull.Value;
            comando.Parameters.Add("@MedicoId", SqlDbType.Int).Value =
                (object?)filtro.MedicoId ?? DBNull.Value;
            comando.Parameters.Add("@Estado", SqlDbType.NVarChar, 30).Value =
                (object?)filtro.Estado ?? DBNull.Value;
            comando.Parameters.Add("@Triaje", SqlDbType.NVarChar, 20).Value =
                (object?)filtro.Triaje ?? DBNull.Value;
            comando.Parameters.Add("@Paciente", SqlDbType.NVarChar, 260).Value =
                string.IsNullOrWhiteSpace(filtro.Paciente) ? DBNull.Value
                : $"%{EscaparLike(filtro.Paciente.Trim())}%";

            await using var lector = await comando.ExecuteReaderAsync();
            while (await lector.ReadAsync())
            {
                filas.Add(new EmergenciaFila
                {
                    CitaId = lector.GetInt32(0),
                    Paciente = lector.GetString(1),
                    Medico = lector.GetString(2),
                    FechaHora = lector.GetDateTime(3),
                    Motivo = lector.GetString(4),
                    Estado = lector.GetString(5),
                    Triaje = lector.IsDBNull(6) ? null : lector.GetString(6)
                });
            }
            return filas;
        }

        // Indicadores de todas las emergencias o de una fecha programada.
        public async Task<EmergenciasDashboard> ConsultarDashboardEmergenciasAsync(
            int? medicoId = null, DateTime? fecha = null)
        {
            const string sql = @"
                SELECT COUNT(*),
                       COUNT(CASE WHEN Triaje = N'Rojo' AND Estado IN
                           (N'Programada', N'EnEspera', N'EnAtencion') THEN 1 END),
                       COUNT(CASE WHEN Estado = N'EnEspera' THEN 1 END),
                       COUNT(CASE WHEN Estado = N'Atendida' THEN 1 END),
                       AVG(CASE WHEN HoraLlegada IS NOT NULL AND HoraInicioAtencion IS NOT NULL
                                 AND HoraInicioAtencion >= HoraLlegada
                           THEN CONVERT(DECIMAL(19,4), DATEDIFF_BIG(SECOND, HoraLlegada,
                                HoraInicioAtencion)) / 60.0 END),
                       COUNT(CASE WHEN Triaje = N'Rojo' THEN 1 END),
                       COUNT(CASE WHEN Triaje = N'Naranja' THEN 1 END),
                       COUNT(CASE WHEN Triaje = N'Amarillo' THEN 1 END),
                       COUNT(CASE WHEN Triaje = N'Verde' THEN 1 END),
                       COUNT(CASE WHEN Triaje = N'Azul' THEN 1 END),
                       COUNT(CASE WHEN Triaje IS NULL THEN 1 END)
                FROM dbo.Citas
                WHERE TipoCita = N'Emergencia'
                  AND (@Fecha IS NULL OR Fecha_Hora >= @Fecha)
                  AND (@Fin IS NULL OR Fecha_Hora < @Fin)
                  AND (@MedicoId IS NULL OR EmpleadoId = @MedicoId);";
            if (fecha?.Date == DateTime.MaxValue.Date)
                throw new ArgumentOutOfRangeException(nameof(fecha));
            var resumen = new EmergenciasDashboard { Fecha = fecha?.Date };
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@Fecha", SqlDbType.Date).Value =
                (object?)resumen.Fecha ?? DBNull.Value;
            comando.Parameters.Add("@Fin", SqlDbType.Date).Value =
                (object?)resumen.Fecha?.AddDays(1) ?? DBNull.Value;
            comando.Parameters.Add("@MedicoId", SqlDbType.Int).Value = (object?)medicoId ?? DBNull.Value;
            await using var lector = await comando.ExecuteReaderAsync();
            if (await lector.ReadAsync())
            {
                resumen.Total = lector.GetInt32(0);
                resumen.CriticasActivas = lector.GetInt32(1);
                resumen.EnEspera = lector.GetInt32(2);
                resumen.Atendidas = lector.GetInt32(3);
                resumen.PromedioEsperaMin = lector.IsDBNull(4) ? null : lector.GetDecimal(4);
                string[] nombres = { "Rojo", "Naranja", "Amarillo", "Verde", "Azul", "Sin clasificar" };
                for (int i = 0; i < nombres.Length; i++)
                    resumen.Clasificaciones.Add(new EmergenciaTriajeTotal
                    {
                        Nombre = nombres[i],
                        Total = lector.GetInt32(5 + i)
                    });
            }
            return resumen;
        }

        // Médico activo y autorizado, para delimitar la consulta de emergencias.
        public async Task<int?> ObtenerMedicoActivoEmergenciasAsync(int usuarioId)
        {
            const string sql = @"
                SELECT e.EmpleadoId
                FROM dbo.Usuarios u
                JOIN dbo.Empleados e ON e.EmpleadoId = u.EmpleadoId
                WHERE u.UsuarioId = @UsuarioId AND u.Activo = 1
                  AND e.Activo = 1 AND e.EsMedico = 1
                  AND EXISTS (SELECT 1 FROM dbo.UsuarioRol ur
                      JOIN dbo.Roles r ON r.RolId = ur.RolId
                      WHERE ur.UsuarioId = u.UsuarioId AND r.Activo = 1
                        AND r.Nombre_del_Rol = N'Medico');";
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            var valor = await comando.ExecuteScalarAsync();
            return valor is null or DBNull ? null : Convert.ToInt32(valor);
        }

        // Los permisos se comprueban también en SQL, no solo en el controlador.
        private static async Task<ValoracionEmergenciaDetalle?> LeerValoracionEmergenciaAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int citaId, int usuarioId)
        {
            const string sql = @"
                SELECT c.CitaId, c.PacienteId, c.EmpleadoId,
                       CONCAT(p.Nombre, N' ', p.Apellidos),
                       CONCAT(e.Nombre, N' ', e.Apellidos),
                       c.Fecha_Hora, c.Estado, c.Motivo, c.Triaje,
                       c.DiagnosticoPreliminar, c.TratamientoEmergencia
                FROM dbo.Citas c WITH (UPDLOCK, HOLDLOCK)
                JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE c.CitaId = @CitaId AND c.TipoCita = N'Emergencia'
                  AND EXISTS (SELECT 1 FROM dbo.Usuarios u
                      JOIN dbo.UsuarioRol ur ON ur.UsuarioId = u.UsuarioId
                      JOIN dbo.Roles r ON r.RolId = ur.RolId
                      WHERE u.UsuarioId = @UsuarioId AND u.Activo = 1 AND r.Activo = 1
                      AND (r.Nombre_del_Rol = N'Administrador'
                        OR (r.Nombre_del_Rol = N'Medico' AND u.EmpleadoId = c.EmpleadoId
                            AND e.Activo = 1 AND e.EsMedico = 1)));";
            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            await using var lector = await comando.ExecuteReaderAsync();
            if (!await lector.ReadAsync()) return null;
            var detalle = new ValoracionEmergenciaDetalle
            {
                PacienteId = lector.GetInt32(1),
                EmpleadoId = lector.GetInt32(2),
                Paciente = lector.GetString(3),
                Medico = lector.GetString(4),
                FechaHora = lector.GetDateTime(5),
                Estado = lector.GetString(6),
                Motivo = lector.GetString(7),
                Formulario = new ValoracionEmergenciaForm
                {
                    CitaId = lector.GetInt32(0),
                    Triaje = lector.IsDBNull(8) ? null : lector.GetString(8),
                    DiagnosticoPreliminar = lector.IsDBNull(9) ? null : lector.GetString(9),
                    TratamientoEmergencia = lector.IsDBNull(10) ? null : lector.GetString(10)
                }
            };
            detalle.Formulario.Version = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(
                System.Text.Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
                {
                    detalle.Formulario.CitaId,
                    detalle.PacienteId,
                    detalle.EmpleadoId,
                    detalle.FechaHora,
                    detalle.Estado,
                    detalle.Formulario.Triaje,
                    detalle.Formulario.DiagnosticoPreliminar,
                    detalle.Formulario.TratamientoEmergencia
                }))));
            return detalle;
        }

        // Documentos y hoja clínica: autorización por cita en la misma transacción.
        public async Task<DocumentosEmergenciaPagina?> ConsultarDocumentosEmergenciaAsync(int citaId, int usuarioId)
        {
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var tx = conexion.BeginTransaction(IsolationLevel.Serializable);
            var detalle = await LeerValoracionEmergenciaAsync(conexion, tx, citaId, usuarioId);
            if (detalle is null) return null;
            var pagina = new DocumentosEmergenciaPagina { Emergencia = detalle };
            const string sql = @"SELECT DocumentoId, NombreArchivo, TipoContenido,
                CONVERT(BIGINT, DATALENGTH(Contenido)), FechaRegistro, Activo, MotivoDesactivacion
                FROM dbo.DocumentosEmergencias WHERE CitaId = @CitaId
                ORDER BY Activo DESC, FechaRegistro DESC, DocumentoId DESC;";
            await using (var cmd = new SqlCommand(sql, conexion, tx))
            {
                cmd.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
                await using var r = await cmd.ExecuteReaderAsync();
                while (await r.ReadAsync())
                    pagina.Documentos.Add(new DocumentoEmergenciaFila
                    {
                        DocumentoId = r.GetInt32(0),
                        NombreArchivo = r.GetString(1),
                        TipoContenido = r.GetString(2),
                        TamanoBytes = r.GetInt64(3),
                        FechaRegistro = r.GetDateTime(4),
                        Activo = r.GetBoolean(5),
                        MotivoDesactivacion = r.IsDBNull(6) ? null : r.GetString(6)
                    });
            }
            await AuditarAsync(conexion, tx, usuarioId, "CONSULTAR_DOCUMENTOS_EMERGENCIA", citaId,
                null, new { Consulta = true }, "EmergenciasController");
            tx.Commit();
            return pagina;
        }

        public async Task AdjuntarDocumentoEmergenciaAsync(int citaId, int usuarioId,
            string nombre, string tipo, byte[] contenido)
        {
            if (string.IsNullOrWhiteSpace(nombre) || nombre.Length > 255 ||
                tipo is not ("application/pdf" or "image/jpeg" or "image/png") ||
                contenido.Length == 0 || contenido.Length > 5242880)
                throw new InvalidOperationException("El documento no cumple los requisitos.");
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            try
            {
                await SqlAuditContext.EstablecerUsuarioAsync(conexion, usuarioId);
                using var tx = conexion.BeginTransaction(IsolationLevel.Serializable);
                var detalle = await LeerValoracionEmergenciaAsync(conexion, tx, citaId, usuarioId)
                    ?? throw new UnauthorizedAccessException();
                if (!detalle.PuedeEditar) throw new InvalidOperationException("La emergencia está cerrada.");
                const string sql = @"INSERT dbo.DocumentosEmergencias
                    (CitaId, UsuarioRegistroId, NombreArchivo, TipoContenido, Contenido)
                    VALUES (@CitaId, @UsuarioId, @Nombre, @Tipo, @Contenido);";
                await using var cmd = new SqlCommand(sql, conexion, tx);
                cmd.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
                cmd.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
                cmd.Parameters.Add("@Nombre", SqlDbType.NVarChar, 255).Value = nombre;
                cmd.Parameters.Add("@Tipo", SqlDbType.NVarChar, 100).Value = tipo;
                cmd.Parameters.Add("@Contenido", SqlDbType.VarBinary, -1).Value = contenido;
                await cmd.ExecuteNonQueryAsync();
                // El trigger registra la auditoría del documento.
                tx.Commit();
            }
            finally { await LimpiarContextoDocumentosAsync(conexion); }
        }

        public async Task DesactivarDocumentoEmergenciaAsync(int citaId, int documentoId, int usuarioId, string motivo)
        {
            if (documentoId <= 0 || string.IsNullOrWhiteSpace(motivo) || motivo.Length > 500)
                throw new InvalidOperationException("Indique un motivo válido de hasta 500 caracteres.");
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            try
            {
                await SqlAuditContext.EstablecerUsuarioAsync(conexion, usuarioId);
                using var tx = conexion.BeginTransaction(IsolationLevel.Serializable);
                var detalle = await LeerValoracionEmergenciaAsync(conexion, tx, citaId, usuarioId)
                    ?? throw new UnauthorizedAccessException();
                if (!detalle.PuedeEditar) throw new InvalidOperationException("La emergencia está cerrada.");
                const string sql = @"DECLARE @Ids TABLE (DocumentoId INT);
                    UPDATE dbo.DocumentosEmergencias SET Activo = 0, MotivoDesactivacion = @Motivo
                    OUTPUT INSERTED.DocumentoId INTO @Ids
                    WHERE DocumentoId = @DocumentoId AND CitaId = @CitaId AND Activo = 1;
                    SELECT COUNT(*) FROM @Ids;";
                await using var cmd = new SqlCommand(sql, conexion, tx);
                cmd.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
                cmd.Parameters.Add("@DocumentoId", SqlDbType.Int).Value = documentoId;
                cmd.Parameters.Add("@Motivo", SqlDbType.NVarChar, 500).Value = motivo.Trim();
                if (Convert.ToInt32(await cmd.ExecuteScalarAsync()) != 1)
                    throw new InvalidOperationException("El documento no está disponible para desactivación.");
                tx.Commit();
            }
            finally { await LimpiarContextoDocumentosAsync(conexion); }
        }

        private static async Task LimpiarContextoDocumentosAsync(SqlConnection conexion)
        {
            try { await SqlAuditContext.LimpiarUsuarioAsync(conexion); }
            catch { SqlConnection.ClearPool(conexion); }
        }

        public async Task<ArchivoEmergenciaDescarga?> DescargarDocumentoEmergenciaAsync(int citaId, int documentoId, int usuarioId)
        {
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var tx = conexion.BeginTransaction(IsolationLevel.Serializable);
            if (await LeerValoracionEmergenciaAsync(conexion, tx, citaId, usuarioId) is null) return null;
            ArchivoEmergenciaDescarga? archivo = null;
            const string sql = @"SELECT NombreArchivo, TipoContenido, Contenido
                FROM dbo.DocumentosEmergencias WHERE CitaId = @CitaId AND DocumentoId = @DocumentoId AND Activo = 1;";
            await using (var cmd = new SqlCommand(sql, conexion, tx))
            {
                cmd.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
                cmd.Parameters.Add("@DocumentoId", SqlDbType.Int).Value = documentoId;
                await using var r = await cmd.ExecuteReaderAsync();
                if (await r.ReadAsync()) archivo = new ArchivoEmergenciaDescarga
                { Nombre = r.GetString(0), Tipo = r.GetString(1), Contenido = (byte[])r.GetValue(2) };
            }
            if (archivo is not null)
                await AuditarAsync(conexion, tx, usuarioId, "DESCARGAR_DOCUMENTO_EMERGENCIA", citaId,
                    null, new { DocumentoId = documentoId }, "EmergenciasController");
            tx.Commit();
            return archivo;
        }

        public async Task<HojaEmergenciaViewModel?> ObtenerHojaEmergenciaAsync(int citaId, int usuarioId)
        {
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var tx = conexion.BeginTransaction(IsolationLevel.Serializable);
            var detalle = await LeerValoracionEmergenciaAsync(conexion, tx, citaId, usuarioId);
            if (detalle is null) return null;
            var hoja = new HojaEmergenciaViewModel { Emergencia = detalle, FechaEmision = DateTime.Now };
            const string sql = @"SELECT Diagnostico, Observaciones, HoraLlegada, HoraInicioAtencion, HoraFinAtencion
                FROM dbo.Citas WHERE CitaId = @CitaId;";
            await using (var cmd = new SqlCommand(sql, conexion, tx))
            {
                cmd.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;
                await using var r = await cmd.ExecuteReaderAsync();
                if (!await r.ReadAsync()) return null;
                hoja.Diagnostico = r.IsDBNull(0) ? null : r.GetString(0);
                hoja.Observaciones = r.IsDBNull(1) ? null : r.GetString(1);
                hoja.HoraLlegada = r.IsDBNull(2) ? null : r.GetDateTime(2);
                hoja.HoraInicio = r.IsDBNull(3) ? null : r.GetDateTime(3);
                hoja.HoraFin = r.IsDBNull(4) ? null : r.GetDateTime(4);
            }
            await AuditarAsync(conexion, tx, usuarioId, "CONSULTAR_HOJA_EMERGENCIA", citaId,
                null, new { Consulta = true }, "EmergenciasController");
            tx.Commit();
            return hoja;
        }

        public async Task<ValoracionEmergenciaDetalle?> ObtenerValoracionEmergenciaAsync(int citaId, int usuarioId)
        {
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);
            var detalle = await LeerValoracionEmergenciaAsync(conexion, transaccion, citaId, usuarioId);
            if (detalle is not null)
                await AuditarAsync(conexion, transaccion, usuarioId, "CONSULTAR_VALORACION_EMERGENCIA", citaId,
                    null, new { Consulta = true }, "EmergenciasController");
            transaccion.Commit();
            return detalle;
        }

        public async Task<int> GuardarValoracionEmergenciaAsync(ValoracionEmergenciaForm formulario, int usuarioId)
        {
            if (formulario.CitaId <= 0 || usuarioId <= 0 || formulario.Triaje is not
                ("Rojo" or "Naranja" or "Amarillo" or "Verde" or "Azul"))
                throw new InvalidOperationException("Seleccione una clasificación válida.");
            string? diagnostico = string.IsNullOrWhiteSpace(formulario.DiagnosticoPreliminar)
                ? null : formulario.DiagnosticoPreliminar.Trim();
            string? tratamiento = string.IsNullOrWhiteSpace(formulario.TratamientoEmergencia)
                ? null : formulario.TratamientoEmergencia.Trim();
            if ((diagnostico?.Length ?? 0) > 500 || (tratamiento?.Length ?? 0) > 1000)
                throw new InvalidOperationException("La información clínica supera la longitud permitida.");
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);
            try
            {
                var actual = await LeerValoracionEmergenciaAsync(conexion, transaccion, formulario.CitaId, usuarioId)
                    ?? throw new UnauthorizedAccessException();
                if (!actual.PuedeEditar)
                    throw new InvalidOperationException("La emergencia ya no permite valoración.");
                if (!string.Equals(actual.Formulario.Version, formulario.Version, StringComparison.Ordinal))
                    throw new InvalidOperationException("La valoración cambió. Revise los datos actuales antes de guardar.");
                var anterior = actual.Formulario;
                bool cambiaTriaje = anterior.Triaje != formulario.Triaje;
                bool cambiaDiagnostico = anterior.DiagnosticoPreliminar != diagnostico;
                bool cambiaTratamiento = anterior.TratamientoEmergencia != tratamiento;
                if (!cambiaTriaje && !cambiaDiagnostico && !cambiaTratamiento)
                {
                    transaccion.Commit();
                    return 0;
                }
                const string sql = @"
                    DECLARE @Ids TABLE (CitaId INT);
                    UPDATE dbo.Citas SET Triaje = @Triaje,
                        DiagnosticoPreliminar = @Diagnostico, TratamientoEmergencia = @Tratamiento
                    OUTPUT INSERTED.CitaId INTO @Ids
                    WHERE CitaId = @CitaId AND TipoCita = N'Emergencia'
                        AND Estado IN (N'Programada', N'EnEspera', N'EnAtencion');
                    SELECT COUNT(*) FROM @Ids;";
                await using (var comando = new SqlCommand(sql, conexion, transaccion))
                {
                    comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = formulario.CitaId;
                    comando.Parameters.Add("@Triaje", SqlDbType.NVarChar, 10).Value = formulario.Triaje;
                    comando.Parameters.Add("@Diagnostico", SqlDbType.NVarChar, 500).Value = (object?)diagnostico ?? DBNull.Value;
                    comando.Parameters.Add("@Tratamiento", SqlDbType.NVarChar, 1000).Value = (object?)tratamiento ?? DBNull.Value;
                    if (Convert.ToInt32(await comando.ExecuteScalarAsync()) != 1)
                        throw new InvalidOperationException("No fue posible actualizar la valoración.");
                }
                // Registrar los cambios sin copiar texto clínico sensible a la bitácora.
                await AuditarAsync(conexion, transaccion, usuarioId, "VALORAR_EMERGENCIA", formulario.CitaId,
                    new { Triaje = anterior.Triaje },
                    new
                    {
                        formulario.Triaje,
                        DiagnosticoModificado = cambiaDiagnostico,
                        TratamientoModificado = cambiaTratamiento
                    }, "EmergenciasController");
                int alertas = 0;
                if (cambiaTriaje && formulario.Triaje == "Rojo")
                {
                    // No enviar información clínica a clientes. Una alerta por destinatario.
                    const string sqlAlerta = @"
                        DECLARE @Ids TABLE (NotificacionId BIGINT);
                        INSERT INTO dbo.BitacoraNotificaciones
                            (PacienteId, CitaId, Mensaje, EstadoEnvio, UsuarioDestinoId)
                        OUTPUT INSERTED.NotificacionId INTO @Ids
                        SELECT @PacienteId, @CitaId, @Mensaje, N'Pendiente', u.UsuarioId
                        FROM dbo.Usuarios u
                        WHERE u.Activo = 1 AND EXISTS (
                            SELECT 1 FROM dbo.UsuarioRol ur
                            JOIN dbo.Roles r ON r.RolId = ur.RolId
                            WHERE ur.UsuarioId = u.UsuarioId AND r.Activo = 1
                            AND (r.Nombre_del_Rol = N'Administrador'
                              OR (r.Nombre_del_Rol = N'Medico' AND u.EmpleadoId = @EmpleadoId
                                AND EXISTS (SELECT 1 FROM dbo.Empleados e
                                    WHERE e.EmpleadoId = u.EmpleadoId AND e.Activo = 1 AND e.EsMedico = 1))));
                        SELECT COUNT(*) FROM @Ids;";
                    await using var comando = new SqlCommand(sqlAlerta, conexion, transaccion);
                    comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = actual.PacienteId;
                    comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = formulario.CitaId;
                    comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = actual.EmpleadoId;
                    comando.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value =
                        $"ALERTA: emergencia #{formulario.CitaId} clasificada con triaje rojo. Requiere valoración prioritaria inmediata.";
                    alertas = Convert.ToInt32(await comando.ExecuteScalarAsync());
                }
                transaccion.Commit();
                return alertas;
            }
            catch
            {
                if (transaccion.Connection is not null)
                {
                    try { transaccion.Rollback(); } catch (InvalidOperationException) { }
                }
                throw;
            }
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

        public async Task<int> RegistrarAsync(
     CitaRegistroViewModel cita,
     int usuarioId,
     int? citaOrigenId = null)
        {
            DateTime inicio = cita.FechaHora!.Value;

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            using var transaccion =
                conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                // 1. Conservar los bloqueos existentes.

                await BloquearAsync(
                    conexion, transaccion,
                    $"Hospinomenal.Citas.Paciente.{cita.PacienteId}",
                    "Exclusive");

                await BloquearAsync(
                    conexion, transaccion,
                    $"Hospinomenal.Citas.Medico.{cita.EmpleadoId}",
                    "Exclusive");

                await BloquearAsync(
                    conexion, transaccion,
                    $"Hospinomenal.Disponibilidad.{cita.EmpleadoId}.{DiaSemana(inicio)}",
                    "Shared");

                // 2. Validar paciente activo.

                const string sqlPaciente = @"
            SELECT CONCAT(Nombre, N' ', Apellidos)
            FROM dbo.Pacientes
            WHERE PacienteId = @PacienteId
              AND Activo = 1;";

                string paciente;

                await using (var comando = new SqlCommand(
                    sqlPaciente, conexion, transaccion))
                {
                    comando.Parameters.Add(
                        "@PacienteId", SqlDbType.Int).Value =
                        cita.PacienteId;

                    paciente = await comando.ExecuteScalarAsync() as string
                        ?? throw new InvalidOperationException(
                            "El paciente no existe o está inactivo.");
                }

                // 3. Validar médico.

                var medico = await ObtenerMedicoAsync(
                    conexion, transaccion, cita.EmpleadoId);

                string tipoCita = cita.TipoCita;
                string motivo;

                // 4. Validaciones adicionales para seguimientos.

                if (citaOrigenId.HasValue)
                {
                    if (citaOrigenId.Value <= 0)
                        throw new InvalidOperationException(
                            "La cita de origen no es válida.");

                    const string sqlValidarSeguimiento = @"
    SELECT CASE

        WHEN NOT EXISTS
        (
            SELECT 1
            FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
            WHERE CitaId = @CitaOrigenId
        )
        THEN N'La cita de origen no existe.'

        WHEN NOT EXISTS
        (
            SELECT 1
            FROM dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN dbo.Empleados AS e
                ON e.EmpleadoId = c.EmpleadoId
            INNER JOIN dbo.Usuarios AS u
                ON u.UsuarioId = @UsuarioId
            INNER JOIN dbo.UsuarioRol AS ur
                ON ur.UsuarioId = u.UsuarioId
            INNER JOIN dbo.Roles AS r
                ON r.RolId = ur.RolId
            WHERE c.CitaId = @CitaOrigenId
              AND u.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1
              AND r.Activo = 1
              AND
              (
                  r.Nombre_del_Rol = N'Administrador'
                  OR
                  (
                      r.Nombre_del_Rol = N'Medico'
                      AND u.EmpleadoId = c.EmpleadoId
                  )
              )
        )
        THEN N'No está autorizado para programar este seguimiento.'

        WHEN NOT EXISTS
        (
            SELECT 1
            FROM dbo.Citas
            WHERE CitaId = @CitaOrigenId
              AND PacienteId = @PacienteId
        )
        THEN N'El seguimiento debe pertenecer al mismo paciente.'

        WHEN NOT EXISTS
        (
            SELECT 1
            FROM dbo.Citas
            WHERE CitaId = @CitaOrigenId
              AND EmpleadoId = @EmpleadoId
        )
        THEN N'El seguimiento debe asignarse al médico responsable.'

        WHEN NOT EXISTS
        (
            SELECT 1
            FROM dbo.Citas
            WHERE CitaId = @CitaOrigenId
              AND Estado = N'Atendida'
              AND HoraFinAtencion IS NOT NULL
        )
        THEN N'La cita original debe estar finalizada.'

        WHEN NOT EXISTS
        (
            SELECT 1
            FROM dbo.Citas
            WHERE CitaId = @CitaOrigenId
              AND RequiereControl = 1
              AND FechaControlSugerida IS NOT NULL
        )
        THEN N'La cita original no requiere seguimiento.'

        WHEN @FechaHora <= SYSDATETIME()
        THEN N'La fecha del seguimiento debe ser futura.'

        WHEN EXISTS
        (
            SELECT 1
            FROM dbo.Citas
            WHERE CitaId = @CitaOrigenId
              AND
              (
                  @FechaHora <= Fecha_Hora
                  OR @FechaHora <= HoraFinAtencion
                  OR CONVERT(DATE, @FechaHora)
                      < FechaControlSugerida
              )
        )
        THEN N'La fecha no cumple con el control médico indicado.'

        WHEN EXISTS
        (
            SELECT 1
            FROM dbo.SeguimientosCitas AS s
                WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN dbo.Citas AS c
                WITH (UPDLOCK, HOLDLOCK)
                ON c.CitaId = s.CitaSeguimientoId
            WHERE s.CitaOrigenId = @CitaOrigenId
              AND c.Estado IN
              (
                  N'Programada',
                  N'EnEspera',
                  N'EnAtencion'
              )
        )
        THEN N'La cita ya tiene un seguimiento activo.'

        ELSE NULL
    END;";

                    await using var comando = new SqlCommand(
                        sqlValidarSeguimiento,
                        conexion,
                        transaccion);

                    comando.Parameters.Add(
                        "@CitaOrigenId", SqlDbType.Int).Value =
                        citaOrigenId.Value;

                    comando.Parameters.Add(
                        "@PacienteId", SqlDbType.Int).Value =
                        cita.PacienteId;

                    comando.Parameters.Add(
                        "@EmpleadoId", SqlDbType.Int).Value =
                        cita.EmpleadoId;

                    comando.Parameters.Add(
                        "@UsuarioId", SqlDbType.Int).Value =
                        usuarioId;

                    comando.Parameters.Add(
                        "@FechaHora", SqlDbType.DateTime2).Value =
                        inicio;

                    var error = await comando.ExecuteScalarAsync();

                    if (error is string mensaje)
                        throw new InvalidOperationException(mensaje);

                    // El seguimiento se registra como revisión.
                    tipoCita = "Revision";
                    motivo = "Control médico de seguimiento";
                }
                else
                {
                    // Conservar el comportamiento de las citas normales.
                    motivo = cita.Motivo.Trim();
                }

                // 5. Reutilizar validaciones de disponibilidad.

                await ValidarEspacioAsync(
                    conexion,
                    transaccion,
                    cita.PacienteId,
                    cita.EmpleadoId,
                    medico.Duracion,
                    inicio,
                    null);

                // 6. Registrar nueva cita.

                const string sqlInsertar = @"
            DECLARE @Ids TABLE (CitaId INT NOT NULL);

            INSERT INTO dbo.Citas
            (
                PacienteId,
                EmpleadoId,
                UsuarioRegistroId,
                Fecha_Hora,
                TipoCita,
                Motivo
            )
            OUTPUT INSERTED.CitaId INTO @Ids (CitaId)
            SELECT @PacienteId, @EmpleadoId, @UsuarioId, @FechaHora, @TipoCita, @Motivo
            WHERE @FechaHora > SYSDATETIME();

            SELECT CitaId FROM @Ids;";

                int citaId;

                await using (var comando = new SqlCommand(
                    sqlInsertar, conexion, transaccion))
                {
                    comando.Parameters.Add(
                        "@PacienteId", SqlDbType.Int).Value =
                        cita.PacienteId;

                    comando.Parameters.Add(
                        "@EmpleadoId", SqlDbType.Int).Value =
                        cita.EmpleadoId;

                    comando.Parameters.Add(
                        "@UsuarioId", SqlDbType.Int).Value =
                        usuarioId;

                    comando.Parameters.Add(
                        "@FechaHora", SqlDbType.DateTime2).Value =
                        inicio;

                    comando.Parameters.Add(
                        "@TipoCita", SqlDbType.NVarChar, 20).Value =
                        tipoCita;

                    comando.Parameters.Add(
                        "@Motivo", SqlDbType.NVarChar, 300).Value =
                        motivo;

                    var idInsertado = await comando.ExecuteScalarAsync();
                    if (idInsertado is null || idInsertado is DBNull)
                        throw new InvalidOperationException("La hora seleccionada ya pasó según el reloj de la base de datos. Actualice las horas disponibles.");
                    citaId = Convert.ToInt32(idInsertado);
                }

                // 7. Conservar auditoría existente de citas.

                await AuditarAsync(
                    conexion,
                    transaccion,
                    usuarioId,
                    "INSERT",
                    citaId,
                    null,
                    new
                    {
                        PacienteId = cita.PacienteId,
                        EmpleadoId = cita.EmpleadoId,
                        Fecha_Hora = inicio.ToString("yyyy-MM-dd HH:mm"),
                        TipoCita = tipoCita,
                        Motivo = motivo
                    });

                // 8. Vincular seguimiento y generar auditoría.

                if (citaOrigenId.HasValue)
                {
                    const string sqlSeguimiento = @"
                DECLARE @SeguimientoId INT;

                INSERT INTO dbo.SeguimientosCitas
                (
                    CitaOrigenId,
                    CitaSeguimientoId
                )
                VALUES
                (
                    @CitaOrigenId,
                    @CitaSeguimientoId
                );

                SET @SeguimientoId =
                    CONVERT(INT, SCOPE_IDENTITY());

                INSERT INTO dbo.BitacoraAuditoria
                (
                    UsuarioId,
                    Accion,
                    Tabla_Modificada,
                    RegistroId,
                    VAnteriores,
                    VNuevos,
                    Objeto
                )
                VALUES
                (
                    @UsuarioId,
                    N'PROGRAMAR_SEGUIMIENTO',
                    N'SeguimientosCitas',
                    CONVERT(NVARCHAR(100), @SeguimientoId),
                    NULL,
                    CONCAT(
                        N'CitaOrigenId=', @CitaOrigenId,
                        N'; CitaSeguimientoId=', @CitaSeguimientoId
                    ),
                    N'CitaRepository.RegistrarAsync'
                );";

                    await using var comando = new SqlCommand(
                        sqlSeguimiento,
                        conexion,
                        transaccion);

                    comando.Parameters.Add(
                        "@CitaOrigenId", SqlDbType.Int).Value =
                        citaOrigenId.Value;

                    comando.Parameters.Add(
                        "@CitaSeguimientoId", SqlDbType.Int).Value =
                        citaId;

                    comando.Parameters.Add(
                        "@UsuarioId", SqlDbType.Int).Value =
                        usuarioId;

                    await comando.ExecuteNonQueryAsync();
                }

                // 9. Reutilizar notificaciones existentes.

                var aviso = new DatosAviso(
                    citaId,
                    cita.PacienteId,
                    paciente,
                    cita.EmpleadoId,
                    medico.Nombre,
                    inicio,
                    cita.EmpleadoId,
                    medico.Nombre,
                    inicio,
                    null,
                    citaOrigenId);

                await NotificarAsync(
                    conexion,
                    transaccion,
                    citaOrigenId.HasValue ? TipoAviso.Seguimiento : TipoAviso.Registro,
                    aviso,
                    usuarioId,
                    usuarioId);

                // 10. Confirmar todas las operaciones.

                transaccion.Commit();

                return citaId;
            }
            catch (Exception ex)
            {
                if (transaccion.Connection is not null)
                {
                    try
                    {
                        transaccion.Rollback();
                    }
                    catch (InvalidOperationException)
                    {
                        // La transacción pudo haber sido revertida por SQL Server.
                    }
                }

                throw TraducirError(ex);
            }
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

                await NotificarAsync(conexion, transaccion, TipoAviso.Cancelacion, aviso, usuarioId, actual.UsuarioRegistroId);

                transaccion.Commit();
            }
            catch (Exception ex)
            {
                transaccion.Rollback();
                throw TraducirError(ex);
            }
        }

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

        // =============================================
        // CONSULTAR HORARIOS PARA EMERGENCIAS
        // =============================================

        public async Task<DisponibilidadEmergenciaViewModel>
            ObtenerHorasEmergenciaAsync(
                int empleadoId,
                DateTime dia,
                int pacienteId)
        {
            var resultado =
                new DisponibilidadEmergenciaViewModel();

            // 1. Validar los parámetros recibidos.

            dia = dia.Date;

            if (empleadoId <= 0 || pacienteId <= 0)
            {
                resultado.Mensaje =
                    "Seleccione un paciente y un médico válidos.";

                return resultado;
            }

            if (dia < DateTime.Today ||
                dia > DateTime.Today.AddDays(365))
            {
                resultado.Mensaje =
                    "Seleccione una fecha válida.";

                return resultado;
            }

            await using var conexion =
                new SqlConnection(_connectionString);


            await conexion.OpenAsync();

            // 2. Comprobar que el paciente esté activo.

            const string sqlPaciente = @"
                SELECT COUNT(*)
                FROM dbo.Pacientes
                WHERE PacienteId = @PacienteId
                  AND Activo = 1;";

            await using (var comando =
                new SqlCommand(sqlPaciente, conexion))
            {
                comando.Parameters.Add(
                    "@PacienteId",
                    SqlDbType.Int).Value = pacienteId;

                if (Convert.ToInt32(
                    await comando.ExecuteScalarAsync()) == 0)
                {
                    resultado.Mensaje =
                        "El paciente no existe o está inactivo.";

                    return resultado;
                }
            }

            // 3. Validar el médico seleccionado.

            (string Nombre, int Duracion) medico;

            try
            {
                medico = await ObtenerMedicoAsync(
                    conexion,
                    null,
                    empleadoId);
            }
            catch (InvalidOperationException)
            {
                resultado.Mensaje =
                    "El médico no está disponible para citas.";

                return resultado;
            }

            // 4. Reutilizar los horarios médicos existentes.

            var franjas = await ObtenerFranjasAsync(
                conexion,
                null,
                empleadoId,
                DiaSemana(dia),
                dia,
                medico.Duracion);

            if (franjas.Count == 0)
            {
                resultado.Mensaje =
                    "El médico no tiene horario registrado ese día.";

                return resultado;
            }

            // 5. Consultar las citas activas del médico
            //    y del paciente seleccionado.

            const string sqlCitas = @"
                SELECT
                    c.PacienteId,
                    c.EmpleadoId,
                    c.Fecha_Hora,
                    ISNULL(NULLIF(e.DuracionCitaMin, 0), 1440),
                    c.TipoCita,
                    c.Estado,
                    c.HoraLlegada
                FROM dbo.Citas c
                INNER JOIN dbo.Empleados e
                    ON e.EmpleadoId = c.EmpleadoId
                WHERE
                    (
                        c.EmpleadoId = @EmpleadoId
                        OR c.PacienteId = @PacienteId
                    )
                    AND c.Estado IN
                    (
                        N'Programada',
                        N'EnEspera',
                        N'EnAtencion'
                    )
                    AND c.Fecha_Hora >= DATEADD(DAY, -1, @Dia)
                    AND c.Fecha_Hora < DATEADD(DAY, 2, @Dia);";

            var citas = new List<(
                int PacienteId,
                int EmpleadoId,
                DateTime Inicio,
                DateTime Fin,
                string TipoCita,
                string Estado,
                bool TieneLlegada)>();

            await using (var comando =
                new SqlCommand(sqlCitas, conexion))
            {
                comando.Parameters.Add(
                    "@EmpleadoId",
                    SqlDbType.Int).Value = empleadoId;

                comando.Parameters.Add(
                    "@PacienteId",
                    SqlDbType.Int).Value = pacienteId;

                comando.Parameters.Add(
                    "@Dia",
                    SqlDbType.DateTime2).Value = dia;

                await using var lector =
                    await comando.ExecuteReaderAsync();

                while (await lector.ReadAsync())
                {
                    DateTime inicio =
                        lector.GetDateTime(2);

                    int duracion =
                        Convert.ToInt32(lector.GetValue(3));

                    citas.Add((
                        lector.GetInt32(0),
                        lector.GetInt32(1),
                        inicio,
                        inicio.AddMinutes(duracion),
                        lector.GetString(4),
                        lector.GetString(5),
                        !lector.IsDBNull(6)
                    ));
                }
            }

            // 6. Clasificar cada horario.

            DateTime ahora = DateTime.Now;

            foreach (DateTime inicio in franjas)
            {
                // No mostrar horarios pasados.

                if (inicio <= ahora)
                    continue;

                DateTime fin =
                    inicio.AddMinutes(medico.Duracion);

                var opcion = new HoraEmergenciaOpcion
                {
                    Hora = inicio.ToString("HH:mm"),
                    Estado = "Libre",
                    Mensaje = "Horario disponible."
                };

                // Comprobar conflictos del paciente.

                bool conflictoPaciente = citas.Any(c =>
                    c.PacienteId == pacienteId &&
                    c.Inicio < fin &&
                    c.Fin > inicio);

                if (conflictoPaciente)
                {
                    opcion.Estado = "Bloqueada";

                    opcion.Mensaje =
                        "El paciente ya tiene una cita activa en ese horario.";

                    resultado.Horas.Add(opcion);

                    continue;
                }

                // Consultar citas que ocupan al médico.

                var conflictosMedico = citas
                    .Where(c =>
                        c.EmpleadoId == empleadoId &&
                        c.Inicio < fin &&
                        c.Fin > inicio)
                    .ToList();

                // Si existen citas ocupando el horario,
                // comprobar si pueden ser desplazadas.

                if (conflictosMedico.Count > 0)
                {
                    bool existeBloqueo = conflictosMedico.Any(c =>
                        c.Estado != "Programada" ||
                        c.TieneLlegada ||
                        c.Inicio <= ahora ||
                        (c.TipoCita != "Consulta" &&
                         c.TipoCita != "Revision"));

                    if (existeBloqueo)
                    {
                        opcion.Estado = "Bloqueada";

                        opcion.Mensaje =
                            "El horario contiene una cita que no puede desplazarse.";
                    }
                    else
                    {
                        opcion.Estado =
                            "RequiereReagendamiento";

                        opcion.Mensaje =
                            $"Requiere reagendar {conflictosMedico.Count} cita(s).";
                    }
                }

                resultado.Horas.Add(opcion);
            }

            // 7. Informar si existen horarios seleccionables.

            if (resultado.Horas.Count == 0)
            {
                resultado.Mensaje =
                    "No quedan horarios futuros para ese médico en la fecha seleccionada.";
            }
            else if (!resultado.Horas.Any(h =>
                h.PuedeSeleccionar))
            {
                resultado.Mensaje =
                    "Todos los horarios se encuentran bloqueados.";
            }

            return resultado;
        }

        // =============================================
        // CONSULTAR CONFLICTOS DE UNA EMERGENCIA
        // =============================================

        public async Task<EmergenciaConflictosResultado>
    ConsultarConflictosEmergenciaAsync(
        int pacienteId,
        int empleadoId,
        DateTime inicio)
        {
            await using var conexion =
                new SqlConnection(_connectionString);

            await conexion.OpenAsync();

            var resultado =
                await ConsultarConflictosEmergenciaInternoAsync(
                    conexion,
                    null,
                    pacienteId,
                    empleadoId,
                    inicio);

            if (resultado.PuedeRegistrar)
            {
                resultado.TokenPlan =
                    GenerarTokenPlanEmergencia(
                        pacienteId,
                        empleadoId,
                        inicio,
                        resultado);
            }

            return resultado;
        }

        // =============================================
        // CONSULTA INTERNA COMPATIBLE CON TRANSACCIONES
        // =============================================
        private static string GenerarTokenPlanEmergencia(
    int pacienteId,
    int empleadoId,
    DateTime inicio,
    EmergenciaConflictosResultado resultado)
        {
            var plan = new
            {
                PacienteId = pacienteId,
                EmpleadoId = empleadoId,
                FechaHora = inicio.Ticks,

                CitasAfectadas = resultado.CitasAfectadas
                    .OrderBy(c => c.CitaId)
                    .Select(c => new
                    {
                        c.CitaId,
                        c.PacienteId,
                        c.TipoCita,
                        c.Estado,
                        c.PuedeReagendar,

                        FechaAnterior =
                            c.FechaHoraAnterior.Ticks,

                        FechaNueva =
                            c.FechaHoraNueva?.Ticks
                    })
                    .ToList()
            };

            string contenido =
                JsonSerializer.Serialize(plan);

            byte[] datos =
                System.Text.Encoding.UTF8.GetBytes(
                    contenido);

            byte[] hash =
                System.Security.Cryptography.SHA256
                    .HashData(datos);

            return Convert.ToHexString(hash);
        }

        private async Task<EmergenciaConflictosResultado>
            ConsultarConflictosEmergenciaInternoAsync(
                SqlConnection conexion,
                SqlTransaction? transaccion,
                int pacienteId,
                int empleadoId,
                DateTime inicio)
        {
            var resultado =
                new EmergenciaConflictosResultado();

            // 1. Validar los parámetros.

            DateTime ahora = DateTime.Now;

            if (pacienteId <= 0 || empleadoId <= 0)
            {
                resultado.Mensaje =
                    "Seleccione un paciente y un médico válidos.";

                return resultado;
            }

            if (inicio <= ahora ||
                inicio.Date > ahora.Date.AddDays(365))
            {
                resultado.Mensaje =
                    "Seleccione una fecha y hora válidas.";

                return resultado;
            }

            // 2. Validar paciente activo.

            const string sqlPaciente = @"
                        SELECT COUNT(*)
                        FROM dbo.Pacientes
                        WHERE PacienteId = @PacienteId
                          AND Activo = 1;";

            await using (var comando =
                new SqlCommand(
                    sqlPaciente,
                    conexion,
                    transaccion))
            {
                comando.Parameters.Add(
                    "@PacienteId",
                    SqlDbType.Int).Value = pacienteId;

                if (Convert.ToInt32(
                    await comando.ExecuteScalarAsync()) == 0)
                {
                    resultado.Mensaje =
                        "El paciente no existe o está inactivo.";

                    return resultado;
                }
            }

            // 3. Validar médico activo.

            (string Nombre, int Duracion) medico;

            try
            {
                medico = await ObtenerMedicoAsync(
                    conexion,
                    transaccion,
                    empleadoId);
            }
            catch (InvalidOperationException ex)
            {
                resultado.Mensaje = ex.Message;

                return resultado;
            }

            DateTime fin =
                inicio.AddMinutes(medico.Duracion);

            // 4. Validar el horario seleccionado.

            var franjas = await ObtenerFranjasAsync(
                conexion,
                transaccion,
                empleadoId,
                DiaSemana(inicio),
                inicio.Date,
                medico.Duracion);

            if (!franjas.Contains(inicio))
            {
                resultado.Mensaje =
                    "La hora seleccionada está fuera del horario del médico.";

                return resultado;
            }

            // 5. Comprobar conflictos del paciente.

            var citasPaciente =
                await ObtenerCitasActivasAsync(
                    conexion,
                    transaccion,
                    "c.PacienteId = @Id",
                    pacienteId,
                    inicio.Date,
                    null);

            if (SeCruza(citasPaciente, inicio, fin))
            {
                resultado.Mensaje =
                    "El paciente ya tiene una cita activa en ese horario.";

                return resultado;
            }

            // 6. Consultar las citas afectadas del médico.

            const string sqlConflictos = @"
                        SELECT
                            c.CitaId,
                            c.PacienteId,
                            CONCAT(p.Nombre, N' ', p.Apellidos),
                            c.TipoCita,
                            c.Estado,
                            c.Fecha_Hora,
                            c.HoraLlegada
                        FROM dbo.Citas c
                        INNER JOIN dbo.Pacientes p
                            ON p.PacienteId = c.PacienteId
                        WHERE c.EmpleadoId = @EmpleadoId
                          AND c.Estado IN
                          (
                              N'Programada',
                              N'EnEspera',
                              N'EnAtencion'
                          )
                          AND c.Fecha_Hora < @Fin
                          AND DATEADD(
                              MINUTE,
                              @Duracion,
                              c.Fecha_Hora
                          ) > @Inicio
                        ORDER BY c.Fecha_Hora, c.CitaId;";

            bool existeBloqueo = false;

            await using (var comando =
                new SqlCommand(
                    sqlConflictos,
                    conexion,
                    transaccion))
            {
                comando.Parameters.Add(
                    "@EmpleadoId",
                    SqlDbType.Int).Value = empleadoId;

                comando.Parameters.Add(
                    "@Inicio",
                    SqlDbType.DateTime2).Value = inicio;

                comando.Parameters.Add(
                    "@Fin",
                    SqlDbType.DateTime2).Value = fin;

                comando.Parameters.Add(
                    "@Duracion",
                    SqlDbType.Int).Value = medico.Duracion;

                await using var lector =
                    await comando.ExecuteReaderAsync();

                while (await lector.ReadAsync())
                {
                    var afectada =
                        new EmergenciaCitaAfectada
                        {
                            CitaId = lector.GetInt32(0),

                            PacienteId = lector.GetInt32(1),

                            Paciente = lector.GetString(2),

                            Medico = medico.Nombre,

                            TipoCita = lector.GetString(3),

                            Estado = lector.GetString(4),

                            FechaHoraAnterior =
                                lector.GetDateTime(5),

                            FechaHoraNueva = null,

                            PuedeReagendar = false
                        };

                    bool tieneLlegada =
                        !lector.IsDBNull(6);

                    // 7. Determinar si puede desplazarse.

                    if (afectada.TipoCita == "Emergencia")
                    {
                        afectada.Mensaje =
                            "No se puede desplazar otra emergencia.";

                        existeBloqueo = true;
                    }
                    else if (afectada.Estado != "Programada" ||
                             tieneLlegada)
                    {
                        afectada.Mensaje =
                            "La cita ya tiene un proceso de atención iniciado.";

                        existeBloqueo = true;
                    }
                    else if (afectada.FechaHoraAnterior <= ahora)
                    {
                        afectada.Mensaje =
                            "No se puede reagendar una cita pasada.";

                        existeBloqueo = true;
                    }
                    else if (afectada.TipoCita != "Consulta" &&
                             afectada.TipoCita != "Revision")
                    {
                        afectada.Mensaje =
                            "El tipo de cita no permite reagendamiento.";

                        existeBloqueo = true;
                    }
                    else
                    {
                        afectada.Mensaje =
                            "Pendiente de encontrar un nuevo horario.";
                    }

                    resultado.CitasAfectadas.Add(afectada);
                }
            }

            // 8. Determinar el resultado de la consulta.

            if (existeBloqueo)
            {
                resultado.PuedeRegistrar = false;

                resultado.Mensaje =
                    "Existen citas que no pueden desplazarse.";
            }
            else if (resultado.CitasAfectadas.Count == 0)
            {
                resultado.PuedeRegistrar = true;

                resultado.Mensaje =
                    "El horario está libre y no existen citas afectadas.";
            }
            else
            {
                // 9. Buscar nuevos horarios para
                //    las citas afectadas.

                var horariosReservados =
                    new List<(DateTime Inicio, DateTime Fin)>();

                DateTime fechaLimite =
                    ahora.Date.AddDays(365);

                foreach (var afectada in resultado.CitasAfectadas
                    .OrderBy(c => c.FechaHoraAnterior)
                    .ThenBy(c => c.CitaId))
                {
                    DateTime? horarioEncontrado = null;

                    DateTime finOriginal =
                        afectada.FechaHoraAnterior
                            .AddMinutes(medico.Duracion);

                    DateTime buscarDesde =
                        finOriginal > fin ? finOriginal : fin;

                    // Buscar desde el final de la emergencia
                    // y sin adelantar la cita afectada.

                    for (DateTime dia = buscarDesde.Date;
                         dia <= fechaLimite;
                         dia = dia.AddDays(1))
                    {
                        var franjasDisponibles =
                            await ObtenerFranjasAsync(
                                conexion,
                                transaccion,
                                empleadoId,
                                DiaSemana(dia),
                                dia,
                                medico.Duracion);

                        var candidatas = franjasDisponibles
                            .Where(f =>
                                f >= buscarDesde &&
                                f > ahora)
                            .OrderBy(f => f)
                            .ToList();

                        if (candidatas.Count == 0)
                            continue;

                        // Consultar ocupación del médico.

                        var ocupadasMedico =
                            await ObtenerCitasActivasAsync(
                                conexion,
                                transaccion,
                                "c.EmpleadoId = @Id",
                                empleadoId,
                                dia,
                                null);

                        // Consultar ocupación del paciente
                        // afectado.

                        var ocupadasPaciente =
                            await ObtenerCitasActivasAsync(
                                conexion,
                                transaccion,
                                "c.PacienteId = @Id",
                                afectada.PacienteId,
                                dia,
                                null);

                        foreach (DateTime candidato in candidatas)
                        {
                            DateTime finCandidato =
                                candidato.AddMinutes(
                                    medico.Duracion);

                            // Evitar conflicto con la emergencia.

                            if (candidato < fin &&
                                finCandidato > inicio)
                                continue;

                            // Evitar conflictos con el médico.

                            if (SeCruza(
                                ocupadasMedico,
                                candidato,
                                finCandidato))
                                continue;

                            // Evitar conflictos con el paciente.

                            if (SeCruza(
                                ocupadasPaciente,
                                candidato,
                                finCandidato))
                                continue;

                            // Evitar duplicar horarios sugeridos.

                            if (SeCruza(
                                horariosReservados,
                                candidato,
                                finCandidato))
                                continue;

                            horarioEncontrado = candidato;

                            horariosReservados.Add((
                                candidato,
                                finCandidato));

                            break;
                        }

                        if (horarioEncontrado.HasValue)
                            break;
                    }

                    // 10. Guardar el resultado de la sugerencia.

                    afectada.FechaHoraNueva =
                        horarioEncontrado;

                    afectada.PuedeReagendar =
                        horarioEncontrado.HasValue;

                    afectada.Mensaje =
                        horarioEncontrado.HasValue
                            ? "Reagendamiento posible."
                            : "No se encontró un horario disponible dentro del plazo permitido.";
                }

                // 11. Comprobar que todas las citas
                //     puedan reagendarse.

                resultado.PuedeRegistrar =
                    resultado.CitasAfectadas.All(
                        c => c.PuedeReagendar);

                resultado.Mensaje =
                    resultado.PuedeRegistrar
                        ? $"Es posible reagendar las " +
                          $"{resultado.CitasAfectadas.Count} cita(s) afectada(s)."
                        : "No es posible registrar la emergencia porque existen citas que no pueden reagendarse.";
            }

            return resultado;
        }

        // =============================================
        // REAGENDAR CITA POR EMERGENCIA
        // =============================================
        private static async Task ReagendarCitaPorEmergenciaAsync(
            SqlConnection conexion, SqlTransaction transaccion,
            EmergenciaCitaAfectada afectada, int empleadoId, int duracion)
        {
            if (!afectada.PuedeReagendar || !afectada.FechaHoraNueva.HasValue)
                throw new InvalidOperationException("La cita afectada no tiene un horario válido.");

            DateTime nueva = afectada.FechaHoraNueva.Value;
            if (nueva <= DateTime.Now || nueva <= afectada.FechaHoraAnterior)
                throw new InvalidOperationException("El nuevo horario debe ser posterior al horario original.");

            await ValidarEspacioAsync(conexion, transaccion, afectada.PacienteId,
                empleadoId, duracion, nueva, afectada.CitaId);

            const string sql = @"
                DECLARE @Movidas TABLE (CitaId INT NOT NULL);
                UPDATE dbo.Citas
                SET Fecha_Hora = @FechaNueva
                OUTPUT INSERTED.CitaId INTO @Movidas (CitaId)
                WHERE CitaId = @CitaId
                  AND PacienteId = @PacienteId
                  AND EmpleadoId = @EmpleadoId
                  AND Fecha_Hora = @FechaAnterior
                  AND Fecha_Hora > SYSDATETIME()
                  AND @FechaNueva > SYSDATETIME()
                  AND Estado = N'Programada'
                  AND TipoCita = @TipoCita
                  AND TipoCita IN (N'Consulta', N'Revision')
                  AND HoraLlegada IS NULL
                  AND HoraInicioAtencion IS NULL
                  AND HoraFinAtencion IS NULL;
                SELECT COUNT(*) FROM @Movidas;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = afectada.CitaId;
            comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = afectada.PacienteId;
            comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = empleadoId;
            comando.Parameters.Add("@FechaAnterior", SqlDbType.DateTime2).Value = afectada.FechaHoraAnterior;
            comando.Parameters.Add("@FechaNueva", SqlDbType.DateTime2).Value = nueva;
            comando.Parameters.Add("@TipoCita", SqlDbType.NVarChar, 20).Value = afectada.TipoCita;

            int registros = Convert.ToInt32(await comando.ExecuteScalarAsync());
            if (registros != 1)
                throw new InvalidOperationException(
                    $"No fue posible reagendar la cita #{afectada.CitaId}. " +
                    "La información de la cita pudo haber cambiado.");
        }

        // =============================================
        // INSERTAR CITA PRIORITARIA DE EMERGENCIA
        // =============================================
        private static async Task<int> InsertarEmergenciaAsync(
            SqlConnection conexion, SqlTransaction transaccion,
            int pacienteId, int empleadoId, int usuarioId,
            DateTime inicio, int duracion, string motivo)
        {
            if (pacienteId <= 0 || empleadoId <= 0 || usuarioId <= 0 || duracion <= 0)
                throw new InvalidOperationException("Los datos de la emergencia no son válidos.");

            motivo = motivo?.Trim() ?? string.Empty;
            if (motivo.Length < 5 || motivo.Length > 300)
                throw new InvalidOperationException("El motivo debe tener entre 5 y 300 caracteres.");

            if (inicio <= DateTime.Now || inicio.Date > DateTime.Today.AddDays(365))
                throw new InvalidOperationException("La fecha y hora de la emergencia no son válidas.");

            await ValidarEspacioAsync(conexion, transaccion, pacienteId,
                empleadoId, duracion, inicio, null);

            const string sql = @"
                DECLARE @Ids TABLE (CitaId INT NOT NULL);
                INSERT INTO dbo.Citas
                (PacienteId, EmpleadoId, UsuarioRegistroId, Fecha_Hora, TipoCita, Estado, Motivo)
                OUTPUT INSERTED.CitaId INTO @Ids (CitaId)
                SELECT @PacienteId, @EmpleadoId, @UsuarioId, @FechaHora,
                       N'Emergencia', N'Programada', @Motivo
                WHERE @FechaHora > SYSDATETIME();
                SELECT CitaId FROM @Ids;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = pacienteId;
            comando.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = empleadoId;
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            comando.Parameters.Add("@FechaHora", SqlDbType.DateTime2).Value = inicio;
            comando.Parameters.Add("@Motivo", SqlDbType.NVarChar, 300).Value = motivo;

            var valor = await comando.ExecuteScalarAsync();
            if (valor is null || valor is DBNull)
                throw new InvalidOperationException("No fue posible registrar la emergencia.");

            int citaId = Convert.ToInt32(valor);
            if (citaId <= 0)
                throw new InvalidOperationException("No se obtuvo el identificador de la emergencia.");

            return citaId;
        }

        // =============================================
        // REGISTRAR HISTORIAL DE REAGENDAMIENTO POR EMERGENCIA
        // =============================================
        private static async Task RegistrarHistorialEmergenciaAsync(
            SqlConnection conexion, SqlTransaction transaccion,
            EmergenciaCitaAfectada afectada, int citaEmergenciaId, int usuarioId)
        {
            if (afectada.CitaId <= 0 || citaEmergenciaId <= 0 || usuarioId <= 0 ||
                afectada.CitaId == citaEmergenciaId || !afectada.PuedeReagendar ||
                !afectada.FechaHoraNueva.HasValue)
                throw new InvalidOperationException("Los datos del reagendamiento no son válidos.");

            if (afectada.FechaHoraNueva.Value <= afectada.FechaHoraAnterior)
                throw new InvalidOperationException("El nuevo horario debe ser posterior al original.");

            string motivo = $"Reagendamiento por cita prioritaria de emergencia #{citaEmergenciaId}.";
            const string sql = @"
                INSERT INTO dbo.ReagendamientosCitas
                (CitaId, CitaPrioritariaId, FechaHoraAnterior, FechaHoraNueva, Motivo, UsuarioId)
                VALUES
                (@CitaId, @CitaPrioritariaId, @FechaHoraAnterior, @FechaHoraNueva, @Motivo, @UsuarioId);";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = afectada.CitaId;
            comando.Parameters.Add("@CitaPrioritariaId", SqlDbType.Int).Value = citaEmergenciaId;
            comando.Parameters.Add("@FechaHoraAnterior", SqlDbType.DateTime2).Value = afectada.FechaHoraAnterior;
            comando.Parameters.Add("@FechaHoraNueva", SqlDbType.DateTime2).Value = afectada.FechaHoraNueva.Value;
            comando.Parameters.Add("@Motivo", SqlDbType.NVarChar, 250).Value = motivo;
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            await comando.ExecuteNonQueryAsync();
        }

        // =============================================
        // REGISTRO DEFINITIVO DE EMERGENCIAS
        // =============================================
        public async Task<EmergenciaRegistroResultado> RegistrarEmergenciaAsync(
            EmergenciaRegistroViewModel emergencia, int usuarioId)
        {
            // 1. Validar los datos recibidos.
            if (emergencia.PacienteId <= 0 || emergencia.EmpleadoId <= 0 ||
                usuarioId <= 0 || !emergencia.FechaHora.HasValue)
                throw new InvalidOperationException("Los datos de la emergencia no son válidos.");

            DateTime inicio = emergencia.FechaHora.Value;
            string motivo = emergencia.Motivo?.Trim() ?? string.Empty;
            if (motivo.Length < 5 || motivo.Length > 300)
                throw new InvalidOperationException("El motivo debe tener entre 5 y 300 caracteres.");

            if (inicio <= DateTime.Now || inicio.Date > DateTime.Today.AddDays(365))
                throw new InvalidOperationException("Seleccione una fecha y hora válidas.");

            if (string.IsNullOrWhiteSpace(emergencia.PlanConfirmado))
                throw new InvalidOperationException("Debe consultar los conflictos antes de registrar.");

            // 2. Consultar los conflictos antes de iniciar la transacción.
            var consultaPrevia = await ConsultarConflictosEmergenciaAsync(
                emergencia.PacienteId, emergencia.EmpleadoId, inicio);

            if (!consultaPrevia.PuedeRegistrar)
                throw new InvalidOperationException(consultaPrevia.Mensaje ??
                    "No es posible registrar la emergencia.");

            if (!string.Equals(consultaPrevia.TokenPlan, emergencia.PlanConfirmado,
                    StringComparison.Ordinal))
                throw new InvalidOperationException("La propuesta cambió. Consulte nuevamente los conflictos.");

            // 3. Abrir conexión e iniciar transacción.
            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();
            using var transaccion = conexion.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                // 4. Aplicar bloqueos y revalidar la propuesta confirmada.
                var plan = await RevalidarConflictosEmergenciaAsync(conexion, transaccion,
                    emergencia.PacienteId, emergencia.EmpleadoId, inicio,
                    consultaPrevia, emergencia.PlanConfirmado);

                // 5. Obtener los datos del médico.
                var medico = await ObtenerMedicoAsync(conexion, transaccion, emergencia.EmpleadoId);

                // 6. Obtener los datos del paciente.
                const string sqlPaciente = @"
                    SELECT CONCAT(Nombre, N' ', Apellidos)
                    FROM dbo.Pacientes
                    WHERE PacienteId = @PacienteId AND Activo = 1;";
                string paciente;
                await using (var comando = new SqlCommand(sqlPaciente, conexion, transaccion))
                {
                    comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = emergencia.PacienteId;
                    paciente = await comando.ExecuteScalarAsync() as string
                        ?? throw new InvalidOperationException("El paciente no existe o está inactivo.");
                }

                // 7. Conservar los datos originales de las citas afectadas.
                var originales = new Dictionary<int, CitaResumen>();
                var afectadas = plan.CitasAfectadas.OrderBy(c => c.FechaHoraAnterior)
                    .ThenBy(c => c.CitaId).ToList();

                foreach (var afectada in afectadas)
                {
                    var original = await ObtenerResumenAsync(conexion, transaccion, afectada.CitaId)
                        ?? throw new InvalidOperationException("Una de las citas afectadas ya no existe.");
                    originales.Add(afectada.CitaId, original);

                    // 8. Reagendar la cita afectada.
                    await ReagendarCitaPorEmergenciaAsync(conexion, transaccion, afectada,
                        emergencia.EmpleadoId, medico.Duracion);
                }

                // 9. Insertar la emergencia.
                int citaEmergenciaId = await InsertarEmergenciaAsync(conexion, transaccion,
                    emergencia.PacienteId, emergencia.EmpleadoId, usuarioId,
                    inicio, medico.Duracion, motivo);

                // 10. Registrar auditoría de la emergencia.
                await AuditarAsync(conexion, transaccion, usuarioId, "INSERT", citaEmergenciaId,
                    null, new
                    {
                        PacienteId = emergencia.PacienteId,
                        EmpleadoId = emergencia.EmpleadoId,
                        Fecha_Hora = inicio,
                        TipoCita = "Emergencia",
                        Estado = "Programada",
                        Motivo = motivo
                    }, "EmergenciasController");

                int totalNotificaciones = 0;

                // 11. Registrar historial, auditoría y notificaciones de citas afectadas.
                foreach (var afectada in afectadas)
                {
                    var original = originales[afectada.CitaId];
                    DateTime nueva = afectada.FechaHoraNueva!.Value;

                    await RegistrarHistorialEmergenciaAsync(conexion, transaccion,
                        afectada, citaEmergenciaId, usuarioId);

                    await AuditarAsync(conexion, transaccion, usuarioId, "REAGENDAMIENTO",
                        afectada.CitaId, new { Fecha_Hora = original.FechaHora },
                        new
                        {
                            Fecha_Hora = nueva,
                            CitaPrioritariaId = citaEmergenciaId,
                            MotivoCambio = "Reagendamiento por emergencia médica."
                        }, "EmergenciasController");

                    var aviso = new DatosAviso(original.CitaId, original.PacienteId,
                        original.Paciente, original.EmpleadoId, original.Medico,
                        original.FechaHora, original.EmpleadoId, original.Medico,
                        nueva, "Reagendamiento por emergencia médica");

                    totalNotificaciones += await NotificarAsync(conexion, transaccion,
                        TipoAviso.Reprogramacion, aviso, usuarioId, original.UsuarioRegistroId);
                }

                // 12. Generar notificaciones de la nueva emergencia.
                var avisoEmergencia = new DatosAviso(citaEmergenciaId, emergencia.PacienteId,
                    paciente, emergencia.EmpleadoId, medico.Nombre, inicio,
                    emergencia.EmpleadoId, medico.Nombre, inicio, null);

                totalNotificaciones += await NotificarAsync(conexion, transaccion,
                    TipoAviso.Registro, avisoEmergencia, usuarioId, usuarioId);

                // 13. Preparar el resultado.
                var resultado = new EmergenciaRegistroResultado
                {
                    CitaId = citaEmergenciaId,
                    TotalReagendamientos = afectadas.Count,
                    TotalNotificaciones = totalNotificaciones,
                    CitasReagendadas = afectadas
                };

                // 14. Confirmar todas las operaciones.
                transaccion.Commit();
                return resultado;
            }
            catch (Exception ex)
            {
                // 15. Revertir todas las operaciones si ocurre algún error.
                if (transaccion.Connection is not null)
                {
                    try
                    {
                        transaccion.Rollback();
                    }
                    catch (InvalidOperationException)
                    {
                        // SQL Server pudo haber revertido previamente la transacción.
                    }
                    catch (SqlException)
                    {
                        // Conservar el error original.
                    }
                }

                var error = TraducirError(ex);
                if (ReferenceEquals(error, ex))
                    throw;

                throw error;
            }
        }

        public async Task RegistrarErrorAsync(int? usuarioId, string accion, Exception ex,
            string objeto = "CitasController")
        {
            const string sql = @"
                INSERT INTO dbo.BitacoraErrores
                    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje)
                VALUES
                    (@UsuarioId, @Accion, @Objeto, @Numero, @Severidad, @Linea, @Mensaje);";

            var sqlEx = (ex as SqlException) ?? (ex.InnerException as SqlException);

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = (object?)usuarioId ?? DBNull.Value;
            comando.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
            comando.Parameters.Add("@Objeto", SqlDbType.NVarChar, 100).Value = objeto;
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
                       c.Fecha_Hora, c.TipoCita, c.Motivo, c.Estado, c.UsuarioRegistroId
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
                UsuarioRegistroId = lector.IsDBNull(9) ? null : lector.GetInt32(9)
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
            string accion, int citaId, object? anteriores, object nuevos,
            string objeto = "CitasController")
        {
            const string sql = @"
                INSERT INTO dbo.BitacoraAuditoria
                    (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
                VALUES
                    (@UsuarioId, @Accion, N'Citas', @RegistroId, @Anteriores, @Nuevos, @Objeto);";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            comando.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
            comando.Parameters.Add("@RegistroId", SqlDbType.NVarChar, 100).Value = citaId.ToString();
            comando.Parameters.Add("@Anteriores", SqlDbType.NVarChar, -1).Value =
                anteriores is null ? DBNull.Value : JsonSerializer.Serialize(anteriores, OpcionesJson);
            comando.Parameters.Add("@Nuevos", SqlDbType.NVarChar, -1).Value = JsonSerializer.Serialize(nuevos, OpcionesJson);
            comando.Parameters.Add("@Objeto", SqlDbType.NVarChar, 100).Value = objeto;
            await comando.ExecuteNonQueryAsync();
        }

        private enum TipoAviso { Registro, Reprogramacion, Reasignacion, Cancelacion, Seguimiento }

        private sealed record DatosAviso(
            int CitaId, int PacienteId, string Paciente,
            int EmpleadoAnteriorId, string MedicoAnterior, DateTime FechaAnterior,
            int EmpleadoNuevoId, string MedicoNuevo, DateTime FechaNueva, string? Motivo,
            int? CitaOrigenId = null);

        private static async Task<int> NotificarAsync(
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
            var clientes = await UsuariosDeClientesAsync(conexion, transaccion, a.PacienteId);
            var registrante = registranteId.HasValue ? new[] { registranteId.Value } : Array.Empty<int>();

            switch (tipo)
            {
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

                case TipoAviso.Seguimiento:
                    Agregar(new[] { actorId },
                        $"Seguimiento programado: cita #{a.CitaId} para {a.Paciente} con {a.MedicoNuevo} el {ahora} (seguimiento de la cita #{a.CitaOrigenId}).");
                    Agregar(medicosNuevos,
                        $"Nueva cita de seguimiento #{a.CitaId} en su agenda: {a.Paciente} el {ahora} (seguimiento de la cita #{a.CitaOrigenId}).");
                    Agregar(registrante,
                        $"La cita de seguimiento #{a.CitaId} que usted registró para {a.Paciente} quedó programada con {a.MedicoNuevo} el {ahora}.");
                    Agregar(clientes,
                        $"Se programó una cita de seguimiento para {a.Paciente} con {a.MedicoNuevo} el {ahora}.");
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

            return destinatarios.Count;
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

        // =============================================
        // BLOQUEOS PARA EL REGISTRO DE EMERGENCIAS
        // =============================================

        // =============================================
        // REVALIDAR CONFLICTOS ANTES DEL REGISTRO
        // =============================================

        private async Task<EmergenciaConflictosResultado>
            RevalidarConflictosEmergenciaAsync(
                SqlConnection conexion,
                SqlTransaction transaccion,
                int pacienteId,
                int empleadoId,
                DateTime inicio,
                EmergenciaConflictosResultado consultaPrevia,
                string? planConfirmado)
        {
            // 1. Comprobar la consulta inicial.

            if (!consultaPrevia.PuedeRegistrar ||
                consultaPrevia.CitasAfectadas.Any(c =>
                    !c.PuedeReagendar ||
                    !c.FechaHoraNueva.HasValue))
            {
                throw new InvalidOperationException(
                    "No es posible registrar la emergencia con los horarios actuales.");
            }

            // 2. Obtener los pacientes afectados.

            var pacientesAfectados = consultaPrevia
                .CitasAfectadas
                .Select(c => c.PacienteId)
                .Distinct()
                .ToList();

            // 3. Aplicar los bloqueos de concurrencia.

            await BloquearEmergenciaAsync(
                conexion,
                transaccion,
                pacienteId,
                empleadoId,
                pacientesAfectados);

            // 4. Consultar nuevamente dentro de la transacción.

            var consultaActual =
                await ConsultarConflictosEmergenciaInternoAsync(
                    conexion,
                    transaccion,
                    pacienteId,
                    empleadoId,
                    inicio);

            if (!consultaActual.PuedeRegistrar ||
                consultaActual.CitasAfectadas.Any(c =>
                    !c.PuedeReagendar ||
                    !c.FechaHoraNueva.HasValue))
            {
                throw new InvalidOperationException(
                    consultaActual.Mensaje ??
                    "Los horarios disponibles cambiaron.");
            }

            // 5. Comparar las citas y horarios anteriores
            //    con los resultados actuales.

            var planAnterior = consultaPrevia.CitasAfectadas
                .OrderBy(c => c.CitaId)
                .Select(c => (
                    c.CitaId,
                    c.PacienteId,
                    c.TipoCita,
                    c.Estado,
                    c.FechaHoraAnterior,
                    c.FechaHoraNueva))
                .ToList();

            var planActual = consultaActual.CitasAfectadas
                .OrderBy(c => c.CitaId)
                .Select(c => (
                    c.CitaId,
                    c.PacienteId,
                    c.TipoCita,
                    c.Estado,
                    c.FechaHoraAnterior,
                    c.FechaHoraNueva))
                .ToList();

            // 6. Impedir el registro si cambió la planificación.

            if (!planAnterior.SequenceEqual(planActual))
            {
                throw new InvalidOperationException(
                    "Las citas afectadas o los horarios propuestos cambiaron. " +
                    "Consulte nuevamente los conflictos antes de registrar la emergencia.");
            }

            // 7. Generar el identificador de la propuesta actual.

            string tokenActual =
                GenerarTokenPlanEmergencia(
                    pacienteId,
                    empleadoId,
                    inicio,
                    consultaActual);

            // 8. Validar la propuesta confirmada por el usuario.

            if (string.IsNullOrWhiteSpace(planConfirmado) ||
                !string.Equals(
                    planConfirmado,
                    tokenActual,
                    StringComparison.Ordinal))
            {
                throw new InvalidOperationException(
                    "La propuesta de reagendamiento ya no es válida. " +
                    "Consulte nuevamente los conflictos antes de registrar la emergencia.");
            }

            consultaActual.TokenPlan = tokenActual;

            return consultaActual;
        }

        private static async Task BloquearEmergenciaAsync(
            SqlConnection conexion,
            SqlTransaction transaccion,
            int pacienteId,
            int empleadoId,
            IEnumerable<int> pacientesAfectados)
        {
            // 1. Bloquear al paciente de la emergencia
            //    y a todos los pacientes afectados.

            var pacientes = pacientesAfectados
                .Append(pacienteId)
                .Distinct()
                .OrderBy(id => id)
                .ToList();

            foreach (int id in pacientes)
            {
                await BloquearAsync(
                    conexion,
                    transaccion,
                    $"Hospinomenal.Citas.Paciente.{id}",
                    "Exclusive");
            }

            // 2. Bloquear la agenda del médico.

            await BloquearAsync(
                conexion,
                transaccion,
                $"Hospinomenal.Citas.Medico.{empleadoId}",
                "Exclusive");

            // 3. Proteger la disponibilidad semanal
            //    durante la búsqueda de nuevos horarios.

            for (int dia = 1; dia <= 7; dia++)
            {
                await BloquearAsync(
                    conexion,
                    transaccion,
                    $"Hospinomenal.Disponibilidad.{empleadoId}.{dia}",
                    "Shared");
            }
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
