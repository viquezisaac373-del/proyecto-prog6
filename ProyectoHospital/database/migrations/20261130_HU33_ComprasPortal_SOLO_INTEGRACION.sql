/*
 HU33: canal de compras de clientes. SOLO Hospital_DB4_Integracion.
 Revisar con el responsable de BD. Una transaccion/rollback NO sustituye un respaldo.
 Permite Ventas.EmpleadoId NULL sin crear empleados ficticios, preservando FK.
 Reejecutable. Conserva ventas historicas (origen Presencial).
 Corregido: crear el CHECK con SQL dinamico DESPUES de agregar Origen;
 SQL Server compila el lote entero y de lo contrario produce error 207.
*/
USE Hospital_DB4_Integracion;
GO
SET XACT_ABORT ON;
GO
BEGIN TRY
    BEGIN TRANSACTION;

    IF DB_NAME() <> N'Hospital_DB4_Integracion'
        THROW 51200, N'Solo para Hospital_DB4_Integracion.', 1;

    IF OBJECT_ID(N'dbo.Ventas', N'U') IS NULL
       OR OBJECT_ID(N'dbo.UsuarioCliente', N'U') IS NULL
       OR OBJECT_ID(N'dbo.FK_Ventas_Empleados', N'F') IS NULL
        THROW 51201, N'Faltan tablas previas o FK de empleados.', 1;

    IF COL_LENGTH(N'dbo.Ventas', N'Origen') IS NULL
    BEGIN
        ALTER TABLE dbo.Ventas DROP CONSTRAINT FK_Ventas_Empleados;
        ALTER TABLE dbo.Ventas ALTER COLUMN EmpleadoId INT NULL;
        ALTER TABLE dbo.Ventas WITH CHECK ADD CONSTRAINT FK_Ventas_Empleados
            FOREIGN KEY (EmpleadoId) REFERENCES dbo.Empleados (EmpleadoId);

        ALTER TABLE dbo.Ventas
            ADD Origen NVARCHAR(20) NOT NULL
                CONSTRAINT DF_Ventas_Origen DEFAULT N'Presencial' WITH VALUES;

        -- El texto SQL dinamico se compila despues del ALTER TABLE anterior.
        -- Evita «Invalid column name 'Origen'» dentro del mismo lote T-SQL.
        EXEC sys.sp_executesql N'
            ALTER TABLE dbo.Ventas WITH CHECK
            ADD CONSTRAINT CK_Ventas_Origen CHECK
            (
                (Origen = N''Presencial'' AND EmpleadoId IS NOT NULL)
                OR
                (Origen = N''Portal'' AND EmpleadoId IS NULL)
            );';
    END;

    IF (SELECT is_nullable
        FROM sys.columns
        WHERE object_id = OBJECT_ID(N'dbo.Ventas') AND name = N'EmpleadoId') <> 1
       OR COL_LENGTH(N'dbo.Ventas', N'Origen') IS NULL
       OR OBJECT_ID(N'dbo.FK_Ventas_Empleados', N'F') IS NULL
       OR NOT EXISTS (
           SELECT 1 FROM sys.check_constraints
           WHERE parent_object_id = OBJECT_ID(N'dbo.Ventas')
             AND name = N'CK_Ventas_Origen'
             AND is_disabled = 0
             AND is_not_trusted = 0
       )
        THROW 51202, N'Migracion de Ventas incompleta. Revisar estructura.', 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- Verificacion posterior sin referirse directamente a Origen si la migracion falla.
SELECT DB_NAME() AS BaseActual,
       COL_LENGTH(N'dbo.Ventas', N'Origen') AS LongitudColumnaOrigen,
       OBJECT_ID(N'dbo.FK_Ventas_Empleados', N'F') AS RelacionEmpleados,
       OBJECT_ID(N'dbo.CK_Ventas_Origen', N'C') AS RestriccionOrigen;

SELECT name AS Columna, is_nullable AS PermiteNulos
FROM sys.columns
WHERE object_id = OBJECT_ID(N'dbo.Ventas')
  AND name IN (N'EmpleadoId', N'Origen');

-- Solo se compila esta consulta cuando Origen realmente existe.
IF COL_LENGTH(N'dbo.Ventas', N'Origen') IS NOT NULL
    EXEC sys.sp_executesql
        N'SELECT Origen, COUNT(*) AS CantidadVentas FROM dbo.Ventas GROUP BY Origen;';
GO
