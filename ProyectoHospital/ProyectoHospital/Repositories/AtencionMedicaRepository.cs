using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;

namespace ProyectoHospital.Repositories
{
    public class AtencionMedicaRepository
    {
        private readonly string _connectionString;
        private readonly ILogger<AtencionMedicaRepository> _logger;

        public AtencionMedicaRepository(
            IConfiguration configuration,
            ILogger<AtencionMedicaRepository> logger)
        {
            _connectionString =
                configuration.GetConnectionString("HospitalDB")
                ?? throw new InvalidOperationException(
                    "No se configuró la conexión HospitalDB.");

            _logger = logger;
        }

        // =================================================
        // 1. CONSULTA BASE DE CITAS
        // =================================================

        private const string SeleccionCitas = @"
            SELECT
                c.CitaId,
                c.PacienteId,
                c.EmpleadoId,
                CONCAT(p.Nombre, N' ', p.Apellidos),
                c.Fecha_Hora,
                c.TipoCita,
                c.Estado,
                c.Motivo,
                c.HoraLlegada,
                c.HoraInicioAtencion,
                c.HoraFinAtencion,
                c.RequiereControl,
                c.FechaControlSugerida,

                CONVERT(BIT, CASE WHEN EXISTS
                (
                    SELECT 1
                    FROM dbo.SeguimientosCitas AS s
                    INNER JOIN dbo.Citas AS seguimiento
                        ON seguimiento.CitaId = s.CitaSeguimientoId
                    WHERE s.CitaOrigenId = c.CitaId
                      AND seguimiento.Estado IN
                      (
                          N'Programada',
                          N'EnEspera',
                          N'EnAtencion'
                      )
                )
                THEN 1 ELSE 0 END) AS TieneSeguimientoActivo";

        private const string OrigenCitas = @"

            FROM dbo.Citas AS c
            INNER JOIN dbo.Pacientes AS p
                ON p.PacienteId = c.PacienteId
            INNER JOIN dbo.Empleados AS e
                ON e.EmpleadoId = c.EmpleadoId

            WHERE p.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1

              AND c.Estado IN
                (
                    N'Programada',
                    N'EnEspera',
                    N'EnAtencion',
                    N'Atendida',
                    N'NoAsistio'
                )

              AND EXISTS
              (
                  SELECT 1
                  FROM dbo.Usuarios AS u
                  INNER JOIN dbo.UsuarioRol AS ur
                      ON ur.UsuarioId = u.UsuarioId
                  INNER JOIN dbo.Roles AS r
                      ON r.RolId = ur.RolId
                  WHERE u.UsuarioId = @UsuarioId
                    AND u.Activo = 1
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
              )";

        // =================================================
        // 2. LISTAR CITAS SEGUN EL ROL AUTENTICADO
        // =================================================

        public Task<List<CitaAtencionResumen>> ListarAsync(
            int usuarioId,
            DateTime fecha)
        {
            return ConUsuarioAsync(usuarioId, async conexion =>
            {
                var citas = new List<CitaAtencionResumen>();

                string sql = SeleccionCitas + OrigenCitas + @"

                    AND c.Fecha_Hora >= @Fecha
                    AND c.Fecha_Hora < DATEADD(DAY, 1, @Fecha)

                    ORDER BY
                        CASE
                            WHEN c.Estado = N'EnAtencion' THEN 1
                            WHEN c.TipoCita = N'Emergencia' THEN 2
                            WHEN c.Estado = N'EnEspera' THEN 3
                            WHEN c.Estado = N'Programada' THEN 4
                            ELSE 5
                        END,
                        c.Fecha_Hora,
                        c.CitaId;";

                await using var comando =
                    new SqlCommand(sql, conexion);

                comando.Parameters.Add(
                    "@UsuarioId", SqlDbType.Int).Value =
                    usuarioId;

                comando.Parameters.Add(
                    "@Fecha", SqlDbType.Date).Value =
                    fecha.Date;

                await using var lector =
                    await comando.ExecuteReaderAsync();

                while (await lector.ReadAsync())
                {
                    citas.Add(LeerResumen(lector));
                }

                return citas;
            });
        }

        // =================================================
        // 3. CONSULTAR DETALLE DE UNA ATENCION
        // =================================================

        public Task<AtencionMedicaDetalle?> ObtenerDetalleAsync(
            int citaId,
            int usuarioId)
        {
            return ConUsuarioAsync<AtencionMedicaDetalle?>(
                usuarioId,
                async conexion =>
                {
                    using var transaccion = conexion.BeginTransaction(
                        IsolationLevel.Serializable);

                    string sql = SeleccionCitas + @",
                    c.Diagnostico,
                    c.Observaciones,
                    c.ResultadosConsulta,
                    c.EnfermedadId,
                    c.IndicacionesControl,
                    (
                        SELECT enf.Nombre
                        FROM dbo.Enfermedades AS enf
                        WHERE enf.EnfermedadId = c.EnfermedadId
                    ) AS NombreEnfermedad"
                        + OrigenCitas + @"

                    AND c.CitaId = @CitaId;";

                    AtencionMedicaDetalle? detalle = null;

                    await using (var comando =
                        new SqlCommand(sql, conexion, transaccion))
                    {
                        comando.Parameters.Add(
                            "@CitaId", SqlDbType.Int).Value =
                            citaId;

                        comando.Parameters.Add(
                            "@UsuarioId", SqlDbType.Int).Value =
                            usuarioId;

                        await using var lector =
                            await comando.ExecuteReaderAsync();

                        if (await lector.ReadAsync())
                        {
                            var cita = LeerResumen(lector);

                            var formulario =
                                new AtencionMedicaFormViewModel
                                {
                                    CitaId = cita.CitaId,

                                    Diagnostico =
                                    TextoNulo(lector, 14)
                                    ?? string.Empty,

                                    Observaciones =
                                    TextoNulo(lector, 15),

                                    ResultadosConsulta =
                                    TextoNulo(lector, 16),

                                    EnfermedadId =
                                    EnteroNulo(lector, 17),

                                    RequiereControl =
                                    cita.RequiereControl,

                                    FechaControlSugerida =
                                    cita.FechaControlSugerida,

                                    IndicacionesControl =
                                    TextoNulo(lector, 18)
                                };

                            detalle = new AtencionMedicaDetalle(
    cita, formulario)
                            {
                                NombreEnfermedad = TextoNulo(lector, 19)
                            };
                        }
                    }

                    // Auditar el acceso al detalle de la cita,
                    // sin almacenar diagnósticos ni observaciones.

                    if (detalle is not null)
                    {
                        const string sqlAuditoria = @"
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
                            N'CONSULTAR_ATENCION_MEDICA',
                            N'Citas',
                            CONVERT(NVARCHAR(100), @CitaId),
                            NULL,
                            N'Detalle de atención consultado',
                            N'AtencionMedicaRepository'
                        );";

                        await using var auditoria =
                            new SqlCommand(
                                sqlAuditoria,
                                conexion,
                                transaccion);

                        auditoria.Parameters.Add(
                            "@UsuarioId", SqlDbType.Int).Value =
                            usuarioId;

                        auditoria.Parameters.Add(
                            "@CitaId", SqlDbType.Int).Value =
                            citaId;

                        await auditoria.ExecuteNonQueryAsync();
                    }

                    transaccion.Commit();

                    return detalle;
                });
        }

        // =================================================
        // 4. REGISTRAR LLEGADA
        // =================================================

        public Task<string> RegistrarLlegadaAsync(
    int citaId,
    int usuarioId)
        {
            return ConUsuarioAsync(usuarioId, async conexion =>
            {
                await using var comando =
                    new SqlCommand(
                        "dbo.usp_RegistrarLlegadaPaciente",
                        conexion);

                comando.CommandType =
                    CommandType.StoredProcedure;

                comando.Parameters.Add(
                    "@CitaId", SqlDbType.Int).Value =
                    citaId;

                string estado;

                await using (var lector =
                    await comando.ExecuteReaderAsync())
                {
                    if (!await lector.ReadAsync())
                    {
                        throw new InvalidOperationException(
                            "No se recibió el resultado del registro de llegada.");
                    }

                    estado = lector.GetString(
                        lector.GetOrdinal("Estado"));
                }

                if (estado != "EnEspera" &&
                    estado != "NoAsistio")
                {
                    throw new InvalidOperationException(
                        "Se recibió un estado de cita inesperado.");
                }

                if (estado == "NoAsistio")
                {
                    await NotificarSeguroAsync(
                        conexion,
                        citaId,
                        EventoCita.NoAsistioLlegadaTarde,
                        usuarioId);
                }

                return estado;
            });
        }

        // =================================================
        // 5. INICIAR ATENCION
        // =================================================

        public Task IniciarAtencionAsync(
            int citaId,
            int usuarioId)
        {
            return EjecutarAsync(
                "dbo.usp_IniciarAtencion",
                citaId,
                usuarioId,
                evento: EventoCita.InicioAtencion);
        }

        // =================================================
        // 6. REGISTRAR INFORMACION CLINICA
        // =================================================

        public Task RegistrarInformacionClinicaAsync(
            AtencionMedicaFormViewModel modelo,
            int usuarioId)
        {
            return EjecutarAsync(
                "dbo.usp_RegistrarInformacionClinica",
                modelo.CitaId,
                usuarioId,
                comando =>
                {
                    comando.Parameters.Add(
                        "@Diagnostico",
                        SqlDbType.NVarChar,
                        -1).Value =
                        (object?)modelo.Diagnostico
                        ?? DBNull.Value;

                    comando.Parameters.Add(
                        "@Observaciones",
                        SqlDbType.NVarChar,
                        -1).Value =
                        ValorTexto(modelo.Observaciones);

                    comando.Parameters.Add(
                        "@ResultadosConsulta",
                        SqlDbType.NVarChar,
                        -1).Value =
                        ValorTexto(modelo.ResultadosConsulta);

                    comando.Parameters.Add(
                        "@EnfermedadId",
                        SqlDbType.Int).Value =
                        (object?)modelo.EnfermedadId
                        ?? DBNull.Value;

                    comando.Parameters.Add(
                        "@RequiereControl",
                        SqlDbType.Bit).Value =
                        modelo.RequiereControl;

                    comando.Parameters.Add(
                        "@FechaControlSugerida",
                        SqlDbType.Date).Value =
                        (object?)modelo.FechaControlSugerida?.Date
                        ?? DBNull.Value;

                    comando.Parameters.Add(
                        "@IndicacionesControl",
                        SqlDbType.NVarChar,
                        -1).Value =
                        ValorTexto(modelo.IndicacionesControl);
                },
                EventoCita.InformacionClinica);
        }

        // =================================================
        // 7. FINALIZAR ATENCION
        // =================================================

        public Task FinalizarAtencionAsync(
            int citaId,
            int usuarioId)
        {
            return EjecutarAsync(
                "dbo.usp_FinalizarAtencion",
                citaId,
                usuarioId,
                evento: EventoCita.FinAtencion);
        }

        // =================================================
        // 8. CONSULTAR CATALOGO DE ENFERMEDADES
        // =================================================

        public Task<List<EnfermedadAtencionOpcion>>
            ListarEnfermedadesAsync(int usuarioId)
        {
            return ConUsuarioAsync(usuarioId, async conexion =>
            {
                var enfermedades =
                    new List<EnfermedadAtencionOpcion>();

                const string sql = @"
                    SELECT
                        EnfermedadId,
                        Nombre,
                        CodigoCIE10
                    FROM dbo.Enfermedades
                    WHERE Activa = 1

                    AND EXISTS
                    (
                        SELECT 1
                        FROM dbo.Usuarios AS u
                        INNER JOIN dbo.UsuarioRol AS ur
                            ON ur.UsuarioId = u.UsuarioId
                        INNER JOIN dbo.Roles AS r
                            ON r.RolId = ur.RolId
                        WHERE u.UsuarioId = @UsuarioId
                          AND u.Activo = 1
                          AND r.Activo = 1
                          AND
                          (
                              r.Nombre_del_Rol = N'Administrador'
                              OR
                              (
                                  r.Nombre_del_Rol = N'Medico'
                                  AND EXISTS
                                  (
                                      SELECT 1
                                      FROM dbo.Empleados AS e
                                      WHERE e.EmpleadoId = u.EmpleadoId
                                        AND e.Activo = 1
                                        AND e.EsMedico = 1
                                  )
                              )
                          )
                    )

                    ORDER BY Nombre;";

                await using var comando =
                    new SqlCommand(sql, conexion);

                comando.Parameters.Add(
                    "@UsuarioId", SqlDbType.Int).Value =
                    usuarioId;

                await using var lector =
                    await comando.ExecuteReaderAsync();

                while (await lector.ReadAsync())
                {
                    enfermedades.Add(
                        new EnfermedadAtencionOpcion(
                            lector.GetInt32(0),
                            lector.GetString(1),
                            TextoNulo(lector, 2)
                        ));
                }

                return enfermedades;
            });
        }

        // =================================================
        // 9. CONSULTAR EXPEDIENTE CLINICO
        // =================================================

        public Task<List<ExpedienteBusquedaResultado>>
    BuscarExpedientesAsync(
        string tipoBusqueda,
        string buscar,
        int usuarioId)
        {
            return ConUsuarioAsync(usuarioId, async conexion =>
            {
                var resultados =
                    new List<ExpedienteBusquedaResultado>();

                await using var comando =
                    new SqlCommand(
                        "dbo.usp_BuscarExpedientesClinicos",
                        conexion);

                comando.CommandType =
                    CommandType.StoredProcedure;

                comando.Parameters.Add(
                    "@TipoBusqueda",
                    SqlDbType.NVarChar,
                    20).Value = tipoBusqueda;

                comando.Parameters.Add(
                    "@Buscar",
                    SqlDbType.NVarChar,
                    250).Value = buscar;

                await using var lector =
                    await comando.ExecuteReaderAsync();

                while (await lector.ReadAsync())
                {
                    resultados.Add(
                        new ExpedienteBusquedaResultado(
                            lector.GetInt32(0),
                            TextoNulo(lector, 1),
                            lector.GetString(2),
                            lector.GetString(3),
                            EnteroNulo(lector, 4),
                            FechaNula(lector, 5),
                            TextoNulo(lector, 6)
                        ));
                }

                return resultados;
            });
        }

        public Task<ExpedienteClinicoViewModel>
            ConsultarExpedienteAsync(
                int? citaId,
                int usuarioId,
                int? pacienteId = null)
        {
            return ConUsuarioAsync(usuarioId, async conexion =>
            {
                var expediente = new ExpedienteClinicoViewModel
                {
                    CitaId = citaId
                };

                await using var comando =
                    new SqlCommand(
                        "dbo.usp_ConsultarExpedienteClinico",
                        conexion);

                comando.CommandType =
                    CommandType.StoredProcedure;

                comando.Parameters.Add(
                    "@CitaId", SqlDbType.Int).Value =
                    (object?)citaId ?? DBNull.Value;

                comando.Parameters.Add(
                    "@PacienteIdBusqueda", SqlDbType.Int).Value =
                    (object?)pacienteId ?? DBNull.Value;

                await using var lector =
                    await comando.ExecuteReaderAsync();

                // PRIMER RESULTADO: DATOS DEL PACIENTE.

                if (!await lector.ReadAsync())
                {
                    throw new InvalidOperationException(
                        "No se encontraron los datos del paciente.");
                }

                expediente.Paciente =
                    new ExpedientePaciente(
                        lector.GetInt32(0),
                        lector.GetString(1),
                        lector.GetString(2),
                        lector.GetString(3),
                        lector.GetBoolean(4)
                    );

                // SEGUNDO RESULTADO: HISTORIAL MEDICO.

                if (!await lector.NextResultAsync())
                    throw new InvalidOperationException(
                        "No se recibió el historial médico.");

                while (await lector.ReadAsync())
                {
                    expediente.Historial.Add(
                        new ExpedienteHistorial(
                            lector.GetInt32(0),
                            lector.GetInt32(1),
                            EnteroNulo(lector, 2),
                            EnteroNulo(lector, 3),
                            lector.GetString(4),
                            lector.GetString(5),
                            lector.GetDateTime(6)
                        ));
                }

                // TERCER RESULTADO: CONSULTAS ANTERIORES.

                if (!await lector.NextResultAsync())
                    throw new InvalidOperationException(
                        "No se recibieron las consultas anteriores.");

                while (await lector.ReadAsync())
                {
                    expediente.Consultas.Add(
                        new ExpedienteConsulta(
                            lector.GetInt32(0),
                            lector.GetInt32(1),
                            lector.GetInt32(2),
                            lector.GetString(3),
                            lector.GetDateTime(4),
                            lector.GetString(5),
                            lector.GetString(6),
                            lector.GetString(7),
                            FechaNula(lector, 8),
                            FechaNula(lector, 9),
                            FechaNula(lector, 10),
                            TextoNulo(lector, 11),
                            TextoNulo(lector, 12),
                            TextoNulo(lector, 13),
                            EnteroNulo(lector, 14),
                            TextoNulo(lector, 15),
                            lector.GetBoolean(16),
                            FechaNula(lector, 17),
                            TextoNulo(lector, 18)
                        ));
                }

                // CUARTO RESULTADO: ENFERMEDADES.

                if (!await lector.NextResultAsync())
                    throw new InvalidOperationException(
                        "No se recibieron los episodios de enfermedades.");

                while (await lector.ReadAsync())
                {
                    expediente.Enfermedades.Add(
                        new ExpedienteEnfermedad(
                            lector.GetInt32(0),
                            lector.GetInt32(1),
                            lector.GetInt32(2),
                            lector.GetString(3),
                            TextoNulo(lector, 4),
                            lector.GetDateTime(5),
                            lector.GetBoolean(6),
                            lector.GetString(7)
                        ));
                }

                return expediente;
            });
        }

        // =================================================
        // 10. EJECUTAR PROCEDIMIENTOS ALMACENADOS
        // =================================================

        private async Task EjecutarAsync(
            string procedimiento,
            int citaId,
            int usuarioId,
            Action<SqlCommand>? agregarParametros = null,
            EventoCita? evento = null)
        {
            await ConUsuarioAsync(usuarioId, async conexion =>
            {
                await using var comando =
                    new SqlCommand(procedimiento, conexion);

                comando.CommandType =
                    CommandType.StoredProcedure;

                comando.Parameters.Add(
                    "@CitaId", SqlDbType.Int).Value =
                    citaId;

                agregarParametros?.Invoke(comando);

                await comando.ExecuteNonQueryAsync();

                if (evento.HasValue)
                {
                    await NotificarSeguroAsync(
                        conexion,
                        citaId,
                        evento.Value,
                        usuarioId);
                }

                return true;
            });
        }

        private async Task NotificarSeguroAsync(
            SqlConnection conexion,
            int citaId,
            EventoCita evento,
            int usuarioId)
        {
            try
            {
                await NotificacionesSistema.NotificarCitaAsync(
                    conexion,
                    null,
                    citaId,
                    evento,
                    usuarioId);
            }
            catch (Exception ex)
            {
                _logger.LogWarning(
                    ex,
                    "La operación {Evento} de la cita {CitaId} se completó, pero no fue posible registrar sus notificaciones.",
                    evento,
                    citaId);
            }
        }

        // =================================================
        // 11. CONTROL DEL USUARIO AUTENTICADO
        // =================================================

        private async Task<T> ConUsuarioAsync<T>(
            int usuarioId,
            Func<SqlConnection, Task<T>> operacion)
        {
            if (usuarioId <= 0)
                throw new InvalidOperationException(
                    "No se ha identificado al usuario autenticado.");

            await using var conexion =
                new SqlConnection(_connectionString);

            await conexion.OpenAsync();

            Exception? errorOperacion = null;

            try
            {
                // Establecer SESSION_CONTEXT en la misma conexión.

                await SqlAuditContext.EstablecerUsuarioAsync(
                    conexion,
                    usuarioId);

                return await operacion(conexion);
            }
            catch (Exception ex)
            {
                errorOperacion = ex;
                throw;
            }
            finally
            {
                try
                {
                    // Limpiar el contexto después de cada operación.

                    await SqlAuditContext.LimpiarUsuarioAsync(
                        conexion);
                }
                catch (Exception exLimpieza)
                {
                    // Impedir que se reutilice la conexión
                    // con información del usuario anterior.

                    SqlConnection.ClearPool(conexion);

                    if (errorOperacion is not null)
                    {
                        errorOperacion.Data[
                            "ErrorLimpiezaSessionContext"
                        ] = exLimpieza;
                    }

                    _logger.LogWarning(
                        "No se pudo limpiar el contexto SQL. " +
                        "Se descartó el grupo de conexiones.");
                }
            }
        }

        // =================================================
        // 12. METODOS AUXILIARES
        // =================================================

        private static CitaAtencionResumen LeerResumen(
            SqlDataReader lector)
        {
            return new CitaAtencionResumen(
                lector.GetInt32(0),
                lector.GetInt32(1),
                lector.GetInt32(2),
                lector.GetString(3),
                lector.GetDateTime(4),
                lector.GetString(5),
                lector.GetString(6),
                lector.GetString(7),
                FechaNula(lector, 8),
                FechaNula(lector, 9),
                FechaNula(lector, 10),
                lector.GetBoolean(11),
                FechaNula(lector, 12),
                lector.GetBoolean(13)
            );
        }

        private static string? TextoNulo(
            SqlDataReader lector,
            int posicion)
        {
            return lector.IsDBNull(posicion)
                ? null
                : lector.GetString(posicion);
        }

        private static int? EnteroNulo(
            SqlDataReader lector,
            int posicion)
        {
            return lector.IsDBNull(posicion)
                ? null
                : lector.GetInt32(posicion);
        }

        private static DateTime? FechaNula(
            SqlDataReader lector,
            int posicion)
        {
            return lector.IsDBNull(posicion)
                ? null
                : lector.GetDateTime(posicion);
        }

        private static object ValorTexto(string? valor)
        {
            return string.IsNullOrWhiteSpace(valor)
                ? DBNull.Value
                : valor.Trim();
        }
    }
}