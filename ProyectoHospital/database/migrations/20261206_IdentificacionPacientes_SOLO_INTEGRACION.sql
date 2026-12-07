-- Sustituye solo la guarda de identificacion del 22/11; no instala la regla provisional de maternidad.
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'Hospital_DB4_Integracion' OR @@TRANCOUNT <> 0
    THROW 52350, N'Base incorrecta o transaccion abierta.', 1;
IF COL_LENGTH(N'dbo.Pacientes', N'Numero_Identificacion') IS NULL
    THROW 52351, N'Falta la columna de identificacion.', 1;
DECLARE @Aplicar BIT = 0; -- revisar primero; 1 para confirmar
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @Antes BIGINT;
    SELECT @Antes = COUNT_BIG(*) FROM dbo.Pacientes WITH (TABLOCKX, HOLDLOCK);
    IF OBJECT_ID(N'dbo.TR_Pacientes_ValidarCedulaNueva', N'TR') IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM sys.sql_modules WHERE object_id = OBJECT_ID(N'dbo.TR_Pacientes_ValidarCedulaNueva') AND (definition LIKE N'%52340%' OR definition LIKE N'%52352%'))
        THROW 52353, N'Trigger desconocido; revisar antes de sustituir.', 1;
    EXEC sys.sp_executesql N'CREATE OR ALTER TRIGGER dbo.TR_Pacientes_ValidarCedulaNueva
    ON dbo.Pacientes AFTER INSERT, UPDATE AS
    BEGIN
        SET NOCOUNT ON;
        IF EXISTS (
            SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.PacienteId=i.PacienteId
            CROSS APPLY (SELECT CONVERT(NVARCHAR(100), i.Numero_Identificacion) AS Doc) x
            WHERE i.Numero_Identificacion IS NOT NULL
              AND (d.PacienteId IS NULL OR d.Numero_Identificacion IS NULL OR CONVERT(VARBINARY(MAX), i.Numero_Identificacion) <> CONVERT(VARBINARY(MAX), d.Numero_Identificacion))
              AND (x.Doc COLLATE Latin1_General_100_BIN2 LIKE N''%[^0-9]%''
                   OR NOT ((DATALENGTH(x.Doc)=18 AND LEFT(x.Doc,1) COLLATE Latin1_General_100_BIN2 LIKE N''[1-9]'')
                       OR (DATALENGTH(x.Doc) IN (22,24) AND LEFT(x.Doc,1)=N''1'')))
        ) THROW 52352, N''Identificacion nueva invalida: cedula de 9 digitos o DIMEX de 11/12 digitos.'', 1;
    END;';
    IF EXISTS (SELECT 1 FROM sys.triggers WHERE object_id=OBJECT_ID(N'dbo.TR_Pacientes_ValidarCedulaNueva') AND is_disabled=1)
        THROW 52354, N'Trigger deshabilitado; revisar.', 1;
    IF (SELECT COUNT_BIG(*) FROM dbo.Pacientes) <> @Antes THROW 52355, N'Conteo alterado.', 1;
    IF @Aplicar=1 BEGIN COMMIT; SELECT N'APLICADA' AS Resultado; END
    ELSE BEGIN ROLLBACK; SELECT N'PRUEBA REVERTIDA' AS Resultado; END;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    THROW;
END CATCH;
SELECT @@TRANCOUNT AS TransaccionesAbiertas, OBJECT_ID(N'dbo.TR_Pacientes_ValidarCedulaNueva',N'TR') AS TriggerIdentificacion;
