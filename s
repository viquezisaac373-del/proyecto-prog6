/*
 HU33: incorporar proveedor de tipo Comercial (sin eliminar tipos hospitalarios).
 SOLO Hospital_DB4_Integracion. No ejecutar en la base original.
 Reejecutable y transaccional. El tipo de proveedor NO determina si el producto se vende:
 esa distinción corresponde a dbo.Inventario.Vendible.
*/
USE Hospital_DB4_Integracion;
GO
SET XACT_ABORT ON;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    IF DB_NAME() <> N'Hospital_DB4_Integracion'
        THROW 51310, N'Solo ejecutar en Hospital_DB4_Integracion.', 1;
    IF OBJECT_ID(N'dbo.ProveedoresHospitalarios', N'U') IS NULL
       OR OBJECT_ID(N'dbo.CK_ProveedoresHospitalarios_Categoria', N'C') IS NULL
        THROW 51311, N'Falta tabla o restricción de categorías de proveedores.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID(N'dbo.ProveedoresHospitalarios')
          AND name = N'CK_ProveedoresHospitalarios_Categoria'
          AND definition LIKE N'%Comercial%'
          AND is_disabled = 0 AND is_not_trusted = 0
    )
    BEGIN
        ALTER TABLE dbo.ProveedoresHospitalarios
            DROP CONSTRAINT CK_ProveedoresHospitalarios_Categoria;

        ALTER TABLE dbo.ProveedoresHospitalarios WITH CHECK
            ADD CONSTRAINT CK_ProveedoresHospitalarios_Categoria
                CHECK (Categoria IN
                    (N'Medicamentos', N'Equipos', N'Instrumentos', N'Mixto', N'Comercial'));
    END;

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID(N'dbo.ProveedoresHospitalarios')
          AND name = N'CK_ProveedoresHospitalarios_Categoria'
          AND definition LIKE N'%Comercial%'
          AND is_disabled = 0 AND is_not_trusted = 0
    )
        THROW 51312, N'No se pudo verificar la nueva restricción de categorías.', 1;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
SELECT name, definition, is_disabled, is_not_trusted
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'dbo.ProveedoresHospitalarios')
  AND name = N'CK_ProveedoresHospitalarios_Categoria';
GO
