-- 20261205_Migracion_Emergencias.sql
-- Hospinomenal | Modulo de emergencias
-- Ejecutar en la base de integracion seleccionada en SSMS, con respaldo previo.
-- No contiene datos de QA. No modifica horarios, roles ni datos clinicos existentes.
-- Migracion de una sola aplicacion: si ya existen las columnas o la tabla nueva,
-- se detiene sin realizar cambios; revisar el estado antes de reintentar.
-- IMPORTANTE: comparar los objetos compartidos con develop antes de publicar.
-- usp_ReagendarCita utiliza DisponibilidadMedicaSemanal, igual que la aplicacion MVC.
-- Conserva las demas validaciones de QA.

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
    THROW 59001, N'Seleccione la base de datos del hospital.', 1;
IF @@TRANCOUNT <> 0
    THROW 59002, N'Existen transacciones abiertas.', 1;

IF OBJECT_ID(N'dbo.Citas', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Pacientes', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Empleados', N'U') IS NULL
   OR OBJECT_ID(N'dbo.Usuarios', N'U') IS NULL
   OR OBJECT_ID(N'dbo.SeguimientosCitas', N'U') IS NULL
   OR OBJECT_ID(N'dbo.ReagendamientosCitas', N'U') IS NULL
   OR OBJECT_ID(N'dbo.DisponibilidadMedicaSemanal', N'U') IS NULL
   OR COL_LENGTH(N'dbo.DisponibilidadMedicaSemanal', N'EmpleadoId') IS NULL
   OR COL_LENGTH(N'dbo.DisponibilidadMedicaSemanal', N'DiaSemana') IS NULL
   OR COL_LENGTH(N'dbo.DisponibilidadMedicaSemanal', N'Activo') IS NULL
   OR COL_LENGTH(N'dbo.DisponibilidadMedicaSemanal', N'HoraInicio') IS NULL
   OR COL_LENGTH(N'dbo.DisponibilidadMedicaSemanal', N'HoraFin') IS NULL
   OR OBJECT_ID(N'dbo.BitacoraAuditoria', N'U') IS NULL
   OR OBJECT_ID(N'dbo.BitacoraNotificaciones', N'U') IS NULL
   OR COL_LENGTH(N'dbo.ReagendamientosCitas', N'CitaPrioritariaId') IS NULL
   OR COL_LENGTH(N'dbo.BitacoraNotificaciones', N'UsuarioDestinoId') IS NULL
   OR COL_LENGTH(N'dbo.BitacoraNotificaciones', N'FechaLectura') IS NULL
    THROW 59003, N'Faltan estructuras previas del proyecto. Revise las migraciones anteriores.', 1;

IF COL_LENGTH(N'dbo.Citas', N'Triaje') IS NOT NULL
   OR COL_LENGTH(N'dbo.Citas', N'DiagnosticoPreliminar') IS NOT NULL
   OR COL_LENGTH(N'dbo.Citas', N'TratamientoEmergencia') IS NOT NULL
   OR OBJECT_ID(N'dbo.DocumentosEmergencias') IS NOT NULL
    THROW 59004, N'La ampliacion ya existe total o parcialmente. No se sobrescribira.', 1;

IF OBJECT_ID(N'dbo.TR_Citas_ProtegerSeguimientos', N'TR') IS NULL
    THROW 59005, N'Falta el trigger original de seguimientos.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    ALTER TABLE dbo.Citas ADD
        Triaje NVARCHAR(10) NULL,
        DiagnosticoPreliminar NVARCHAR(500) NULL,
        TratamientoEmergencia NVARCHAR(1000) NULL;

    EXEC sys.sp_executesql N'
ALTER TABLE dbo.Citas WITH CHECK ADD CONSTRAINT CK_Citas_Triaje
CHECK (Triaje IS NULL OR Triaje IN (N''Rojo'', N''Naranja'', N''Amarillo'', N''Verde'', N''Azul''));

ALTER TABLE dbo.Citas WITH CHECK ADD CONSTRAINT CK_Citas_DatosEmergencia
CHECK (TipoCita = N''Emergencia'' OR (Triaje IS NULL AND DiagnosticoPreliminar IS NULL AND TratamientoEmergencia IS NULL));

ALTER TABLE dbo.Citas WITH CHECK ADD CONSTRAINT CK_Citas_DiagnosticoPreliminar
CHECK (DiagnosticoPreliminar IS NULL OR NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(DiagnosticoPreliminar, NCHAR(9), N'' ''), NCHAR(10), N'' ''), NCHAR(13), N'' ''))), N'''') IS NOT NULL);

ALTER TABLE dbo.Citas WITH CHECK ADD CONSTRAINT CK_Citas_TratamientoEmergencia
CHECK (TratamientoEmergencia IS NULL OR NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(TratamientoEmergencia, NCHAR(9), N'' ''), NCHAR(10), N'' ''), NCHAR(13), N'' ''))), N'''') IS NOT NULL);
    ';

    EXEC sys.sp_executesql N'
CREATE TABLE dbo.DocumentosEmergencias
(
    DocumentoId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DocumentosEmergencias PRIMARY KEY,
    CitaId INT NOT NULL CONSTRAINT FK_DocumentosEmergencias_Citas REFERENCES dbo.Citas(CitaId),
    UsuarioRegistroId INT NOT NULL CONSTRAINT FK_DocumentosEmergencias_Usuarios REFERENCES dbo.Usuarios(UsuarioId),
    NombreArchivo NVARCHAR(255) NOT NULL CONSTRAINT CK_DocumentosEmergencias_Nombre CHECK (LEN(LTRIM(RTRIM(NombreArchivo))) > 0),
    TipoContenido NVARCHAR(100) NOT NULL CONSTRAINT CK_DocumentosEmergencias_Tipo CHECK (TipoContenido IN (N''application/pdf'', N''image/jpeg'', N''image/png'')),
    Contenido VARBINARY(MAX) NOT NULL CONSTRAINT CK_DocumentosEmergencias_Tamano CHECK (DATALENGTH(Contenido) BETWEEN 1 AND 5242880),
    FechaRegistro DATETIME2(6) NOT NULL CONSTRAINT DF_DocumentosEmergencias_Fecha DEFAULT SYSDATETIME(),
    Activo BIT NOT NULL CONSTRAINT DF_DocumentosEmergencias_Activo DEFAULT (1),
    MotivoDesactivacion NVARCHAR(500) NULL,
    CONSTRAINT CK_DocumentosEmergencias_Desactivacion CHECK
    ((Activo = 1 AND MotivoDesactivacion IS NULL) OR (Activo = 0 AND MotivoDesactivacion IS NOT NULL AND LEN(LTRIM(RTRIM(MotivoDesactivacion))) > 0))
);
CREATE INDEX IX_DocumentosEmergencias_CitaId ON dbo.DocumentosEmergencias(CitaId, Activo);
    ';

    EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_Citas_ProtegerSeguimientos
ON dbo.Citas AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(PacienteId)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM dbo.SeguimientosCitas AS sc
            INNER JOIN dbo.Citas AS origen ON origen.CitaId = sc.CitaOrigenId
            INNER JOIN dbo.Citas AS seguimiento ON seguimiento.CitaId = sc.CitaSeguimientoId
            WHERE origen.PacienteId <> seguimiento.PacienteId
              AND (sc.CitaOrigenId IN (SELECT CitaId FROM inserted)
                   OR sc.CitaSeguimientoId IN (SELECT CitaId FROM inserted))
        ) THROW 51015, N''No se puede cambiar el paciente: existen seguimientos incompatibles.'', 1;
    END;
    IF UPDATE(TipoCita)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted AS i INNER JOIN deleted AS d ON d.CitaId = i.CitaId
            INNER JOIN dbo.ReagendamientosCitas AS r WITH (UPDLOCK, HOLDLOCK) ON r.CitaPrioritariaId = i.CitaId
            WHERE d.TipoCita = N''Emergencia'' AND i.TipoCita <> N''Emergencia''
        ) THROW 51504, N''No se puede cambiar el tipo de una emergencia vinculada a un reagendamiento.'', 1;
    END;
    IF UPDATE(TipoCita)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i INNER JOIN deleted d ON d.CitaId = i.CitaId
            INNER JOIN dbo.DocumentosEmergencias doc WITH (UPDLOCK, HOLDLOCK) ON doc.CitaId = i.CitaId
            WHERE d.TipoCita = N''Emergencia'' AND i.TipoCita <> N''Emergencia''
        ) THROW 51607, N''No se puede cambiar el tipo de una emergencia con documentos asociados.'', 1;
    END;
    IF UPDATE(PacienteId)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i INNER JOIN deleted d ON d.CitaId = i.CitaId
            INNER JOIN dbo.DocumentosEmergencias doc WITH (UPDLOCK, HOLDLOCK) ON doc.CitaId = i.CitaId
            WHERE i.PacienteId <> d.PacienteId
        ) THROW 51608, N''No se puede cambiar el paciente de una emergencia con documentos asociados.'', 1;
    END;
END;
    ';

    EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_ReagendamientosCitas_ValidarPrioridad
ON dbo.ReagendamientosCitas AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        INNER JOIN dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK) ON c.CitaId = i.CitaPrioritariaId
        WHERE i.CitaPrioritariaId IS NOT NULL AND c.TipoCita <> N''Emergencia''
    ) THROW 51503, N''La cita prioritaria debe ser de tipo Emergencia.'', 1;
END;
    ';

    EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_DocumentosEmergencias_Validar
ON dbo.DocumentosEmergencias AFTER INSERT, UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @UsuarioId INT = TRY_CONVERT(INT, SESSION_CONTEXT(N''UsuarioId''));
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.DocumentoId = d.DocumentoId WHERE i.DocumentoId IS NULL)
        THROW 51601, N''No se permite eliminar documentos de emergencias.'', 1;
    IF EXISTS (SELECT 1 FROM inserted i INNER JOIN dbo.Citas c WITH (UPDLOCK, HOLDLOCK) ON c.CitaId = i.CitaId WHERE c.TipoCita <> N''Emergencia'')
        THROW 51602, N''Solo se permiten documentos asociados a emergencias.'', 1;
    IF EXISTS (SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.DocumentoId IS NULL AND i.Activo = 0)
        THROW 51603, N''Los documentos deben registrarse como activos.'', 1;
    IF EXISTS (SELECT 1 FROM inserted i INNER JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.Activo = 0)
        THROW 51604, N''No se permite modificar ni reactivar documentos desactivados.'', 1;
    IF EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF UPDATE(CitaId) OR UPDATE(UsuarioRegistroId) OR UPDATE(NombreArchivo)
           OR UPDATE(TipoContenido) OR UPDATE(Contenido) OR UPDATE(FechaRegistro)
            THROW 51605, N''No se permite modificar el documento original.'', 1;
    END;
    IF EXISTS (SELECT 1 FROM inserted WHERE Activo = 0 AND NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(MotivoDesactivacion, NCHAR(9), N'' ''), NCHAR(10), N'' ''), NCHAR(13), N'' ''))), N'''') IS NULL)
        THROW 51606, N''Debe indicar un motivo de desactivacion valido.'', 1;

    INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto, FechaHora)
    SELECT COALESCE(@UsuarioId, i.UsuarioRegistroId), N''INSERT'', N''DocumentosEmergencias'', CONVERT(NVARCHAR(100), i.DocumentoId), NULL,
        (SELECT i.DocumentoId, i.CitaId, i.NombreArchivo, i.TipoContenido, DATALENGTH(i.Contenido) AS TamanoBytes,
                i.UsuarioRegistroId, i.FechaRegistro, i.Activo FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        N''TR_DocumentosEmergencias_Validar'', SYSDATETIME()
    FROM inserted i LEFT JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.DocumentoId IS NULL;

    INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto, FechaHora)
    SELECT @UsuarioId, N''DESACTIVAR'', N''DocumentosEmergencias'', CONVERT(NVARCHAR(100), i.DocumentoId),
        (SELECT d.DocumentoId, d.CitaId, d.Activo, d.MotivoDesactivacion FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER),
        (SELECT i.DocumentoId, i.CitaId, i.Activo, i.MotivoDesactivacion FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER),
        N''TR_DocumentosEmergencias_Validar'', SYSDATETIME()
    FROM inserted i INNER JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.Activo = 1 AND i.Activo = 0;
END;
    ';

    EXEC sys.sp_executesql N'
CREATE OR ALTER PROCEDURE dbo.usp_ConvertirCitaAEmergencia
    @CitaId INT,
    @Motivo NVARCHAR(500),
    @UsuarioId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @TipoAnterior NVARCHAR(30);
    DECLARE @EstadoActual NVARCHAR(30);
    BEGIN TRY
        IF NULLIF(LTRIM(RTRIM(@Motivo)), N'''') IS NULL
            THROW 51070, N''El motivo del cambio es obligatorio.'', 1;
        BEGIN TRANSACTION;
        SELECT @TipoAnterior = TipoCita, @EstadoActual = Estado
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaId;
        IF @TipoAnterior IS NULL THROW 51071, N''La cita indicada no existe.'', 1;
        IF @TipoAnterior = N''Emergencia'' THROW 51072, N''La cita ya esta registrada como emergencia.'', 1;
        IF @EstadoActual NOT IN (N''Programada'', N''EnEspera'', N''EnAtencion'')
            THROW 51073, N''El estado de la cita no permite este cambio.'', 1;
        UPDATE dbo.Citas SET TipoCita = N''Emergencia'' WHERE CitaId = @CitaId;
        INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
        VALUES (@UsuarioId, N''CAMBIO_A_EMERGENCIA'', N''Citas'', CONVERT(NVARCHAR(100), @CitaId),
            CONCAT(N''TipoCita='', @TipoAnterior), CONCAT(N''TipoCita=Emergencia; Motivo='', LTRIM(RTRIM(@Motivo))), N''usp_ConvertirCitaAEmergencia'');
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
    ';

    EXEC sys.sp_executesql N'
CREATE OR ALTER PROCEDURE dbo.usp_ReagendarCita
    @CitaId INT,
    @FechaHoraNueva DATETIME2,
    @Motivo NVARCHAR(MAX),
    @UsuarioId INT = NULL,
    @CitaPrioritariaId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF @CitaId IS NULL THROW 51030, N''El identificador de cita es obligatorio.'', 1;
        IF @FechaHoraNueva IS NULL THROW 51031, N''La fecha nueva es obligatoria.'', 1;
        IF @Motivo IS NULL OR LEN(LTRIM(RTRIM(@Motivo))) = 0 THROW 51032, N''El motivo es obligatorio.'', 1;
        IF @FechaHoraNueva <= SYSDATETIME() THROW 51081, N''No se permite reagendar al pasado.'', 1;
        IF @CitaPrioritariaId IS NOT NULL
        BEGIN
            IF @CitaPrioritariaId = @CitaId THROW 51501, N''Una cita no puede ser su propia cita prioritaria.'', 1;
            IF NOT EXISTS (SELECT 1 FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaPrioritariaId)
                THROW 51502, N''La cita prioritaria no existe.'', 1;
            IF NOT EXISTS (SELECT 1 FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaPrioritariaId AND TipoCita = N''Emergencia'')
                THROW 51503, N''La cita prioritaria debe ser de tipo Emergencia.'', 1;
        END;
        DECLARE @FechaAnterior DATETIME2(0);
        DECLARE @PacienteId INT;
        DECLARE @EmpleadoId INT;
        DECLARE @Estado NVARCHAR(30);
        SELECT @FechaAnterior = Fecha_Hora, @PacienteId = PacienteId, @EmpleadoId = EmpleadoId, @Estado = Estado
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaId;
        IF @FechaAnterior IS NULL THROW 51033, N''La cita no existe.'', 1;
        IF @FechaAnterior = @FechaHoraNueva THROW 51034, N''La fecha debe ser diferente.'', 1;
        IF @Estado <> N''Programada'' THROW 51035, N''Solo se reagendan citas programadas.'', 1;
        DECLARE @Duracion SMALLINT;
        DECLARE @Activo BIT;
        DECLARE @EsMedico BIT;
        SELECT @Duracion = DuracionCitaMin, @Activo = Activo, @EsMedico = EsMedico FROM dbo.Empleados WHERE EmpleadoId = @EmpleadoId;
        IF @Activo IS NULL OR @Activo <> 1 OR @EsMedico IS NULL OR @EsMedico <> 1 OR @Duracion IS NULL OR @Duracion <= 0
            THROW 51036, N''Medico o duracion de cita invalida.'', 1;
        DECLARE @Dia DATE = CAST(@FechaHoraNueva AS DATE);
        DECLARE @DiaSemana TINYINT = CONVERT(TINYINT, ((DATEDIFF(DAY, ''19000101'', @Dia) % 7 + 7) % 7) + 1);
        DECLARE @HoraSolicitada TIME(0) = CAST(@FechaHoraNueva AS TIME(0));
        IF @FechaHoraNueva <> CONVERT(DATETIME2(0), @FechaHoraNueva) THROW 51037, N''La cita debe iniciar en una franja valida.'', 1;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.DisponibilidadMedicaSemanal AS h WITH (UPDLOCK, HOLDLOCK)
            WHERE h.EmpleadoId = @EmpleadoId AND h.DiaSemana = @DiaSemana AND h.Activo = 1
              AND DATEDIFF(SECOND, h.HoraInicio, @HoraSolicitada) >= 0
              AND DATEDIFF(SECOND, h.HoraInicio, @HoraSolicitada) + (@Duracion * 60) <= DATEDIFF(SECOND, h.HoraInicio, h.HoraFin)
              AND DATEDIFF(SECOND, h.HoraInicio, @HoraSolicitada) % (@Duracion * 60) = 0
        ) THROW 51037, N''La cita esta fuera de los turnos disponibles del medico.'', 1;
        DECLARE @FechaFinNueva DATETIME2 = DATEADD(MINUTE, @Duracion, @FechaHoraNueva);
        IF EXISTS (
            SELECT 1 FROM dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN dbo.Empleados AS e ON e.EmpleadoId = c.EmpleadoId
            WHERE c.PacienteId = @PacienteId AND c.CitaId <> @CitaId
              AND c.Estado IN (N''Programada'', N''EnEspera'', N''EnAtencion'') AND c.Fecha_Hora < @FechaFinNueva
              AND (e.DuracionCitaMin IS NULL OR e.DuracionCitaMin <= 0 OR DATEADD(MINUTE, e.DuracionCitaMin, c.Fecha_Hora) > @FechaHoraNueva)
        ) THROW 51080, N''El paciente tiene una cita con horario traslapado.'', 1;
        IF EXISTS (
            SELECT 1 FROM dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK)
            WHERE c.EmpleadoId = @EmpleadoId AND c.CitaId <> @CitaId AND c.Estado <> N''Cancelada''
              AND c.Fecha_Hora < @FechaFinNueva AND DATEADD(MINUTE, @Duracion, c.Fecha_Hora) > @FechaHoraNueva
        ) THROW 51038, N''El medico tiene una cita con horario traslapado.'', 1;
        UPDATE dbo.Citas SET Fecha_Hora = @FechaHoraNueva WHERE CitaId = @CitaId;
        INSERT INTO dbo.ReagendamientosCitas (CitaId, CitaPrioritariaId, FechaHoraAnterior, FechaHoraNueva, Motivo, UsuarioId)
        VALUES (@CitaId, @CitaPrioritariaId, @FechaAnterior, @FechaHoraNueva, @Motivo, @UsuarioId);
        INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
        VALUES (@UsuarioId, N''UPDATE'', N''Citas'', CONVERT(NVARCHAR(100), @CitaId),
            CONCAT(N''Fecha_Hora='', CONVERT(NVARCHAR(30), @FechaAnterior, 126)),
            CONCAT(N''Fecha_Hora='', CONVERT(NVARCHAR(30), @FechaHoraNueva, 126)), N''usp_ReagendarCita'');
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
    ';

    EXEC sys.sp_executesql N'
CREATE OR ALTER PROCEDURE dbo.usp_RegistrarNotificacion
    @PacienteId INT = NULL,
    @CitaId INT = NULL,
    @Mensaje NVARCHAR(MAX),
    @EstadoEnvio NVARCHAR(20) = N''Pendiente'',
    @NotificacionId BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @PacienteDeCita INT;
    BEGIN TRY
        IF @Mensaje IS NULL OR LEN(LTRIM(RTRIM(@Mensaje))) = 0 THROW 51120, N''El mensaje no puede estar vacio.'', 1;
        IF @EstadoEnvio IS NULL OR @EstadoEnvio NOT IN (N''Pendiente'', N''Enviada'', N''Fallida'') THROW 51121, N''El estado de envio no es valido.'', 1;
        IF LEN(@Mensaje) > 2000 THROW 51125, N''El mensaje supera el maximo de 2000 caracteres.'', 1;
        BEGIN TRANSACTION;
        IF @CitaId IS NOT NULL
        BEGIN
            SELECT @PacienteDeCita = PacienteId FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaId;
            IF @PacienteDeCita IS NULL THROW 51122, N''La cita indicada no existe.'', 1;
            IF @PacienteId IS NULL SET @PacienteId = @PacienteDeCita;
            ELSE IF @PacienteId <> @PacienteDeCita THROW 51123, N''La cita no pertenece al paciente indicado.'', 1;
        END;
        IF @PacienteId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Pacientes WITH (UPDLOCK, HOLDLOCK) WHERE PacienteId = @PacienteId)
            THROW 51124, N''El paciente indicado no existe.'', 1;
        INSERT INTO dbo.BitacoraNotificaciones (PacienteId, CitaId, Mensaje, EstadoEnvio, FechaHora)
        VALUES (@PacienteId, @CitaId, LTRIM(RTRIM(@Mensaje)), @EstadoEnvio, SYSDATETIME());
        SET @NotificacionId = CONVERT(BIGINT, SCOPE_IDENTITY());
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
    ';

    -- Validar los objetos antes de confirmar.
    IF EXISTS (SELECT 1 FROM sys.triggers WHERE object_id IN
        (OBJECT_ID(N'dbo.TR_Citas_ProtegerSeguimientos'), OBJECT_ID(N'dbo.TR_ReagendamientosCitas_ValidarPrioridad'), OBJECT_ID(N'dbo.TR_DocumentosEmergencias_Validar')) AND is_disabled = 1)
        THROW 59006, N'Un trigger requerido esta deshabilitado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.ReagendamientosCitas r INNER JOIN dbo.Citas c ON c.CitaId = r.CitaPrioritariaId WHERE c.TipoCita <> N'Emergencia')
        THROW 59007, N'Existen reagendamientos prioritarios incompatibles. Revise los datos existentes.', 1;

    COMMIT TRANSACTION;
    SELECT N'Migracion aplicada correctamente' AS Resultado, DB_NAME() AS BaseDeDatos;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT name AS Columna, max_length / 2 AS Longitud, is_nullable AS PermiteNulos
FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.Citas')
AND name IN (N'Triaje', N'DiagnosticoPreliminar', N'TratamientoEmergencia');
SELECT name AS Restriccion, is_disabled, is_not_trusted
FROM sys.check_constraints WHERE parent_object_id IN (OBJECT_ID(N'dbo.Citas'), OBJECT_ID(N'dbo.DocumentosEmergencias'));
SELECT name AS TriggerNombre, is_disabled FROM sys.triggers
WHERE object_id IN (OBJECT_ID(N'dbo.TR_Citas_ProtegerSeguimientos'), OBJECT_ID(N'dbo.TR_ReagendamientosCitas_ValidarPrioridad'), OBJECT_ID(N'dbo.TR_DocumentosEmergencias_Validar'));
SELECT name AS Procedimiento FROM sys.procedures WHERE schema_id = SCHEMA_ID(N'dbo')
AND name IN (N'usp_ConvertirCitaAEmergencia', N'usp_ReagendarCita', N'usp_RegistrarNotificacion');
SELECT @@TRANCOUNT AS TransaccionesAbiertas;
