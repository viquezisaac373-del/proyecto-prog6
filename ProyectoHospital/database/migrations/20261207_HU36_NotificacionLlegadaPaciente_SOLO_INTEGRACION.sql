/*
 HU36 - Nombre del paciente en el aviso de llegada.
 SOLO Hospital_DB4_Integracion. Ejecutar manualmente tras respaldar la base.
 Reemplaza dbo.usp_RegistrarLlegadaPaciente partiendo de la versión de
 20261204_HU36_HU37_LlegadaCompartida_SOLO_INTEGRACION.sql. Solo cambia el texto
 de la notificación de llegada para incluir el nombre del paciente y la hora de
 la cita; conserva permisos, validaciones, transacciones y auditoría.
 Ejecutar después de 20261204. Si se vuelve a ejecutar 20261204, repetir esta.
 Reejecutable. Revisar primero con @AplicarCambios = 0 y luego aplicar con 1.
*/
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @AplicarCambios BIT = 0;

IF DB_NAME() <> N'Hospital_DB4_Integracion'
    THROW 51730, N'Este script únicamente se puede ejecutar en Hospital_DB4_Integracion.', 1;

IF @@TRANCOUNT <> 0
    THROW 51731, N'No ejecutar con transacciones abiertas.', 1;

IF OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente', N'P') IS NULL
    THROW 51732, N'Falta el procedimiento usp_RegistrarLlegadaPaciente.', 1;

IF OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente')) NOT LIKE N'%Recepcion%'
   OR OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente')) NOT LIKE N'%BitacoraNotificaciones%'
    THROW 51733, N'Ejecute primero 20261204_HU36_HU37_LlegadaCompartida_SOLO_INTEGRACION.sql.', 1;

SELECT
    CASE WHEN OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente')) LIKE N'%@NombrePaciente%'
         THEN N'Ya incluye el nombre' ELSE N'Se actualizará' END AS AvisoLlegada;

IF @AplicarCambios = 0
BEGIN
    PRINT N'Modo revisión: no se aplicaron cambios. Cambie @AplicarCambios a 1 para aplicar.';
    RETURN;
END;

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
    DECLARE @NombrePaciente NVARCHAR(240);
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
            SELECT @NombrePaciente = CONCAT(p.Nombre, N'' '', p.Apellidos)
            FROM dbo.Pacientes p
            WHERE p.PacienteId = @PacienteId;

            INSERT INTO dbo.BitacoraNotificaciones
            (
                PacienteId, CitaId, Mensaje, EstadoEnvio, UsuarioDestinoId
            )
            SELECT
                @PacienteId,
                @CitaId,
                CASE WHEN dest.UsuarioId = @UsuarioId
                     THEN CONCAT(N''Llegada registrada: '', @NombrePaciente,
                                 N'' llegó a la cita #'', @CitaId, N'' de las '',
                                 CONVERT(NVARCHAR(5), CAST(@FechaHoraCita AS TIME), 108),
                                 N'' y está en espera.'')
                     ELSE CONCAT(@NombrePaciente, N'' llegó a la cita #'', @CitaId,
                                 N'' de las '',
                                 CONVERT(NVARCHAR(5), CAST(@FechaHoraCita AS TIME), 108),
                                 N'' y está en espera.'')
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
    PRINT N'usp_RegistrarLlegadaPaciente actualizado: el aviso de llegada incluye el nombre del paciente.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT
    CASE WHEN OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente')) LIKE N'%@NombrePaciente%'
              AND OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente')) LIKE N'%Recepcion%'
         THEN N'CORRECTO' ELSE N'REVISAR' END AS AvisoLlegadaConNombre,
    @@TRANCOUNT AS TransaccionesAbiertas;
GO
