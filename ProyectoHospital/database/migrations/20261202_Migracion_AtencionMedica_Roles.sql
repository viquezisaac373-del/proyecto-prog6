-- Ampliar autorizacion de los cinco procedimientos de atencion medica.
-- Ejecutar DESPUES de 20261202_Migracion_AtencionMedica_Procedimientos.sql.
-- No modifica datos clinicos. Conserva las firmas y los codigos de error.
-- Administrador: cualquier cita con medico asignado activo.
-- Medico: solo citas propias. Ambos requieren usuario y rol activos.

USE [Hospital_DB4_Integracion];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;

IF @@TRANCOUNT <> 0
    THROW 53100, N'Ejecute esta migracion en una sesion sin transacciones abiertas.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.usp_RegistrarLlegadaPaciente', N'P') IS NULL
        THROW 53101, N'Falta el procedimiento usp_RegistrarLlegadaPaciente. Ejecute primero la migracion anterior.', 1;
    IF OBJECT_ID(N'dbo.usp_IniciarAtencion', N'P') IS NULL
        THROW 53101, N'Falta el procedimiento usp_IniciarAtencion. Ejecute primero la migracion anterior.', 1;
    IF OBJECT_ID(N'dbo.usp_RegistrarInformacionClinica', N'P') IS NULL
        THROW 53101, N'Falta el procedimiento usp_RegistrarInformacionClinica. Ejecute primero la migracion anterior.', 1;
    IF OBJECT_ID(N'dbo.usp_FinalizarAtencion', N'P') IS NULL
        THROW 53101, N'Falta el procedimiento usp_FinalizarAtencion. Ejecute primero la migracion anterior.', 1;
    IF OBJECT_ID(N'dbo.usp_ConsultarExpedienteClinico', N'P') IS NULL
        THROW 53101, N'Falta el procedimiento usp_ConsultarExpedienteClinico. Ejecute primero la migracion anterior.', 1;

    -- usp_RegistrarLlegadaPaciente
    EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE [dbo].[usp_RegistrarLlegadaPaciente]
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
    DECLARE @HoraLlegadaAnterior DATETIME2(0);
    DECLARE @HoraLlegada DATETIME2(0);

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
            @HoraLlegadaAnterior = HoraLlegada
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53012,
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

        IF @Estado <> N''Programada''
            THROW 53016,
                N''Solo se permite registrar llegadas de citas programadas.'',
                1;

        -- 9. REGISTRAR LLEGADA.

        SET @HoraLlegada = SYSDATETIME();

        UPDATE dbo.Citas
        SET
            HoraLlegada = @HoraLlegada,
            Estado = N''EnEspera''
        WHERE CitaId = @CitaId;

        -- 10. REGISTRAR AUDITORIA.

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

        -- 11. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            @HoraLlegada AS HoraLlegada,
            N''EnEspera'' AS Estado,
            N''Llegada registrada correctamente'' AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();
        DECLARE @Mensaje NVARCHAR(2000) =
            LEFT(ERROR_MESSAGE(), 2000);

        -- 12. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION RegistrarLlegada;

        -- 13. REGISTRAR ERROR FUERA DE LA TRANSACCION.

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
END;';

    -- usp_IniciarAtencion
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

    -- usp_RegistrarInformacionClinica
    EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE [dbo].[usp_RegistrarInformacionClinica]
    @CitaId INT,
    @Diagnostico NVARCHAR(MAX),
    @Observaciones NVARCHAR(MAX) = NULL,
    @ResultadosConsulta NVARCHAR(MAX) = NULL,
    @EnfermedadId INT = NULL,
    @RequiereControl BIT = 0,
    @FechaControlSugerida DATE = NULL,
    @IndicacionesControl NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N''UsuarioId''));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);
    DECLARE @DiagnosticoAnterior NVARCHAR(500);

    DECLARE @Accion NVARCHAR(100) =
        N''REGISTRAR_INFORMACION_CLINICA'';

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION InformacionClinica;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53040,
                N''No se ha identificado al usuario autenticado.'',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53041,
                N''El identificador de cita no es valido.'',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @DiagnosticoAnterior = Diagnostico
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53042,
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
            THROW 53043,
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
            THROW 53044,
                N''El paciente no existe o se encuentra inactivo.'',
                1;

        -- 7. VALIDAR ESTADO DE LA CITA.

        IF @Estado <> N''EnAtencion''
            THROW 53045,
                N''Solo se permite registrar informacion clinica durante la atencion.'',
                1;

        -- 8. LIMPIAR LOS CAMPOS DE TEXTO.

        SET @Diagnostico =
            NULLIF(LTRIM(RTRIM(@Diagnostico)), N'''');

        SET @Observaciones =
            NULLIF(LTRIM(RTRIM(@Observaciones)), N'''');

        SET @ResultadosConsulta =
            NULLIF(LTRIM(RTRIM(@ResultadosConsulta)), N'''');

        SET @IndicacionesControl =
            NULLIF(LTRIM(RTRIM(@IndicacionesControl)), N'''');

        -- 9. VALIDAR DIAGNOSTICO OBLIGATORIO.

        IF NULLIF(
            LTRIM(RTRIM(
                REPLACE(
                    REPLACE(
                        REPLACE(@Diagnostico, NCHAR(9), N'' ''),
                        NCHAR(10), N'' ''
                    ),
                    NCHAR(13), N'' ''
                )
            )), N''''
        ) IS NULL
            THROW 53046,
                N''El diagnostico es obligatorio.'',
                1;

        -- 10. VALIDAR LONGITUDES SIN TRUNCAR DATOS.

        IF DATALENGTH(@Diagnostico) > 1000
            THROW 53047,
                N''El diagnostico supera la longitud permitida.'',
                1;

        IF DATALENGTH(@Observaciones) > 2000
            THROW 53048,
                N''Las observaciones superan la longitud permitida.'',
                1;

        IF DATALENGTH(@ResultadosConsulta) > 2000
            THROW 53049,
                N''Los resultados superan la longitud permitida.'',
                1;

        IF DATALENGTH(@IndicacionesControl) > 1000
            THROW 53050,
                N''Las indicaciones superan la longitud permitida.'',
                1;

        -- 11. VALIDAR ENFERMEDAD, SI FUE SELECCIONADA.

        IF @EnfermedadId IS NOT NULL
           AND NOT EXISTS
           (
               SELECT 1
               FROM dbo.Enfermedades WITH (HOLDLOCK)
               WHERE EnfermedadId = @EnfermedadId
                 AND Activa = 1
           )
            THROW 53051,
                N''La enfermedad seleccionada no existe o esta inactiva.'',
                1;

        -- 12. VALIDAR INDICACIONES DE CONTROL.

        IF @RequiereControl IS NULL
            THROW 53052,
                N''Debe indicar si el paciente requiere control.'',
                1;

        IF @RequiereControl = 1
           AND @FechaControlSugerida IS NULL
            THROW 53053,
                N''Debe indicar una fecha de control.'',
                1;

        IF @RequiereControl = 1
           AND @FechaControlSugerida <
               CAST(SYSDATETIME() AS DATE)
            THROW 53054,
                N''La fecha de control no puede ser anterior al dia actual.'',
                1;

        IF @RequiereControl = 0
           AND
           (
               @FechaControlSugerida IS NOT NULL
               OR @IndicacionesControl IS NOT NULL
           )
            THROW 53055,
                N''No corresponde registrar indicaciones de control.'',
                1;

        -- 13. EVITAR ACTUALIZACIONES SIN CAMBIOS.

        IF NOT EXISTS
        (
            SELECT
                CONVERT(VARBINARY(MAX), Diagnostico),
                CONVERT(VARBINARY(MAX), Observaciones),
                CONVERT(VARBINARY(MAX), ResultadosConsulta),
                EnfermedadId,
                RequiereControl,
                FechaControlSugerida,
                CONVERT(VARBINARY(MAX), IndicacionesControl)
            FROM dbo.Citas
            WHERE CitaId = @CitaId

            EXCEPT

            SELECT
                CONVERT(VARBINARY(MAX), @Diagnostico),
                CONVERT(VARBINARY(MAX), @Observaciones),
                CONVERT(VARBINARY(MAX), @ResultadosConsulta),
                @EnfermedadId,
                @RequiereControl,
                @FechaControlSugerida,
                CONVERT(VARBINARY(MAX), @IndicacionesControl)
        )
        BEGIN

            IF @TransaccionPropia = 1
                COMMIT TRANSACTION;

            SELECT
                @CitaId AS CitaId,
                N''EnAtencion'' AS Estado,
                N''Sin cambios en la informacion clinica''
                    AS Resultado;

            RETURN;

        END;

        -- 14. IDENTIFICAR REGISTRO O ACTUALIZACION.

        IF @DiagnosticoAnterior IS NOT NULL
            SET @Accion =
                N''ACTUALIZAR_INFORMACION_CLINICA'';

        -- 15. GUARDAR INFORMACION CLINICA.

        UPDATE dbo.Citas
        SET
            Diagnostico = @Diagnostico,
            Observaciones = @Observaciones,
            ResultadosConsulta = @ResultadosConsulta,
            EnfermedadId = @EnfermedadId,
            RequiereControl = @RequiereControl,
            FechaControlSugerida = @FechaControlSugerida,
            IndicacionesControl = @IndicacionesControl
        WHERE CitaId = @CitaId;

        -- 16. REGISTRAR AUDITORIA.
        -- No copiar informacion clinica sensible.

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
            @Accion,
            N''Citas'',
            CONVERT(NVARCHAR(100), @CitaId),
            N''Estado=EnAtencion'',
            N''Informacion clinica guardada; Estado=EnAtencion'',
            N''usp_RegistrarInformacionClinica''
        );

        -- 17. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            N''EnAtencion'' AS Estado,
            N''Informacion clinica guardada correctamente''
                AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            CASE
                WHEN ERROR_NUMBER() BETWEEN 53040 AND 53055
                THEN LEFT(ERROR_MESSAGE(), 2000)
                ELSE N''Error interno al guardar informacion clinica.''
            END;

        -- 18. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION InformacionClinica;

        -- 19. REGISTRAR BITACORA DE ERRORES.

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
                @Accion,
                N''usp_RegistrarInformacionClinica'',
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

    -- usp_FinalizarAtencion
    EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE dbo.usp_FinalizarAtencion
    @CitaId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    -- Configuracion requerida por los indices filtrados.
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N''UsuarioId''));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);

    DECLARE @Diagnostico NVARCHAR(500);
    DECLARE @EnfermedadId INT;

    DECLARE @HoraLlegada DATETIME2(0);
    DECLARE @HoraInicioAtencion DATETIME2(0);
    DECLARE @HoraFinAnterior DATETIME2(0);
    DECLARE @HoraFinAtencion DATETIME2(0);

    DECLARE @RequiereControl BIT;
    DECLARE @FechaControlSugerida DATE;
    DECLARE @IndicacionesControl NVARCHAR(500);

    DECLARE @HistorialId INT;
    DECLARE @DescripcionEvolucion NVARCHAR(1000);

    DECLARE @EpisodioId INT;
    DECLARE @EpisodioCreado BIT = 0;

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION FinalizarAtencion;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53070,
                N''No se ha identificado al usuario autenticado.'',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53071,
                N''El identificador de cita no es valido.'',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @Diagnostico = Diagnostico,
            @EnfermedadId = EnfermedadId,
            @HoraLlegada = HoraLlegada,
            @HoraInicioAtencion = HoraInicioAtencion,
            @HoraFinAnterior = HoraFinAtencion,
            @RequiereControl = RequiereControl,
            @FechaControlSugerida = FechaControlSugerida,
            @IndicacionesControl = IndicacionesControl
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53072,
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
            THROW 53073,
                N''El usuario no esta autorizado para gestionar esta cita.'',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (UPDLOCK, HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53074,
                N''El paciente no existe o se encuentra inactivo.'',
                1;

        -- 7. IMPEDIR FINALIZACIONES DUPLICADAS.

        IF @Estado = N''Atendida''
           OR @HoraFinAnterior IS NOT NULL
            THROW 53075,
                N''La atencion medica ya fue finalizada.'',
                1;

        -- 8. VALIDAR ESTADO DE LA CITA.

        IF @Estado <> N''EnAtencion''
            THROW 53076,
                N''Solo se permite finalizar citas en estado EnAtencion.'',
                1;

        -- 9. VALIDAR DIAGNOSTICO OBLIGATORIO.

        IF NULLIF(
            LTRIM(RTRIM(
                REPLACE(
                    REPLACE(
                        REPLACE(@Diagnostico, NCHAR(9), N'' ''),
                        NCHAR(10), N'' ''
                    ),
                    NCHAR(13), N'' ''
                )
            )), N''''
        ) IS NULL
            THROW 53077,
                N''Debe registrar un diagnostico antes de finalizar.'',
                1;

        -- 10. VALIDAR HORAS DE LLEGADA E INICIO.

        IF @HoraLlegada IS NULL
           OR @HoraInicioAtencion IS NULL
            THROW 53078,
                N''La cita no tiene registrada la llegada o el inicio.'',
                1;

        -- 11. VALIDAR ORDEN CRONOLOGICO.

        SET @HoraFinAtencion = SYSDATETIME();

        IF @HoraInicioAtencion < @HoraLlegada
           OR @HoraFinAtencion < @HoraInicioAtencion
            THROW 53079,
                N''Las horas de atencion presentan un orden incorrecto.'',
                1;

        -- 12. VALIDAR ENFERMEDAD SELECCIONADA.

        IF @EnfermedadId IS NOT NULL
           AND NOT EXISTS
           (
               SELECT 1
               FROM dbo.Enfermedades WITH (HOLDLOCK)
               WHERE EnfermedadId = @EnfermedadId
                 AND Activa = 1
           )
            THROW 53080,
                N''La enfermedad seleccionada no existe o esta inactiva.'',
                1;

        -- 13. VALIDAR INFORMACION DE CONTROL.

        IF @RequiereControl = 1
           AND @FechaControlSugerida IS NULL
            THROW 53081,
                N''Debe indicar una fecha de control.'',
                1;

        IF @RequiereControl = 1
           AND @FechaControlSugerida <
               CONVERT(DATE, @HoraFinAtencion)
            THROW 53082,
                N''La fecha de control no puede ser anterior a la finalizacion.'',
                1;

        IF @RequiereControl = 0
           AND
           (
               @FechaControlSugerida IS NOT NULL
               OR @IndicacionesControl IS NOT NULL
           )
            THROW 53083,
                N''La informacion de control es inconsistente.'',
                1;

        -- 14. IMPEDIR EVOLUCIONES DUPLICADAS.

        IF EXISTS
        (
            SELECT 1
            FROM dbo.HistorialMedico WITH (UPDLOCK, HOLDLOCK)
            WHERE CitaId = @CitaId
              AND TipoRegistro = N''Evolucion''
        )
            THROW 53084,
                N''La cita ya tiene un registro de evolucion medica.'',
                1;

        -- 15. FINALIZAR ATENCION MEDICA.

        UPDATE dbo.Citas
        SET
            Estado = N''Atendida'',
            HoraFinAtencion = @HoraFinAtencion
        WHERE CitaId = @CitaId
          AND Estado = N''EnAtencion'';

        IF @@ROWCOUNT <> 1
            THROW 53085,
                N''No se pudo finalizar la atencion medica.'',
                1;

        -- 16. REGISTRAR EVOLUCION EN EL HISTORIAL.
        -- La cita debe estar Atendida antes de insertar.

        SET @DescripcionEvolucion =
            CONCAT(
                N''Evolucion de consulta. Diagnostico: '',
                @Diagnostico
            );

        INSERT INTO dbo.HistorialMedico
        (
            PacienteId,
            CitaId,
            TipoRegistro,
            Descripcion
        )
        VALUES
        (
            @PacienteId,
            @CitaId,
            N''Evolucion'',
            @DescripcionEvolucion
        );

        SET @HistorialId =
            CONVERT(INT, SCOPE_IDENTITY());

        -- 17. REGISTRAR EPISODIO DE ENFERMEDAD.

        IF @EnfermedadId IS NOT NULL
        BEGIN

            -- Buscar un episodio activo existente.

            SELECT @EpisodioId = EpisodioId
            FROM dbo.PacientesEnfermedades
                WITH (UPDLOCK, HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND EnfermedadId = @EnfermedadId
              AND Activa = 1;

            -- Crear episodio solamente cuando no exista
            -- otro episodio activo de la misma enfermedad.

            IF @EpisodioId IS NULL
            BEGIN

                INSERT INTO dbo.PacientesEnfermedades
                (
                    PacienteId,
                    EnfermedadId,
                    FechaIdentificacion,
                    Activa
                )
                VALUES
                (
                    @PacienteId,
                    @EnfermedadId,
                    CONVERT(DATE, @HoraFinAtencion),
                    1
                );

                SET @EpisodioId =
                    CONVERT(INT, SCOPE_IDENTITY());

                SET @EpisodioCreado = 1;

            END;

        END;

        -- 18. AUDITORIA DE FINALIZACION.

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
            N''FINALIZAR_ATENCION'',
            N''Citas'',
            CONVERT(NVARCHAR(100), @CitaId),
            N''Estado=EnAtencion; HoraFinAtencion=NULL'',
            CONCAT(
                N''Estado=Atendida; HoraFinAtencion='',
                CONVERT(NVARCHAR(30), @HoraFinAtencion, 126)
            ),
            N''usp_FinalizarAtencion''
        );

        -- 19. AUDITORIA DEL HISTORIAL MEDICO.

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
            N''REGISTRAR_EVOLUCION_MEDICA'',
            N''HistorialMedico'',
            CONVERT(NVARCHAR(100), @HistorialId),
            NULL,
            CONCAT(
                N''TipoRegistro=Evolucion; CitaId='',
                @CitaId
            ),
            N''usp_FinalizarAtencion''
        );

        -- 20. AUDITORIA DEL NUEVO EPISODIO.
        -- No generar auditoria si se reutiliza uno existente.

        IF @EpisodioCreado = 1
        BEGIN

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
                N''REGISTRAR_EPISODIO_ENFERMEDAD'',
                N''PacientesEnfermedades'',
                CONVERT(NVARCHAR(100), @EpisodioId),
                NULL,
                N''Episodio registrado; Activa=1'',
                N''usp_FinalizarAtencion''
            );

        END;

        -- 21. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        -- 22. DEVOLVER RESULTADO.

        SELECT
            @CitaId AS CitaId,
            @PacienteId AS PacienteId,
            @HoraLlegada AS HoraLlegada,
            @HoraInicioAtencion AS HoraInicioAtencion,
            @HoraFinAtencion AS HoraFinAtencion,
            N''Atendida'' AS Estado,
            @HistorialId AS HistorialId,
            @EpisodioId AS EpisodioId,
            @EpisodioCreado AS EpisodioCreado,
            @RequiereControl AS RequiereControl,
            @FechaControlSugerida AS FechaControlSugerida,
            N''Atencion medica finalizada correctamente''
                AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            CASE
                WHEN ERROR_NUMBER() BETWEEN 53070 AND 53085
                THEN LEFT(ERROR_MESSAGE(), 2000)
                ELSE N''Error interno al finalizar la atencion medica.''
            END;

        -- 23. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION FinalizarAtencion;

        -- 24. REGISTRAR BITACORA DE ERRORES.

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
                N''FINALIZAR_ATENCION'',
                N''usp_FinalizarAtencion'',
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

    -- usp_ConsultarExpedienteClinico
    EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE dbo.usp_ConsultarExpedienteClinico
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

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION ConsultarExpediente;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53090,
                N''No se ha identificado al usuario autenticado.'',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53091,
                N''El identificador de cita no es valido.'',
                1;

        -- 4. OBTENER DATOS DE LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado
        FROM dbo.Citas WITH (HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53092,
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
            THROW 53093,
                N''El usuario no esta autorizado para consultar este expediente.'',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53094,
                N''El paciente no existe o se encuentra inactivo.'',
                1;

        -- 7. VALIDAR ESTADO DE LA CITA.

        IF @Estado NOT IN
        (
            N''Programada'',
            N''EnEspera'',
            N''EnAtencion''
        )
            THROW 53095,
                N''La cita no se encuentra habilitada para consultar el expediente.'',
                1;

        -- 8. OBTENER DATOS DEL PACIENTE.

        SELECT
            p.PacienteId,
            p.Nombre,
            p.Apellidos,
            p.TipoSangre,
            p.Activo
        INTO #ExpedientePaciente
        FROM dbo.Pacientes AS p WITH (HOLDLOCK)
        WHERE p.PacienteId = @PacienteId;

        -- 9. OBTENER HISTORIAL MEDICO.

        SELECT
            h.HistorialId,
            h.PacienteId,
            h.CitaId,
            h.NacimientoId,
            h.TipoRegistro,
            h.Descripcion,
            h.FechaRegistro
        INTO #ExpedienteHistorial
        FROM dbo.HistorialMedico AS h WITH (HOLDLOCK)
        WHERE h.PacienteId = @PacienteId;

        -- 10. OBTENER CONSULTAS MEDICAS ANTERIORES.

        SELECT
            c.CitaId,
            c.PacienteId,
            c.EmpleadoId,

            CONCAT(e.Nombre, N'' '', e.Apellidos)
                AS Medico,

            c.Fecha_Hora,
            c.TipoCita,
            c.Motivo,
            c.Estado,
            c.HoraLlegada,
            c.HoraInicioAtencion,
            c.HoraFinAtencion,
            c.Diagnostico,
            c.Observaciones,
            c.ResultadosConsulta,
            c.EnfermedadId,

            enf.Nombre AS Enfermedad,

            c.RequiereControl,
            c.FechaControlSugerida,
            c.IndicacionesControl

        INTO #ExpedienteConsultas

        FROM dbo.Citas AS c WITH (HOLDLOCK)

        INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
            ON e.EmpleadoId = c.EmpleadoId

        LEFT JOIN dbo.Enfermedades AS enf WITH (HOLDLOCK)
            ON enf.EnfermedadId = c.EnfermedadId

        WHERE c.PacienteId = @PacienteId
          AND c.Estado = N''Atendida'';

        -- 11. OBTENER EPISODIOS DE ENFERMEDADES.

        SELECT
            pe.EpisodioId,
            pe.PacienteId,
            pe.EnfermedadId,

            enf.Nombre AS Enfermedad,
            enf.CodigoCIE10,

            pe.FechaIdentificacion,
            pe.Activa,

            CASE
                WHEN pe.Activa = 1
                THEN N''Activa''
                ELSE N''Inactiva''
            END AS Estado

        INTO #ExpedienteEnfermedades

        FROM dbo.PacientesEnfermedades AS pe
            WITH (HOLDLOCK)

        INNER JOIN dbo.Enfermedades AS enf
            WITH (HOLDLOCK)
            ON enf.EnfermedadId = pe.EnfermedadId

        WHERE pe.PacienteId = @PacienteId;

        -- 12. REGISTRAR AUDITORIA DE CONSULTA.
        -- No almacenar informacion clinica sensible.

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
            N''CONSULTAR_EXPEDIENTE_CLINICO'',
            N''Pacientes'',
            CONVERT(NVARCHAR(100), @PacienteId),
            NULL,
            CONCAT(
                N''Expediente consultado; CitaId='',
                @CitaId
            ),
            N''usp_ConsultarExpedienteClinico''
        );

        -- 13. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        -- 14. DEVOLVER DATOS DEL PACIENTE.

        SELECT *
        FROM #ExpedientePaciente;

        -- 15. DEVOLVER HISTORIAL MEDICO.

        SELECT *
        FROM #ExpedienteHistorial
        ORDER BY FechaRegistro DESC, HistorialId DESC;

        -- 16. DEVOLVER CONSULTAS ANTERIORES.

        SELECT *
        FROM #ExpedienteConsultas
        ORDER BY HoraFinAtencion DESC, CitaId DESC;

        -- 17. DEVOLVER EPISODIOS DE ENFERMEDADES.

        SELECT *
        FROM #ExpedienteEnfermedades
        ORDER BY
            Activa DESC,
            FechaIdentificacion DESC,
            EpisodioId DESC;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            CASE
                WHEN ERROR_NUMBER() BETWEEN 53090 AND 53095
                THEN LEFT(ERROR_MESSAGE(), 2000)
                ELSE N''Error interno al consultar el expediente clinico.''
            END;

        -- 18. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION ConsultarExpediente;

        -- 19. REGISTRAR BITACORA DE ERRORES.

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
                N''CONSULTAR_EXPEDIENTE_CLINICO'',
                N''usp_ConsultarExpedienteClinico'',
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

    COMMIT TRANSACTION;
    SELECT N'APROBADO: cinco procedimientos actualizados' AS Resultado;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT
    o.name AS Procedimiento,
    CASE WHEN m.definition LIKE N'%r.Nombre_del_Rol = N''Administrador''%'
              AND m.definition LIKE N'%u.EmpleadoId = e.EmpleadoId%'
         THEN N'SI' ELSE N'NO' END AS AutorizacionAmpliada,
    o.modify_date AS FechaModificacion
FROM sys.objects AS o
INNER JOIN sys.sql_modules AS m ON m.object_id = o.object_id
WHERE o.schema_id = SCHEMA_ID(N'dbo')
  AND o.name IN (
      N'usp_RegistrarLlegadaPaciente',
      N'usp_IniciarAtencion',
      N'usp_RegistrarInformacionClinica',
      N'usp_FinalizarAtencion',
      N'usp_ConsultarExpedienteClinico'
  )
ORDER BY o.name;

SELECT @@TRANCOUNT AS TransaccionesAbiertas,
       SESSION_CONTEXT(N'UsuarioId') AS ContextoUsuario;
GO
