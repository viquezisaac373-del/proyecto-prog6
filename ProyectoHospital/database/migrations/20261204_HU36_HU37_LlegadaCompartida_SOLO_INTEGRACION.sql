/* HU36/HU37: habilitar Secretaria y Recepcion SOLO para registrar llegada.
   Mantiene literalmente el procedimiento de HU37 salvo la condición de roles.
   Preserva las validaciones de llegada, transacciones y auditoría.
   SOLO Hospital_DB4_Integracion; ejecutar tras las cinco migraciones HU37 y HU36.
   En esta integración, la llegada anticipada se admite cualquier hora
   del mismo día de la cita. Llegada tardía en Consulta/Revision: NoAsistio
   (política de equipo pendiente de validación del cliente).
   Cuando la llegada es válida se notifica al actor y al médico asignado,
   en la misma transacción, sin duplicar por destinatario.
   Requiere HU27 para escribir la bitácora de notificaciones.
   Si se reaplica HU37 validaciones finales, repetir esta migración. */
USE [Hospital_DB4_Integracion];
GO
SET XACT_ABORT ON;
IF DB_NAME() <> N'Hospital_DB4_Integracion'
    THROW 51860, N'Base de datos incorrecta.', 1;
IF @@TRANCOUNT <> 0
    THROW 51861, N'No ejecutar con transacciones abiertas.', 1;
IF OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente', N'P') IS NULL
    THROW 51862, N'Falta el procedimiento HU37.', 1;
IF OBJECT_ID(N'dbo.vw_EsperaCitas', N'V') IS NULL
    THROW 51863, N'Falta la vista HU36.', 1;
IF OBJECT_ID(N'dbo.BitacoraNotificaciones', N'U') IS NULL
   OR COL_LENGTH(N'dbo.BitacoraNotificaciones', N'UsuarioDestinoId') IS NULL
    THROW 51865, N'Falta la migracion HU27 de notificaciones por destinatario.', 1;
BEGIN TRY
    BEGIN TRANSACTION;
EXEC sys.sp_executesql N'
CREATE OR ALTER PROCEDURE dbo.usp_RegistrarLlegadaPaciente
    @CitaId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N''UsuarioId''));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);
    DECLARE @TipoCita NVARCHAR(20);
    DECLARE @FechaHoraCita DATETIME2(0);
    DECLARE @HoraLlegadaAnterior DATETIME2(0);
    DECLARE @HoraLlegada DATETIME2(0);
    DECLARE @Ahora DATETIME2(7);

    DECLARE @EstadoResultado NVARCHAR(30);
    DECLARE @MensajeResultado NVARCHAR(300);

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION RegistrarLlegada;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53010,
                N''No se ha identificado al usuario autenticado.'',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53011,
                N''El identificador de cita no es valido.'',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @TipoCita = TipoCita,
            @FechaHoraCita = Fecha_Hora,
            @HoraLlegadaAnterior = HoraLlegada
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53012,
                N''La cita indicada no existe.'',
                1;

        -- 5. VALIDAR ADMINISTRADOR O MEDICO ASIGNADO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Usuarios AS u WITH (HOLDLOCK)
            INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
                ON e.EmpleadoId = @EmpleadoId
            INNER JOIN dbo.UsuarioRol AS ur WITH (HOLDLOCK)
                ON ur.UsuarioId = u.UsuarioId
            INNER JOIN dbo.Roles AS r WITH (HOLDLOCK)
                ON r.RolId = ur.RolId
            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1
              AND r.Activo = 1
              AND
              (
                  r.Nombre_del_Rol IN (N''Administrador'', N''Secretaria'', N''Recepcion'')
                  OR
                  (
                      r.Nombre_del_Rol = N''Medico''
                      AND u.EmpleadoId = e.EmpleadoId
                  )
              )
        )
            THROW 53013,
                N''El usuario no esta autorizado para gestionar esta cita.'',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53014,
                N''El paciente no existe o se encuentra inactivo.'',
                1;

        -- 7. IMPEDIR LLEGADAS DUPLICADAS.

        IF @HoraLlegadaAnterior IS NOT NULL
            THROW 53015,
                N''La llegada del paciente ya fue registrada.'',
                1;

        -- 8. VALIDAR ESTADO DE LA CITA.

        IF @Estado = N''NoAsistio''
            THROW 53019,
                N''El paciente perdio la cita por inasistencia.'',
                1;

        IF @Estado <> N''Programada''
            THROW 53016,
                N''Solo se permite registrar llegadas de citas programadas.'',
                1;

        -- 9. OBTENER FECHA Y HORA DEL SERVIDOR.

        SET @Ahora = SYSDATETIME();

        -- 10. VALIDAR LLEGADA TARDIA.
        -- EXCLUIR EMERGENCIAS.

        IF @TipoCita IN (N''Consulta'', N''Revision'')
           AND @Ahora > @FechaHoraCita
        BEGIN

            UPDATE dbo.Citas
            SET Estado = N''NoAsistio''
            WHERE CitaId = @CitaId
              AND Estado = N''Programada''
              AND HoraLlegada IS NULL;

            -- REGISTRAR AUDITORIA DE INASISTENCIA.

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
                N''MARCAR_NO_ASISTIO'',
                N''Citas'',
                CONVERT(NVARCHAR(100), @CitaId),
                N''Estado=Programada; HoraLlegada=NULL'',
                CONCAT(
                    N''Estado=NoAsistio;'',
                    N'' Motivo=Llegada tardia;'',
                    N'' FechaHoraProgramada='',
                    CONVERT(NVARCHAR(30), @FechaHoraCita, 126),
                    N''; FechaHoraIntento='',
                    CONVERT(NVARCHAR(30), @Ahora, 126)
                ),
                N''usp_RegistrarLlegadaPaciente''
            );

            SET @EstadoResultado = N''NoAsistio'';

            SET @MensajeResultado =
                N''El paciente perdio la cita por llegar despues de la hora programada.'';

        END
        ELSE
        BEGIN

            -- 11. VALIDAR LLEGADAS ANTICIPADAS.

            IF @TipoCita IN (N''Consulta'', N''Revision'')
            BEGIN

                IF CONVERT(DATE, @Ahora) <>
                   CONVERT(DATE, @FechaHoraCita)
                    THROW 53017,
                        N''La llegada solo puede registrarse el dia de la cita programada.'',
                        1;

            END;

            -- 12. REGISTRAR LLEGADA VALIDA.
            -- CONSERVAR PRECISION DE SEGUNDOS SIN REDONDEAR.

            SET @HoraLlegada = DATEADD
            (
                SECOND,
                DATEDIFF(
                    SECOND,
                    CONVERT(DATE, @Ahora),
                    @Ahora
                ),
                CONVERT(DATETIME2(0), CONVERT(DATE, @Ahora))
            );

            UPDATE dbo.Citas
            SET
                HoraLlegada = @HoraLlegada,
                Estado = N''EnEspera''
            WHERE CitaId = @CitaId;

            -- 13. REGISTRAR AUDITORIA DE LLEGADA.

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
                N''REGISTRAR_LLEGADA'',
                N''Citas'',
                CONVERT(NVARCHAR(100), @CitaId),
                N''Estado=Programada; HoraLlegada=NULL'',
                CONCAT(
                    N''Estado=EnEspera; HoraLlegada='',
                    CONVERT(NVARCHAR(30), @HoraLlegada, 126)
                ),
                N''usp_RegistrarLlegadaPaciente''
            );

            -- Notificación de llegada, integrada desde HU36 de Carlos.
            -- Una sola transacción. No se repite por destinatario.
            INSERT INTO dbo.BitacoraNotificaciones
            (
                PacienteId, CitaId, Mensaje, EstadoEnvio, UsuarioDestinoId
            )
            SELECT
                @PacienteId,
                @CitaId,
                CASE WHEN dest.UsuarioId = @UsuarioId
                     THEN CONCAT(N''Llegada registrada: cita #'', @CitaId,
                                 N''; paciente en espera.'')
                     ELSE CONCAT(N''El paciente de la cita #'', @CitaId,
                                 N'' llegó y está en espera.'')
                END,
                N''Pendiente'',
                dest.UsuarioId
            FROM
            (
                SELECT @UsuarioId AS UsuarioId
                UNION
                SELECT u.UsuarioId
                FROM dbo.Usuarios u
                WHERE u.EmpleadoId = @EmpleadoId AND u.Activo = 1
            ) AS dest
            JOIN dbo.Usuarios uActivos
              ON uActivos.UsuarioId = dest.UsuarioId AND uActivos.Activo = 1;

            SET @EstadoResultado = N''EnEspera'';

            SET @MensajeResultado =
                N''Llegada registrada correctamente'';

        END;

        -- 14. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            @HoraLlegada AS HoraLlegada,
            @EstadoResultado AS Estado,
            @MensajeResultado AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            LEFT(ERROR_MESSAGE(), 2000);

        -- 15. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION RegistrarLlegada;

        -- 16. REGISTRAR ERROR.

        IF @TransaccionPropia = 1
        BEGIN

            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                @UsuarioId,
                N''REGISTRAR_LLEGADA'',
                N''usp_RegistrarLlegadaPaciente'',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N''Fallido''
            );

        END;

        THROW;

    END CATCH;
END;
';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
SELECT CASE WHEN OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente'))
                 LIKE N'%Secretaria%'
            AND OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente'))
                 LIKE N'%Recepcion%'
       THEN N'CORRECTO' ELSE N'REVISAR' END AS PermisoRecepcion,
       OBJECT_ID(N'dbo.vw_EsperaCitas', N'V') AS VistaEspera,
       @@TRANCOUNT AS TransaccionesAbiertas;
GO
