/*
 HU27 - Notificaciones de citas por destinatario.
 SOLO Hospital_DB4_Integracion. Ejecutar manualmente tras respaldar la base.
 Solo agrega a dbo.BitacoraNotificaciones:
   - UsuarioDestinoId: usuario al que va dirigida la notificación (NULL = sin destinatario).
   - FechaLectura: fecha en que el destinatario la vio (NULL = nueva).
 No modifica procedimientos, registros existentes ni el módulo de recién nacidos.
 Reejecutable. Revisar primero con @AplicarCambios = 0 y luego aplicar con 1.
*/
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @AplicarCambios BIT = 0;

IF DB_NAME() <> N'Hospital_DB4_Integracion'
    THROW 51710, N'Este script únicamente se puede ejecutar en Hospital_DB4_Integracion.', 1;

IF OBJECT_ID(N'dbo.BitacoraNotificaciones', N'U') IS NULL
    THROW 51711, N'No existe la tabla dbo.BitacoraNotificaciones.', 1;

IF OBJECT_ID(N'dbo.Usuarios', N'U') IS NULL
    THROW 51712, N'No existe la tabla dbo.Usuarios.', 1;

SELECT
    CASE WHEN COL_LENGTH(N'dbo.BitacoraNotificaciones', N'UsuarioDestinoId') IS NULL
         THEN N'Se agregará' ELSE N'Ya existe' END AS UsuarioDestinoId,
    CASE WHEN COL_LENGTH(N'dbo.BitacoraNotificaciones', N'FechaLectura') IS NULL
         THEN N'Se agregará' ELSE N'Ya existe' END AS FechaLectura,
    (SELECT COUNT(*) FROM dbo.BitacoraNotificaciones) AS NotificacionesExistentes;

IF @AplicarCambios = 0
BEGIN
    PRINT N'Modo revisión: no se aplicaron cambios. Cambie @AplicarCambios a 1 para aplicar.';
    RETURN;
END;

BEGIN TRY
    BEGIN TRANSACTION;

    IF COL_LENGTH(N'dbo.BitacoraNotificaciones', N'UsuarioDestinoId') IS NULL
        EXEC sys.sp_executesql N'
            ALTER TABLE dbo.BitacoraNotificaciones
                ADD UsuarioDestinoId INT NULL
                    CONSTRAINT FK_BitNot_UsuarioDestino
                    REFERENCES dbo.Usuarios (UsuarioId);';

    IF COL_LENGTH(N'dbo.BitacoraNotificaciones', N'FechaLectura') IS NULL
        EXEC sys.sp_executesql N'
            ALTER TABLE dbo.BitacoraNotificaciones
                ADD FechaLectura DATETIME2(0) NULL;';

    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.BitacoraNotificaciones')
          AND name = N'IX_BitNot_Destino'
    )
        EXEC sys.sp_executesql N'
            CREATE NONCLUSTERED INDEX IX_BitNot_Destino
                ON dbo.BitacoraNotificaciones (UsuarioDestinoId, FechaLectura)
                INCLUDE (FechaHora);';

    COMMIT TRANSACTION;
    PRINT N'Columnas UsuarioDestinoId y FechaLectura listas en BitacoraNotificaciones.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

SELECT c.name AS Columna, t.name AS Tipo, c.is_nullable AS PermiteNulos
FROM sys.columns c
JOIN sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.BitacoraNotificaciones')
  AND c.name IN (N'UsuarioDestinoId', N'FechaLectura');
GO
