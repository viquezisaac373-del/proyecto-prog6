/*
 HU36 - Registro de llegada y espera de pacientes con cita.
 SOLO Hospital_DB4_Integracion. Ejecutar manualmente tras respaldar la base.
   - Crea dbo.HistorialEstadosCitas: cada cambio de estado de una cita
     (estado anterior, estado nuevo, fecha y usuario).
   - Corrige dbo.vw_EsperaCitas: incluye pacientes que siguen esperando
     y marca la espera de 60 minutos o más.
 No modifica dbo.Citas, procedimientos ni datos existentes.
 Reejecutable. Revisar primero con @AplicarCambios = 0 y luego aplicar con 1.
*/
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @AplicarCambios BIT = 0;

IF DB_NAME() <> N'Hospital_DB4_Integracion'
    THROW 51720, N'Este script únicamente se puede ejecutar en Hospital_DB4_Integracion.', 1;

IF OBJECT_ID(N'dbo.Citas', N'U') IS NULL OR OBJECT_ID(N'dbo.Usuarios', N'U') IS NULL
    THROW 51721, N'Faltan las tablas dbo.Citas o dbo.Usuarios.', 1;

IF COL_LENGTH(N'dbo.Citas', N'HoraLlegada') IS NULL
   OR COL_LENGTH(N'dbo.Citas', N'HoraInicioAtencion') IS NULL
    THROW 51722, N'dbo.Citas no tiene las columnas de llegada e inicio de atención.', 1;

SELECT
    CASE WHEN OBJECT_ID(N'dbo.HistorialEstadosCitas', N'U') IS NULL
         THEN N'Se creará' ELSE N'Ya existe' END AS HistorialEstadosCitas,
    CASE WHEN OBJECT_ID(N'dbo.vw_EsperaCitas', N'V') IS NULL
         THEN N'Se creará' ELSE N'Se actualizará' END AS VistaEsperaCitas,
    (SELECT COUNT(*) FROM dbo.Citas) AS CitasExistentes;

IF @AplicarCambios = 0
BEGIN
    PRINT N'Modo revisión: no se aplicaron cambios. Cambie @AplicarCambios a 1 para aplicar.';
    RETURN;
END;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.HistorialEstadosCitas', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.HistorialEstadosCitas
        (
            HistorialEstadoId INT IDENTITY(1,1) NOT NULL
                CONSTRAINT PK_HistorialEstadosCitas PRIMARY KEY,
            CitaId INT NOT NULL,
            EstadoAnterior NVARCHAR(30) NULL,
            EstadoNuevo NVARCHAR(30) NOT NULL,
            FechaHora DATETIME2(0) NOT NULL
                CONSTRAINT DF_HistorialEstadosCitas_Fecha DEFAULT (SYSDATETIME()),
            UsuarioId INT NULL,
            CONSTRAINT FK_HistorialEstadosCitas_Citas
                FOREIGN KEY (CitaId) REFERENCES dbo.Citas (CitaId),
            CONSTRAINT FK_HistorialEstadosCitas_Usuarios
                FOREIGN KEY (UsuarioId) REFERENCES dbo.Usuarios (UsuarioId),
            CONSTRAINT CK_HistorialEstadosCitas_Estados CHECK (
                EstadoNuevo IN (N'Programada', N'EnEspera', N'EnAtencion', N'Atendida', N'Cancelada', N'NoAsistio')
                AND (EstadoAnterior IS NULL OR EstadoAnterior IN
                    (N'Programada', N'EnEspera', N'EnAtencion', N'Atendida', N'Cancelada', N'NoAsistio'))),
            CONSTRAINT CK_HistorialEstadosCitas_Diferentes CHECK (
                EstadoAnterior IS NULL OR EstadoAnterior <> EstadoNuevo)
        );
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.HistorialEstadosCitas')
          AND name = N'IX_HistorialEstadosCitas_Cita'
    )
        EXEC sys.sp_executesql N'
            CREATE NONCLUSTERED INDEX IX_HistorialEstadosCitas_Cita
                ON dbo.HistorialEstadosCitas (CitaId, FechaHora);';

    EXEC sys.sp_executesql N'
        CREATE OR ALTER VIEW dbo.vw_EsperaCitas
        AS
        SELECT
            c.CitaId,
            c.PacienteId,
            c.EmpleadoId,
            c.TipoCita,
            c.Estado,
            c.HoraLlegada,
            c.HoraInicioAtencion,
            DATEDIFF(MINUTE, c.HoraLlegada, ISNULL(c.HoraInicioAtencion, SYSDATETIME())) AS MinutosEspera,
            CASE WHEN DATEDIFF(MINUTE, c.HoraLlegada, ISNULL(c.HoraInicioAtencion, SYSDATETIME())) >= 60
                 THEN 1 ELSE 0 END AS ExcedeUnaHora,
            CASE WHEN c.TipoCita = N''Revision''
                  AND DATEDIFF(MINUTE, c.HoraLlegada, ISNULL(c.HoraInicioAtencion, SYSDATETIME())) >= 60
                 THEN 1 ELSE 0 END AS AdvertenciaRevision
        FROM dbo.Citas c
        WHERE c.HoraLlegada IS NOT NULL;';

    COMMIT TRANSACTION;
    PRINT N'HistorialEstadosCitas y vw_EsperaCitas listos.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT OBJECT_ID(N'dbo.HistorialEstadosCitas', N'U') AS TablaHistorial,
       OBJECT_ID(N'dbo.vw_EsperaCitas', N'V') AS VistaEspera;

SELECT c.name AS ColumnaVista
FROM sys.columns c
WHERE c.object_id = OBJECT_ID(N'dbo.vw_EsperaCitas')
ORDER BY c.column_id;
GO
