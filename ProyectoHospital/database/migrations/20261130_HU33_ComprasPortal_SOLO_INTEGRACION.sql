/*
 HU33: canal de compras de clientes. SOLO Hospital_DB4_Integracion.
 Respaldar antes; revisar con responsable de BD. No ejecutar en la BD original.
 Permite Ventas.EmpleadoId NULL sin crear empleados ficticios, preservando FK.
 Reejecutable, transaccional. No altera ventas históricas (quedan Presencial).
*/
USE Hospital_DB4_Integracion;
GO
SET XACT_ABORT ON;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    IF DB_NAME() <> N'Hospital_DB4_Integracion'
        THROW 51200, N'Solo para Hospital_DB4_Integracion.', 1;
    IF OBJECT_ID(N'dbo.Ventas',N'U') IS NULL
       OR OBJECT_ID(N'dbo.UsuarioCliente',N'U') IS NULL
       OR OBJECT_ID(N'dbo.FK_Ventas_Empleados',N'F') IS NULL
        THROW 51201, N'Faltan tablas previas o FK de empleados.', 1;
    IF COL_LENGTH(N'dbo.Ventas',N'Origen') IS NULL
    BEGIN
        ALTER TABLE dbo.Ventas DROP CONSTRAINT FK_Ventas_Empleados;
        ALTER TABLE dbo.Ventas ALTER COLUMN EmpleadoId INT NULL;
        ALTER TABLE dbo.Ventas WITH CHECK ADD CONSTRAINT FK_Ventas_Empleados
            FOREIGN KEY (EmpleadoId) REFERENCES dbo.Empleados (EmpleadoId);
        ALTER TABLE dbo.Ventas
            ADD Origen NVARCHAR(20) NOT NULL
                CONSTRAINT DF_Ventas_Origen DEFAULT N'Presencial' WITH VALUES;
        ALTER TABLE dbo.Ventas WITH CHECK ADD CONSTRAINT CK_Ventas_Origen CHECK (
            (Origen=N'Presencial' AND EmpleadoId IS NOT NULL)
            OR (Origen=N'Portal' AND EmpleadoId IS NULL)
        );
    END;
    IF (SELECT is_nullable FROM sys.columns
        WHERE object_id=OBJECT_ID(N'dbo.Ventas') AND name=N'EmpleadoId') <> 1
       OR OBJECT_ID(N'dbo.CK_Ventas_Origen',N'C') IS NULL
        THROW 51202, N'Migración de Ventas incompleta.', 1;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
SELECT Origen, COUNT(*) AS Ventas FROM dbo.Ventas GROUP BY Origen;
GO
