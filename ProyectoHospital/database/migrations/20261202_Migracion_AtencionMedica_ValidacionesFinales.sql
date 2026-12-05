-- =====================================================
-- MIGRACION CONSOLIDADA DE ATENCION MEDICA
-- Fecha: 2026-12-02
-- Puntualidad, vencimiento, disponibilidad y traslapes.
-- No elimina registros ni incorpora datos de prueba.
-- Ejecutar sobre la base hospitalaria seleccionada.
-- =====================================================

SET NOCOUNT ON;

IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 54700, N'Seleccione la base de datos hospitalaria.', 1;

IF @@TRANCOUNT <> 0
    THROW 54701, N'Existen transacciones abiertas.', 1;

SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;

BEGIN TRY

    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.Citas', N'U') IS NULL
       OR OBJECT_ID(N'dbo.DisponibilidadMedicaSemanal', N'U') IS NULL
       OR OBJECT_ID(N'dbo.Empleados', N'U') IS NULL
        THROW 54702, N'Faltan tablas requeridas por la migracion.', 1;

    -- PROTECCION CONTRA ATENCIONES SIMULTANEAS.

    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.Citas')
          AND name = N'UX_Citas_Medico_EnAtencion'
    )
    BEGIN

        CREATE UNIQUE INDEX UX_Citas_Medico_EnAtencion
        ON dbo.Citas (EmpleadoId)
        WHERE Estado = N'EnAtencion';

    END;

-- OBJETO: dbo.usp_RegistrarLlegadaPaciente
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
                  r.Nombre_del_Rol = N''Administrador''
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

                IF @Ahora <
                   DATEADD(MINUTE, -15, @FechaHoraCita)
                    THROW 53018,
                        N''La llegada puede registrarse como maximo 15 minutos antes de la hora programada.'',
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

-- OBJETO: dbo.usp_IniciarAtencion
EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE [dbo].[usp_IniciarAtencion]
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
    DECLARE @HoraLlegada DATETIME2(0);
    DECLARE @HoraInicioAnterior DATETIME2(0);
    DECLARE @HoraFinAnterior DATETIME2(0);
    DECLARE @HoraInicio DATETIME2(0);

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION IniciarAtencion;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53020,
                N''No se ha identificado al usuario autenticado.'',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53021,
                N''El identificador de cita no es valido.'',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @HoraLlegada = HoraLlegada,
            @HoraInicioAnterior = HoraInicioAtencion,
            @HoraFinAnterior = HoraFinAtencion
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53022,
                N''La cita indicada no existe.'',
                1;

        -- 5. VALIDAR AUTORIZACION DEL ADMINISTRADOR O MEDICO ASIGNADO.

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
                  r.Nombre_del_Rol = N''Administrador''
                  OR
                  (
                      r.Nombre_del_Rol = N''Medico''
                      AND u.EmpleadoId = e.EmpleadoId
                  )
              )
        )
            THROW 53023,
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
            THROW 53024,
                N''El paciente no existe o se encuentra inactivo.'',
                1;

        -- 7. IMPEDIR INICIOS DUPLICADOS.

        IF @HoraInicioAnterior IS NOT NULL
            THROW 53025,
                N''La atencion medica ya fue iniciada.'',
                1;

        -- 8. VALIDAR ESTADO DE LA CITA.

        IF @Estado <> N''EnEspera''
            THROW 53026,
                N''Solo se permite iniciar citas en estado EnEspera.'',
                1;

        -- 9. VALIDAR REGISTRO DE LLEGADA.

        IF @HoraLlegada IS NULL
            THROW 53027,
                N''Primero debe registrarse la llegada del paciente.'',
                1;

        -- 10. VALIDAR QUE NO EXISTA UNA FINALIZACION.

        IF @HoraFinAnterior IS NOT NULL
            THROW 53028,
                N''La cita ya tiene una hora de finalizacion registrada.'',
                1;

        -- 11. OBTENER HORA DE INICIO.

        SET @HoraInicio = SYSDATETIME();

        IF @HoraInicio < @HoraLlegada
            THROW 53029,
                N''La hora de inicio no puede ser anterior a la llegada.'',
                1;



        -- IMPEDIR ATENCIONES SIMULTANEAS DEL MEDICO.

        IF EXISTS
        (
            SELECT 1
            FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
            WHERE EmpleadoId = @EmpleadoId
              AND CitaId <> @CitaId
              AND Estado = N''EnAtencion''
        )
            THROW 53030,
                N''El medico ya se encuentra atendiendo a otro paciente. Debe finalizar la atencion actual.'',
                1;

        -- 12. INICIAR ATENCION MEDICA.

        UPDATE dbo.Citas
        SET
            HoraInicioAtencion = @HoraInicio,
            Estado = N''EnAtencion''
        WHERE CitaId = @CitaId;

        -- 13. REGISTRAR AUDITORIA.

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
            N''INICIAR_ATENCION'',
            N''Citas'',
            CONVERT(NVARCHAR(100), @CitaId),
            N''Estado=EnEspera; HoraInicioAtencion=NULL'',
            CONCAT(
                N''Estado=EnAtencion; HoraInicioAtencion='',
                CONVERT(NVARCHAR(30), @HoraInicio, 126)
            ),
            N''usp_IniciarAtencion''
        );

        -- 14. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            @HoraLlegada AS HoraLlegada,
            @HoraInicio AS HoraInicioAtencion,
            N''EnAtencion'' AS Estado,
            N''Atencion iniciada correctamente'' AS Resultado;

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
            ROLLBACK TRANSACTION IniciarAtencion;

        -- 16. REGISTRAR BITACORA DE ERRORES.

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
                N''INICIAR_ATENCION'',
                N''usp_IniciarAtencion'',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N''Fallido''
            );
        END;

        THROW;

    END CATCH;
END;';

-- OBJETO: dbo.usp_ActualizarCitasVencidas
EXEC sys.sp_executesql N'
CREATE OR ALTER PROCEDURE dbo.usp_ActualizarCitasVencidas
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @Ahora DATETIME2(7);
    DECLARE @Cantidad INT = 0;

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    DECLARE @CitasVencidas TABLE
    (
        CitaId INT PRIMARY KEY,
        FechaHoraProgramada DATETIME2(0)
    );

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION ActualizarCitasVencidas;
            SET @PuntoGuardado = 1;
        END;

        -- 2. OBTENER FECHA Y HORA ACTUAL.

        SET @Ahora = SYSDATETIME();

        -- 3. ACTUALIZAR CITAS VENCIDAS.
        -- Solamente consultas y revisiones programadas
        -- que no tengan registrada la llegada.

        UPDATE dbo.Citas
        SET Estado = N''NoAsistio''

        OUTPUT
            INSERTED.CitaId,
            INSERTED.Fecha_Hora
        INTO @CitasVencidas
        (
            CitaId,
            FechaHoraProgramada
        )

        WHERE Estado = N''Programada''
          AND TipoCita IN (N''Consulta'', N''Revision'')
          AND HoraLlegada IS NULL
          AND Fecha_Hora < @Ahora;

        SET @Cantidad = @@ROWCOUNT;

        -- 4. REGISTRAR AUDITORIA INDIVIDUAL.
        -- UsuarioId NULL identifica una operacion
        -- automatica del sistema.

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
        SELECT
            NULL,
            N''MARCAR_NO_ASISTIO_AUTOMATICO'',
            N''Citas'',
            CONVERT(NVARCHAR(100), CitaId),
            N''Estado=Programada; HoraLlegada=NULL'',
            CONCAT(
                N''Estado=NoAsistio;'',
                N'' Motivo=Vencimiento de cita;'',
                N'' FechaHoraProgramada='',
                CONVERT(
                    NVARCHAR(30),
                    FechaHoraProgramada,
                    126
                ),
                N''; FechaHoraVerificacion='',
                CONVERT(NVARCHAR(30), @Ahora, 126)
            ),
            N''usp_ActualizarCitasVencidas''
        FROM @CitasVencidas;

        -- 5. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        -- 6. DEVOLVER RESULTADO.

        SELECT
            @Cantidad AS CitasActualizadas,
            @Ahora AS FechaHoraVerificacion;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            LEFT(ERROR_MESSAGE(), 2000);

        -- 7. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION ActualizarCitasVencidas;

        -- 8. REGISTRAR ERROR.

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
                NULL,
                N''ACTUALIZAR_CITAS_VENCIDAS'',
                N''usp_ActualizarCitasVencidas'',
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

-- OBJETO: dbo.TR_Citas_ProtegerHistorialMedico
EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_Citas_ProtegerHistorialMedico
ON dbo.Citas
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. PROTEGER HISTORIAL MEDICO.

    IF UPDATE(PacienteId) OR UPDATE(Estado)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.HistorialMedico AS h
                ON h.CitaId = i.CitaId
            WHERE h.PacienteId <> i.PacienteId
               OR i.Estado <> N''Atendida''
        )
        BEGIN
            THROW 51016,
                N''No se puede modificar la cita: existen registros de historial medico asociados que requieren el mismo paciente y estado Atendida.'',
                1;
        END;
    END;

    -- 2. PROTEGER PACIENTE Y MEDICO DE INCAPACIDADES.

    IF UPDATE(PacienteId) OR UPDATE(EmpleadoId)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.RecomendacionesReposo AS r
                ON r.CitaId = i.CitaId
            WHERE r.PacienteId <> i.PacienteId
               OR r.EmpleadoId <> i.EmpleadoId
        )
        BEGIN
            THROW 52103,
                N''No se puede modificar la cita: existen incapacidades vinculadas al paciente y medico originales.'',
                1;
        END;
    END;

    -- 3. PROTEGER ESTADO DE CITAS CON INCAPACIDADES.

    IF UPDATE(Estado)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.RecomendacionesReposo AS r
                ON r.CitaId = i.CitaId
            WHERE i.Estado <> N''Atendida''
        )
        BEGIN
            THROW 52104,
                N''No se puede cambiar el estado: la cita tiene incapacidades vinculadas y debe permanecer Atendida.'',
                1;
        END;
    END;

    -- 4. IMPEDIR CAMBIOS DE ESTADO EN CITAS ATENDIDAS.

    IF UPDATE(Estado)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d
                ON d.CitaId = i.CitaId
            WHERE d.Estado = N''Atendida''
              AND i.Estado <> N''Atendida''
        )
        BEGIN
            THROW 52105,
                N''No se puede cambiar el estado de una cita atendida.'',
                1;
        END;
    END;

    -- 5. IMPEDIR LA REACTIVACION DE CITAS PERDIDAS.
    -- Aplicar solamente a consultas y revisiones.

    IF UPDATE(Estado) OR UPDATE(TipoCita)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d
                ON d.CitaId = i.CitaId
            WHERE d.Estado = N''NoAsistio''
              AND d.TipoCita IN (N''Consulta'', N''Revision'')
              AND
              (
                  i.Estado <> N''NoAsistio''
                  OR i.TipoCita <> d.TipoCita
              )
        )
        BEGIN
            THROW 53420,
                N''No se puede reactivar una cita perdida por inasistencia. Debe registrarse una nueva cita.'',
                1;
        END;
    END;

END;
';

-- OBJETO: dbo.TR_Citas_ValidarDisponibilidadMedica
EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_Citas_ValidarDisponibilidadMedica
ON dbo.Citas
AFTER INSERT, UPDATE
AS
BEGIN

    SET NOCOUNT ON;

    -- =================================================
    -- 1. VALIDAR DISPONIBILIDAD MEDICA.
    -- CONSERVAR LAS VALIDACIONES EXISTENTES.
    -- =================================================

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i

        LEFT JOIN deleted AS d
            ON d.CitaId = i.CitaId

        LEFT JOIN dbo.Empleados AS e
            ON e.EmpleadoId = i.EmpleadoId

        WHERE i.TipoCita IN
        (
            N''Consulta'',
            N''Revision''
        )

        AND i.Estado IN
        (
            N''Programada'',
            N''EnEspera'',
            N''EnAtencion''
        )

        AND
        (
            d.CitaId IS NULL

            OR i.Fecha_Hora <> d.Fecha_Hora

            OR i.EmpleadoId <> d.EmpleadoId

            OR i.TipoCita <> d.TipoCita

            OR d.Estado NOT IN
            (
                N''Programada'',
                N''EnEspera'',
                N''EnAtencion''
            )
        )

        AND
        (
            e.EmpleadoId IS NULL

            OR e.Activo = 0

            OR e.EsMedico = 0

            OR e.DuracionCitaMin IS NULL

            OR e.DuracionCitaMin <= 0

            OR NOT EXISTS
            (
                SELECT 1
                FROM dbo.DisponibilidadMedicaSemanal AS h

                WHERE h.EmpleadoId = i.EmpleadoId

                  AND h.Activo = 1

                  -- Lunes = 1, domingo = 7.

                  AND h.DiaSemana =
                  (
                      (
                          (
                              DATEDIFF
                              (
                                  DAY,
                                  ''19000101'',
                                  CONVERT(DATE, i.Fecha_Hora)
                              ) % 7
                          ) + 7
                      ) % 7
                  ) + 1

                  -- Inicio dentro de la jornada.

                  AND CONVERT(TIME(0), i.Fecha_Hora)
                      >= h.HoraInicio

                  -- Finalizacion dentro de la jornada.

                  AND DATEDIFF
                  (
                      SECOND,
                      h.HoraInicio,
                      CONVERT(TIME(0), i.Fecha_Hora)
                  )
                  + (CONVERT(INT, e.DuracionCitaMin) * 60)

                  <= DATEDIFF
                  (
                      SECOND,
                      h.HoraInicio,
                      h.HoraFin
                  )

                  -- Respetar las franjas autorizadas.

                  AND DATEDIFF
                  (
                      SECOND,
                      h.HoraInicio,
                      CONVERT(TIME(0), i.Fecha_Hora)
                  )
                  %
                  NULLIF
                  (
                      CONVERT(INT, e.DuracionCitaMin) * 60,
                      0
                  ) = 0
            )
        )
    )
    BEGIN

        THROW 53910,
            N''La cita no cumple con la disponibilidad medica, la jornada laboral o las franjas horarias autorizadas.'',
            1;

    END;

    -- =================================================
    -- 2. IDENTIFICAR CITAS QUE REQUIEREN VALIDACION
    -- DE TRASLAPES.
    -- =================================================

    DECLARE @CitasAfectadas TABLE
    (
        CitaId INT PRIMARY KEY,
        PacienteId INT,
        EmpleadoId INT,
        FechaInicio DATETIME2(0),
        FechaFin DATETIME2(0)
    );

    INSERT INTO @CitasAfectadas
    (
        CitaId,
        PacienteId,
        EmpleadoId,
        FechaInicio,
        FechaFin
    )
    SELECT
        i.CitaId,
        i.PacienteId,
        i.EmpleadoId,
        i.Fecha_Hora,

        DATEADD
        (
            MINUTE,

            CASE
                WHEN e.DuracionCitaMin > 0
                    THEN e.DuracionCitaMin
                ELSE 1440
            END,

            i.Fecha_Hora
        )

    FROM inserted AS i

    LEFT JOIN deleted AS d
        ON d.CitaId = i.CitaId

    INNER JOIN dbo.Empleados AS e
        ON e.EmpleadoId = i.EmpleadoId

    WHERE i.TipoCita IN
    (
        N''Consulta'',
        N''Revision''
    )

    AND i.Estado IN
    (
        N''Programada'',
        N''EnEspera'',
        N''EnAtencion''
    )

    AND
    (
        d.CitaId IS NULL

        OR i.Fecha_Hora <> d.Fecha_Hora

        OR i.EmpleadoId <> d.EmpleadoId

        OR i.PacienteId <> d.PacienteId

        OR i.TipoCita <> d.TipoCita

        OR d.Estado NOT IN
        (
            N''Programada'',
            N''EnEspera'',
            N''EnAtencion''
        )
    );

    -- No revisar operaciones que no modifican
    -- la programacion de citas activas.

    IF NOT EXISTS
    (
        SELECT 1
        FROM @CitasAfectadas
    )
        RETURN;

    -- =================================================
    -- 3. IMPEDIR TRASLAPES DEL PACIENTE.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM @CitasAfectadas AS i

        INNER JOIN dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)
            ON c.PacienteId = i.PacienteId
           AND c.CitaId <> i.CitaId

        INNER JOIN dbo.Empleados AS e
            ON e.EmpleadoId = c.EmpleadoId

        WHERE c.Estado IN
        (
            N''Programada'',
            N''EnEspera'',
            N''EnAtencion''
        )

        AND c.Fecha_Hora < i.FechaFin

        AND DATEADD
        (
            MINUTE,

            CASE
                WHEN e.DuracionCitaMin > 0
                    THEN e.DuracionCitaMin
                ELSE 1440
            END,

            c.Fecha_Hora

        ) > i.FechaInicio
    )
    BEGIN

        THROW 53911,
            N''El paciente ya tiene otra cita activa con horario traslapado.'',
            1;

    END;

    -- =================================================
    -- 4. IMPEDIR TRASLAPES DEL MEDICO.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM @CitasAfectadas AS i

        INNER JOIN dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)
            ON c.EmpleadoId = i.EmpleadoId
           AND c.CitaId <> i.CitaId

        INNER JOIN dbo.Empleados AS e
            ON e.EmpleadoId = c.EmpleadoId

        WHERE c.Estado IN
        (
            N''Programada'',
            N''EnEspera'',
            N''EnAtencion''
        )

        AND c.Fecha_Hora < i.FechaFin

        AND DATEADD
        (
            MINUTE,

            CASE
                WHEN e.DuracionCitaMin > 0
                    THEN e.DuracionCitaMin
                ELSE 1440
            END,

            c.Fecha_Hora

        ) > i.FechaInicio
    )
    BEGIN

        THROW 53912,
            N''El medico ya tiene otra cita activa con horario traslapado.'',
            1;

    END;

END;
';

-- OBJETO: dbo.TR_Empleados_ProtegerHorariosMedicos
EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_Empleados_ProtegerHorariosMedicos
ON dbo.Empleados
AFTER UPDATE
AS
BEGIN

    SET NOCOUNT ON;

    -- Solo revisar columnas relacionadas
    -- con horarios y citas.

    IF NOT
    (
        UPDATE(EsMedico)
        OR UPDATE(Activo)
        OR UPDATE(DuracionCitaMin)
    )
        RETURN;

    -- =================================================
    -- 1. IMPEDIR QUITAR LA CONDICION DE MEDICO.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM inserted AS i

        INNER JOIN deleted AS d
            ON d.EmpleadoId = i.EmpleadoId

        WHERE d.EsMedico = 1
          AND i.EsMedico = 0

          AND
          (
              EXISTS
              (
                  SELECT 1
                  FROM dbo.HorariosMedicos AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )

              OR EXISTS
              (
                  SELECT 1
                  FROM dbo.DisponibilidadMedicaSemanal AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )
          )
    )
    BEGIN

        THROW 51403,
            N''No se puede quitar la condicion de medico mientras tenga horarios activos.'',
            1;

    END;

    -- =================================================
    -- 2. IMPEDIR DESACTIVAR MEDICO.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM inserted AS i

        INNER JOIN deleted AS d
            ON d.EmpleadoId = i.EmpleadoId

        WHERE d.Activo = 1
          AND i.Activo = 0

          AND
          (
              EXISTS
              (
                  SELECT 1
                  FROM dbo.HorariosMedicos AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )

              OR EXISTS
              (
                  SELECT 1
                  FROM dbo.DisponibilidadMedicaSemanal AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )
          )
    )
    BEGIN

        THROW 51404,
            N''No se puede desactivar un medico mientras tenga horarios medicos activos.'',
            1;

    END;

    -- =================================================
    -- 3. PROTEGER DURACION DE CITAS.
    -- CONSERVAR VALIDACION ORIGINAL APROBADA.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM inserted AS i

        INNER JOIN deleted AS d
            ON d.EmpleadoId = i.EmpleadoId

        INNER JOIN dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)
            ON c.EmpleadoId = i.EmpleadoId

        WHERE i.EsMedico = 1

          AND
          (
              i.DuracionCitaMin <> d.DuracionCitaMin

              OR
              (
                  i.DuracionCitaMin IS NULL
                  AND d.DuracionCitaMin IS NOT NULL
              )

              OR
              (
                  i.DuracionCitaMin IS NOT NULL
                  AND d.DuracionCitaMin IS NULL
              )
          )

          AND c.Fecha_Hora > SYSDATETIME()

          AND c.Estado IN
          (
              N''Programada'',
              N''EnEspera'',
              N''EnAtencion''
          )
    )
    BEGIN

        THROW 51407,
            N''No se puede cambiar la duracion mientras el medico tenga citas futuras pendientes.'',
            1;

    END;

END;
';

-- OBJETO: dbo.TR_DisponibilidadMedicaSemanal_ValidarBloques
EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_DisponibilidadMedicaSemanal_ValidarBloques
ON dbo.DisponibilidadMedicaSemanal
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Ahora DATETIME2(7) = SYSDATETIME();

    -- =================================================
    -- 1. VALIDAR MEDICO ACTIVO Y DURACION.
    -- =================================================

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i

        LEFT JOIN dbo.Empleados AS e
            WITH (UPDLOCK, HOLDLOCK)
            ON e.EmpleadoId = i.EmpleadoId

        WHERE i.Activo = 1

          AND
          (
              e.EmpleadoId IS NULL
              OR e.Activo = 0
              OR e.EsMedico = 0
              OR e.DuracionCitaMin IS NULL
              OR e.DuracionCitaMin <= 0
          )
    )
    BEGIN

        THROW 54410,
            N''Solo se permite registrar disponibilidad para medicos activos con una duracion de cita valida.'',
            1;

    END;

    -- =================================================
    -- 2. IMPEDIR TRASLAPES DE BLOQUES ACTIVOS.
    -- =================================================

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i

        INNER JOIN dbo.DisponibilidadMedicaSemanal AS h
            WITH (UPDLOCK, HOLDLOCK)
            ON h.EmpleadoId = i.EmpleadoId
           AND h.DiaSemana = i.DiaSemana
           AND h.BloqueId <> i.BloqueId

        WHERE i.Activo = 1
          AND h.Activo = 1

          AND i.HoraInicio < h.HoraFin
          AND i.HoraFin > h.HoraInicio
    )
    BEGIN

        THROW 54411,
            N''El medico ya tiene un bloque de disponibilidad activo con horario traslapado.'',
            1;

    END;

    -- =================================================
    -- 3. IDENTIFICAR BLOQUES MODIFICADOS O ELIMINADOS.
    -- =================================================

    DECLARE @BloquesAfectados TABLE
    (
        EmpleadoId INT,
        DiaSemana INT,

        PRIMARY KEY (EmpleadoId, DiaSemana)
    );

    INSERT INTO @BloquesAfectados
    (
        EmpleadoId,
        DiaSemana
    )
    SELECT DISTINCT
        d.EmpleadoId,
        d.DiaSemana

    FROM deleted AS d

    LEFT JOIN inserted AS i
        ON i.BloqueId = d.BloqueId

    WHERE d.Activo = 1

      AND
      (
          i.BloqueId IS NULL
          OR i.Activo = 0
          OR i.EmpleadoId <> d.EmpleadoId
          OR i.DiaSemana <> d.DiaSemana
          OR i.HoraInicio <> d.HoraInicio
          OR i.HoraFin <> d.HoraFin
      );

    -- =================================================
    -- 4. PROTEGER CITAS FUTURAS PENDIENTES.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)

        INNER JOIN dbo.Empleados AS e
            ON e.EmpleadoId = c.EmpleadoId

        INNER JOIN @BloquesAfectados AS b
            ON b.EmpleadoId = c.EmpleadoId

           AND b.DiaSemana =
           (
               (
                   (
                       DATEDIFF
                       (
                           DAY,
                           ''19000101'',
                           CONVERT(DATE, c.Fecha_Hora)
                       ) % 7
                   ) + 7
               ) % 7
           ) + 1

        WHERE c.Fecha_Hora >= @Ahora

          AND c.TipoCita IN
          (
              N''Consulta'',
              N''Revision''
          )

          AND c.Estado IN
          (
              N''Programada'',
              N''EnEspera'',
              N''EnAtencion''
          )

          -- Comprobar que la cita conserve al menos
          -- un bloque de disponibilidad valido.

          AND NOT EXISTS
          (
              SELECT 1

              FROM dbo.DisponibilidadMedicaSemanal AS h
                  WITH (UPDLOCK, HOLDLOCK)

              WHERE h.EmpleadoId = c.EmpleadoId
                AND h.DiaSemana = b.DiaSemana
                AND h.Activo = 1

                AND CONVERT(TIME(0), c.Fecha_Hora)
                    >= h.HoraInicio

                AND DATEDIFF
                (
                    SECOND,
                    h.HoraInicio,
                    CONVERT(TIME(0), c.Fecha_Hora)
                )
                + (CONVERT(INT, e.DuracionCitaMin) * 60)

                <= DATEDIFF
                (
                    SECOND,
                    h.HoraInicio,
                    h.HoraFin
                )

                AND DATEDIFF
                (
                    SECOND,
                    h.HoraInicio,
                    CONVERT(TIME(0), c.Fecha_Hora)
                )
                %
                NULLIF
                (
                    CONVERT(INT, e.DuracionCitaMin) * 60,
                    0
                ) = 0
          )
    )
    BEGIN

        THROW 54412,
            N''No se puede modificar o eliminar la disponibilidad porque existen citas futuras pendientes que quedarian fuera del horario medico.'',
            1;

    END;

END;
';


    COMMIT TRANSACTION;

    SELECT N'MIGRACION APLICADA CORRECTAMENTE' AS Resultado;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;

SELECT
    @@TRANCOUNT AS TransaccionesAbiertas;
