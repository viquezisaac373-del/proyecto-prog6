/*
    Migracion: Dependencias de Atencion Medica
    Correccion: Error 207 del PR #37

    Ejecutar antes de las cuatro migraciones
    de Atencion Medica del 02/12/2026.

    Objetivos:
    - Incorporar CitaId en RecomendacionesReposo.
    - Garantizar la integridad referencial.
    - Conservar los registros existentes.
*/

USE Hospital_DB4_Integracion;
GO

IF DB_NAME() <> N'Hospital_DB4_Integracion'
    THROW 51999, N'Base de datos incorrecta.', 1;

IF @@TRANCOUNT <> 0
    THROW 51999, N'Existen transacciones abiertas.', 1;

SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    -- 1. Comprobar tablas requeridas

    IF OBJECT_ID(N'dbo.RecomendacionesReposo', N'U') IS NULL
       OR OBJECT_ID(N'dbo.Citas', N'U') IS NULL
    BEGIN
        THROW 51998, N'Faltan las tablas requeridas.', 1;
    END;

    -- 2. Incorporar CitaId si no existe

    IF COL_LENGTH(
        N'dbo.RecomendacionesReposo',
        N'CitaId'
    ) IS NULL
    BEGIN

        ALTER TABLE dbo.RecomendacionesReposo
        ADD CitaId INT NULL;

    END;

    -- 3. Validar la estructura de la columna

    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.columns
        WHERE object_id =
            OBJECT_ID(N'dbo.RecomendacionesReposo')
          AND name = N'CitaId'
          AND user_type_id = TYPE_ID(N'int')
          AND is_nullable = 1
    )
    BEGIN
        THROW 51997, N'La columna CitaId tiene una estructura incorrecta.', 1;
    END;

    -- 4. Incorporar llave foranea

    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.foreign_keys
        WHERE parent_object_id =
            OBJECT_ID(N'dbo.RecomendacionesReposo')
          AND name = N'FK_RecomendacionesReposo_Citas'
    )
    BEGIN

        EXEC sys.sp_executesql N'
            ALTER TABLE dbo.RecomendacionesReposo
            WITH CHECK
            ADD CONSTRAINT FK_RecomendacionesReposo_Citas
            FOREIGN KEY (CitaId)
            REFERENCES dbo.Citas(CitaId);
        ';

    END;

    -- 5. Verificar integridad referencial

    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.foreign_keys AS fk
        INNER JOIN sys.foreign_key_columns AS fc
            ON fk.object_id = fc.constraint_object_id
        WHERE fk.parent_object_id =
            OBJECT_ID(N'dbo.RecomendacionesReposo')
          AND fk.referenced_object_id =
            OBJECT_ID(N'dbo.Citas')
          AND fk.name = N'FK_RecomendacionesReposo_Citas'
          AND COL_NAME(
              fc.parent_object_id,
              fc.parent_column_id
          ) = N'CitaId'
          AND COL_NAME(
              fc.referenced_object_id,
              fc.referenced_column_id
          ) = N'CitaId'
          AND fk.is_disabled = 0
          AND fk.is_not_trusted = 0
          AND fk.delete_referential_action = 0
          AND fk.update_referential_action = 0
          AND (
              SELECT COUNT(*)
              FROM sys.foreign_key_columns AS x
              WHERE x.constraint_object_id = fk.object_id
          ) = 1
    )
    BEGIN
        THROW 51996, N'La llave foranea no cumple la estructura requerida.', 1;
    END;

    COMMIT TRANSACTION;

    SELECT N'APROBADO: Dependencias implementadas'
        AS Resultado;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;

SELECT @@TRANCOUNT AS TransaccionesAbiertas;
GO