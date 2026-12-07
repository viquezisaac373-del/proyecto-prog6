-- Instalar con @Aplicar=0 para ensayo de DDL; luego 1 para confirmar.
-- No reconstruye auditoría histórica ni modifica registros existentes.
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Aplicar BIT=0;
IF DB_NAME()<>N'Hospital_DB4_Integracion' OR @@TRANCOUNT<>0
    THROW 52460,N'Base incorrecta o transaccion abierta.',1;
BEGIN TRY
    BEGIN TRANSACTION;
    IF OBJECT_ID(N'dbo.RegistroVisitas',N'U') IS NULL OR OBJECT_ID(N'dbo.BitacoraAuditoria',N'U') IS NULL
        THROW 52461,N'Faltan tablas.',1;
    IF EXISTS(SELECT 1 FROM sys.triggers WHERE parent_id=OBJECT_ID(N'dbo.RegistroVisitas') AND name<>N'TR_RegistroVisitas_AuditoriaQA')
        THROW 52462,N'Existen otros triggers de visitas; revisar antes de instalar.',1;
    IF OBJECT_ID(N'dbo.TR_RegistroVisitas_AuditoriaQA',N'TR') IS NOT NULL
       AND ISNULL(OBJECT_DEFINITION(OBJECT_ID(N'dbo.TR_RegistroVisitas_AuditoriaQA')),N'') NOT LIKE N'%AUDITORIA_VISITAS_QA_52463%'
        THROW 52463,N'Trigger existente desconocido.',1;
    EXEC sys.sp_executesql N'
CREATE OR ALTER TRIGGER dbo.TR_RegistroVisitas_AuditoriaQA
ON dbo.RegistroVisitas AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- AUDITORIA_VISITAS_QA_52463
    INSERT dbo.BitacoraAuditoria
        (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
    SELECT CASE WHEN d.RegistroVisitaId IS NULL THEN i.UsuarioEntradaId ELSE i.UsuarioSalidaId END,
        CASE WHEN d.RegistroVisitaId IS NULL THEN N''ENTRADA_VISITANTE'' ELSE N''SALIDA_VISITANTE'' END,
        N''RegistroVisitas'', CONVERT(NVARCHAR(100),i.RegistroVisitaId),
        CASE WHEN d.RegistroVisitaId IS NULL THEN NULL ELSE
            (SELECT d.FechaHoraSalida FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES) END,
        (SELECT i.VisitanteId,i.PacienteId,i.FechaHoraEntrada,i.FechaHoraSalida
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES),
        N''TR_RegistroVisitas_AuditoriaQA''
    FROM inserted i LEFT JOIN deleted d ON d.RegistroVisitaId=i.RegistroVisitaId
    WHERE d.RegistroVisitaId IS NULL OR (d.FechaHoraSalida IS NULL AND i.FechaHoraSalida IS NOT NULL);
END;';
    IF @Aplicar=1 BEGIN COMMIT; SELECT N'APLICADA' AS Resultado; END
    ELSE BEGIN ROLLBACK; SELECT N'PRUEBA REVERTIDA' AS Resultado; END;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    THROW;
END CATCH;
SELECT @@TRANCOUNT AS TransaccionesAbiertas, OBJECT_ID(N'dbo.TR_RegistroVisitas_AuditoriaQA',N'TR') AS TriggerAuditoria;
