-- ============================================================
-- MIGRACION: TIPOS DE PARTO Y PROTECCION DEL REGISTRO
-- Compatible con Hospital_DB4 y Hospital_DB4_Integracion.
-- Seleccionar la base correspondiente en SSMS antes de ejecutar.
-- Revisar los partos Vaginal y autorizar cada reclasificacion.
-- Por defecto ejecuta una prueba con ROLLBACK.
-- Si el trigger existente tiene otra definicion, detenerse y revisar.
-- No deshabilita triggers ni elimina registros.
-- ============================================================
USE Hospital_DB4_Integracion;
GO

SET NOCOUNT ON;

DECLARE @BaseDestino SYSNAME = N'Hospital_DB4_Integracion';
DECLARE @Aplicar BIT = 0; -- 0 = prueba; 1 = aplicar definitivamente

-- 1. Validar la base y que no existan transacciones abiertas.
IF @BaseDestino NOT IN (N'Hospital_DB4', N'Hospital_DB4_Integracion')
   OR DB_NAME() <> @BaseDestino
    THROW 52000, N'Seleccione y configure la base de datos correcta.', 1;

IF @@TRANCOUNT <> 0
    THROW 52001, N'Existen transacciones abiertas.', 1;

-- 2. Configurar solo los nacimientos revisados y autorizados.
-- No copiar los IDs de otra base sin comprobar su contenido.
DECLARE @Reclasificacion TABLE
(
    NacimientoId INT NOT NULL PRIMARY KEY,
    TipoParto NVARCHAR(30) NOT NULL
        CHECK (TipoParto IN (N'Eutocico', N'Instrumental'))
);

-- Descomentar y adaptar SOLO si corresponde al registro revisado:
-- INSERT INTO @Reclasificacion (NacimientoId, TipoParto)
-- VALUES (2, N'Eutocico');

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @TotalAnterior BIGINT;
    SELECT @TotalAnterior = COUNT_BIG(*)
    FROM dbo.Nacimientos WITH (TABLOCKX, HOLDLOCK);

    -- 3. Comprobar que las reclasificaciones sean validas.
    IF EXISTS
    (
        SELECT 1
        FROM @Reclasificacion r
        LEFT JOIN dbo.Nacimientos n ON n.NacimientoId = r.NacimientoId
        WHERE n.NacimientoId IS NULL
           OR n.TipoParto NOT IN (N'Vaginal', r.TipoParto)
    )
        THROW 52002, N'Existe una reclasificacion que no coincide con los datos actuales.', 1;

    IF EXISTS
    (
        SELECT 1 FROM dbo.Nacimientos n
        WHERE n.TipoParto = N'Vaginal'
          AND NOT EXISTS (SELECT 1 FROM @Reclasificacion r
                          WHERE r.NacimientoId = n.NacimientoId)
    )
    BEGIN
        SELECT n.NacimientoId, n.TipoParto
        FROM dbo.Nacimientos n
        WHERE n.TipoParto = N'Vaginal'
          AND NOT EXISTS (SELECT 1 FROM @Reclasificacion r
                          WHERE r.NacimientoId = n.NacimientoId);
        THROW 52003, N'Existen partos vaginales sin reclasificacion autorizada.', 1;
    END;

    IF EXISTS (SELECT 1 FROM dbo.Nacimientos
               WHERE TipoParto IS NULL OR TipoParto NOT IN
               (N'Vaginal', N'Eutocico', N'Instrumental', N'Cesarea'))
        THROW 52004, N'Existen tipos de parto no contemplados.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints
                   WHERE parent_object_id = OBJECT_ID(N'dbo.Nacimientos')
                     AND name = N'CK_Nacimientos_Parto')
        THROW 52005, N'No se encontro la restriccion esperada.', 1;

    -- Comprobar el trigger antes de reemplazarlo. Si otra rama o migracion
    -- agrego reglas distintas, detenerse para no sobrescribirlas.
    DECLARE @TriggerActual NVARCHAR(MAX);
    SELECT @TriggerActual = m.definition
    FROM sys.triggers t
    INNER JOIN sys.sql_modules m ON m.object_id = t.object_id
    WHERE t.object_id = OBJECT_ID(N'dbo.TR_Nacimientos_ProtegerHistorialMedico')
      AND t.parent_id = OBJECT_ID(N'dbo.Nacimientos')
      AND t.is_disabled = 0;

    IF @TriggerActual IS NULL
        THROW 52009, N'No se encontro el trigger esperado habilitado. Revisar antes de continuar.', 1;

    DECLARE @TriggerOriginal NVARCHAR(MAX) = N'CREATE TRIGGER dbo.TR_Nacimientos_ProtegerHistorialMedico
ON dbo.Nacimientos
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- Solo validar cambios del bebé.
    IF NOT UPDATE(BebePacienteId)
        RETURN;
    -- Impedir inconsistencias con el historial médico.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.HistorialMedico AS h
            ON h.NacimientoId = i.NacimientoId
        WHERE h.PacienteId <> i.BebePacienteId
    )
    BEGIN
        THROW 51017,
            N''No se puede cambiar el bebe: existen registros de historial medico asociados a otro paciente.'',
            1;
    END;
END;';
    DECLARE @TriggerNuevo NVARCHAR(MAX) = N'ALTER TRIGGER dbo.TR_Nacimientos_ProtegerHistorialMedico
ON dbo.Nacimientos
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Proteger el tipo de parto registrado
    IF UPDATE(TipoParto)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d
                ON d.NacimientoId = i.NacimientoId
            WHERE i.TipoParto <> d.TipoParto
        )
        BEGIN
            THROW 52020,
                N''No se permite modificar el tipo de parto registrado.'',
                1;
        END;
    END;

    -- Conservar la proteccion original del historial medico
    IF UPDATE(BebePacienteId)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.HistorialMedico AS h
                ON h.NacimientoId = i.NacimientoId
            WHERE h.PacienteId <> i.BebePacienteId
        )
        BEGIN
            THROW 51017,
                N''No se puede cambiar el bebe: existen registros de historial medico asociados a otro paciente.'',
                1;
        END;
    END;
END;';

    DECLARE @ActualNormal NVARCHAR(MAX) = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@TriggerActual COLLATE Modern_Spanish_CI_AS, NCHAR(13), N''), NCHAR(10), N''), NCHAR(9), N''), N' ', N''), N'ALTERTRIGGER', N'CREATETRIGGER');
    DECLARE @OriginalNormal NVARCHAR(MAX) = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@TriggerOriginal COLLATE Modern_Spanish_CI_AS, NCHAR(13), N''), NCHAR(10), N''), NCHAR(9), N''), N' ', N''), N'ALTERTRIGGER', N'CREATETRIGGER');
    DECLARE @NuevoNormal NVARCHAR(MAX) = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@TriggerNuevo COLLATE Modern_Spanish_CI_AS, NCHAR(13), N''), NCHAR(10), N''), NCHAR(9), N''), N' ', N''), N'ALTERTRIGGER', N'CREATETRIGGER');

    IF @ActualNormal COLLATE Modern_Spanish_CI_AS NOT IN
       (@OriginalNormal COLLATE Modern_Spanish_CI_AS, @NuevoNormal COLLATE Modern_Spanish_CI_AS)
        THROW 52010, N'El trigger tiene una definicion diferente. Revisar antes de reemplazarlo.', 1;

    -- 4. Actualizar la restriccion y los registros autorizados.
    ALTER TABLE dbo.Nacimientos DROP CONSTRAINT CK_Nacimientos_Parto;

    IF EXISTS (SELECT 1 FROM dbo.Nacimientos WHERE TipoParto = N'Vaginal')
    BEGIN
        UPDATE n
        SET n.TipoParto = r.TipoParto
        FROM dbo.Nacimientos n
        INNER JOIN @Reclasificacion r ON r.NacimientoId = n.NacimientoId
        WHERE n.TipoParto = N'Vaginal';
    END;

    ALTER TABLE dbo.Nacimientos WITH CHECK
    ADD CONSTRAINT CK_Nacimientos_Parto
    CHECK (TipoParto IN (N'Eutocico', N'Instrumental', N'Cesarea'));

    -- 5. Ampliar el trigger DESPUES de reclasificar los registros.
    -- Si ya esta instalado, conservarlo sin volver a modificarlo.
    IF @ActualNormal COLLATE Modern_Spanish_CI_AS <> @NuevoNormal COLLATE Modern_Spanish_CI_AS
        EXEC sys.sp_executesql @TriggerNuevo;

    IF NOT EXISTS
    (
        SELECT 1 FROM sys.triggers
        WHERE object_id = OBJECT_ID(N'dbo.TR_Nacimientos_ProtegerHistorialMedico')
          AND parent_id = OBJECT_ID(N'dbo.Nacimientos')
          AND is_disabled = 0
    )
        THROW 52024, N'El trigger no quedo habilitado correctamente.', 1;

    -- 6. Validar conservacion de datos y estado de la restriccion.
    IF (SELECT COUNT_BIG(*) FROM dbo.Nacimientos) <> @TotalAnterior
        THROW 52006, N'La cantidad de nacimientos cambio.', 1;

    IF EXISTS (SELECT 1 FROM @Reclasificacion r
               LEFT JOIN dbo.Nacimientos n ON n.NacimientoId = r.NacimientoId
               WHERE n.NacimientoId IS NULL OR n.TipoParto <> r.TipoParto)
        THROW 52007, N'No se completo una reclasificacion autorizada.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints
                   WHERE parent_object_id = OBJECT_ID(N'dbo.Nacimientos')
                     AND name = N'CK_Nacimientos_Parto'
                     AND is_disabled = 0 AND is_not_trusted = 0)
        THROW 52008, N'La restriccion no quedo habilitada y confiable.', 1;

    SELECT N'ANTES DE FINALIZAR' AS Etapa, NacimientoId, TipoParto
    FROM dbo.Nacimientos ORDER BY NacimientoId;

    SELECT name AS Restriccion, definition AS Definicion,
           is_disabled AS Deshabilitada, is_not_trusted AS NoConfiable
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID(N'dbo.Nacimientos')
      AND name = N'CK_Nacimientos_Parto';

    SELECT t.name AS TriggerNombre, t.is_disabled AS Deshabilitado,
           m.definition AS Codigo
    FROM sys.triggers t
    INNER JOIN sys.sql_modules m ON t.object_id = m.object_id
    WHERE t.object_id = OBJECT_ID(N'dbo.TR_Nacimientos_ProtegerHistorialMedico');

    -- 7. Aplicar solo cuando se haya autorizado el COMMIT.
    IF @Aplicar = 1
    BEGIN
        COMMIT TRANSACTION;
        SELECT N'APROBADO: migracion aplicada.' AS Resultado;
    END
    ELSE
    BEGIN
        ROLLBACK TRANSACTION;
        SELECT N'APROBADO: prueba de migracion revertida.' AS Resultado;
    END;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- 8. Verificacion final del estado efectivo de la base.
SELECT NacimientoId, TipoParto FROM dbo.Nacimientos ORDER BY NacimientoId;
SELECT name AS Restriccion, definition AS Definicion,
       is_disabled AS Deshabilitada, is_not_trusted AS NoConfiable
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'dbo.Nacimientos')
  AND name = N'CK_Nacimientos_Parto';
SELECT t.name AS TriggerNombre, t.is_disabled AS Deshabilitado,
       m.definition AS Codigo
FROM sys.triggers t
INNER JOIN sys.sql_modules m ON t.object_id = m.object_id
WHERE t.object_id = OBJECT_ID(N'dbo.TR_Nacimientos_ProtegerHistorialMedico');
SELECT DB_NAME() AS BaseDatos, COUNT_BIG(*) AS TotalNacimientos,
       @@TRANCOUNT AS TransaccionesAbiertas
FROM dbo.Nacimientos;
