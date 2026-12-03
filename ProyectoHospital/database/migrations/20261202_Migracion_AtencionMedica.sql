/*
    Migracion: Atencion medica y expediente clinico
    Fecha: 02/12/2026
    Base de datos: Hospital_DB4_Integracion

    Objetivo:
    Corregir las validaciones relacionadas con diagnosticos,
    tiempos de atencion, estados y fechas de control medico.

    Modificaciones:
    1. CK_Citas_Atendida.
    2. CK_Citas_Tiempos.
    3. CK_Citas_Control.
    4. TR_Citas_ProtegerHistorialMedico.

    No elimina registros ni crea tablas nuevas.
*/

USE Hospital_DB4_Integracion;
GO

IF DB_NAME() <> N'Hospital_DB4_Integracion'
    THROW 50000, N'Base de datos incorrecta.', 1;

IF @@TRANCOUNT <> 0
    THROW 50000, N'Existe una transaccion abierta.', 1;

SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    -- =====================================================
    -- 1. VALIDACION DE DIAGNOSTICOS
    -- =====================================================

    ALTER TABLE dbo.Citas
    DROP CONSTRAINT CK_Citas_Atendida;

    ALTER TABLE dbo.Citas WITH CHECK
    ADD CONSTRAINT CK_Citas_Atendida CHECK
    (
        Estado <> N'Atendida'
        OR
        NULLIF(
            LTRIM(RTRIM(
                REPLACE(
                    REPLACE(
                        REPLACE(Diagnostico, NCHAR(9), N' '),
                        NCHAR(10), N' '
                    ),
                    NCHAR(13), N' '
                )
            )), N''
        ) IS NOT NULL
    );

    -- =====================================================
    -- 2. VALIDACION DE TIEMPOS DE ATENCION
    -- =====================================================

    ALTER TABLE dbo.Citas
    DROP CONSTRAINT CK_Citas_Tiempos;

    ALTER TABLE dbo.Citas WITH CHECK
    ADD CONSTRAINT CK_Citas_Tiempos CHECK
    (
        (
            HoraInicioAtencion IS NULL
            OR HoraLlegada IS NULL
            OR HoraInicioAtencion >= HoraLlegada
        )
        AND
        (
            HoraFinAtencion IS NULL
            OR HoraInicioAtencion IS NULL
            OR HoraFinAtencion >= HoraInicioAtencion
        )
        AND
        (
            Estado NOT IN
                (N'EnEspera', N'EnAtencion', N'Atendida')
            OR HoraLlegada IS NOT NULL
        )
        AND
        (
            Estado NOT IN (N'EnAtencion', N'Atendida')
            OR HoraInicioAtencion IS NOT NULL
        )
        AND
        (
            Estado <> N'Atendida'
            OR HoraFinAtencion IS NOT NULL
        )
    );

    -- =====================================================
    -- 3. VALIDACION DE FECHAS DE CONTROL
    -- =====================================================

    ALTER TABLE dbo.Citas
    DROP CONSTRAINT CK_Citas_Control;

    ALTER TABLE dbo.Citas WITH CHECK
    ADD CONSTRAINT CK_Citas_Control CHECK
    (
        RequiereControl = 0
        OR
        (
            FechaControlSugerida IS NOT NULL
            AND
            (
                HoraFinAtencion IS NULL
                OR FechaControlSugerida >=
                   CAST(HoraFinAtencion AS DATE)
            )
        )
    );

    -- =====================================================
    -- 4. PROTECCION DE CITAS ATENDIDAS
    -- =====================================================

    EXEC sys.sp_executesql N'
    ALTER TRIGGER dbo.TR_Citas_ProtegerHistorialMedico
    ON dbo.Citas
    AFTER UPDATE
    AS
    BEGIN
        SET NOCOUNT ON;

        -- Proteger historial medico.
        IF UPDATE(PacienteId) OR UPDATE(Estado)
        BEGIN
            IF EXISTS
            (
                SELECT 1
                FROM inserted AS i
                INNER JOIN dbo.HistorialMedico AS h
                    ON h.CitaId = i.CitaId
                WHERE h.PacienteId <> i.PacienteId
                   OR i.Estado <> N''Atendida''
            )
            BEGIN
                THROW 51016,
                    N''No se puede modificar la cita: existen registros de historial medico asociados que requieren el mismo paciente y estado Atendida.'',
                    1;
            END;
        END;

        -- Proteger paciente y medico de incapacidades.
        IF UPDATE(PacienteId) OR UPDATE(EmpleadoId)
        BEGIN
            IF EXISTS
            (
                SELECT 1
                FROM inserted AS i
                INNER JOIN dbo.RecomendacionesReposo AS r
                    ON r.CitaId = i.CitaId
                WHERE r.PacienteId <> i.PacienteId
                   OR r.EmpleadoId <> i.EmpleadoId
            )
            BEGIN
                THROW 52103,
                    N''No se puede modificar la cita: existen incapacidades vinculadas al paciente y medico originales.'',
                    1;
            END;
        END;

        -- Proteger estado de citas con incapacidades.
        IF UPDATE(Estado)
        BEGIN
            IF EXISTS
            (
                SELECT 1
                FROM inserted AS i
                INNER JOIN dbo.RecomendacionesReposo AS r
                    ON r.CitaId = i.CitaId
                WHERE i.Estado <> N''Atendida''
            )
            BEGIN
                THROW 52104,
                    N''No se puede cambiar el estado: la cita tiene incapacidades vinculadas y debe permanecer Atendida.'',
                    1;
            END;
        END;

        -- Impedir cambios de estado en citas atendidas.
        IF UPDATE(Estado)
        BEGIN
            IF EXISTS
            (
                SELECT 1
                FROM inserted AS i
                INNER JOIN deleted AS d
                    ON d.CitaId = i.CitaId
                WHERE d.Estado = N''Atendida''
                  AND i.Estado <> N''Atendida''
            )
            BEGIN
                THROW 52105,
                    N''No se puede cambiar el estado de una cita atendida.'',
                    1;
            END;
        END;
    END;';
    -- =====================================================
    -- 5. RESULTADOS DE CONSULTA MEDICA
    -- =====================================================

    IF COL_LENGTH(N'dbo.Citas', N'ResultadosConsulta') IS NULL
    BEGIN
        ALTER TABLE dbo.Citas
        ADD ResultadosConsulta NVARCHAR(1000) NULL;
    END;

    -- Verificar que la columna tenga la estructura correcta.
    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.columns
        WHERE object_id = OBJECT_ID(N'dbo.Citas')
          AND name = N'ResultadosConsulta'
          AND user_type_id = TYPE_ID(N'nvarchar')
          AND max_length = 2000
          AND is_nullable = 1
    )
        THROW 53030,
            N'La columna ResultadosConsulta tiene una estructura incorrecta.',
            1;
    -- =====================================================
    -- 6. CONTROL DE EPISODIOS ACTIVOS DUPLICADOS
    -- =====================================================

    SET ANSI_NULLS ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET QUOTED_IDENTIFIER ON;
    SET NUMERIC_ROUNDABORT OFF;

    -- Verificar que no existan episodios activos duplicados.
    IF EXISTS
    (
        SELECT 1
        FROM dbo.PacientesEnfermedades
        WHERE Activa = 1
        GROUP BY PacienteId, EnfermedadId
        HAVING COUNT(*) > 1
    )
        THROW 53060,
            N'Existen episodios activos duplicados.',
            1;

    -- Crear el indice si todavia no existe.
    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.indexes
        WHERE object_id =
            OBJECT_ID(N'dbo.PacientesEnfermedades')
          AND name =
            N'UX_PacientesEnfermedades_EpisodioActivo'
    )
    BEGIN

        CREATE UNIQUE INDEX UX_PacientesEnfermedades_EpisodioActivo
        ON dbo.PacientesEnfermedades
        (
            PacienteId,
            EnfermedadId
        )
        WHERE Activa = 1;

    END;

    -- Verificar la estructura del indice.
    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.indexes AS i
        WHERE i.object_id =
            OBJECT_ID(N'dbo.PacientesEnfermedades')
          AND i.name =
            N'UX_PacientesEnfermedades_EpisodioActivo'
          AND i.is_unique = 1
          AND i.has_filter = 1
          AND i.is_disabled = 0
          AND i.ignore_dup_key = 0
          AND i.is_hypothetical = 0
          AND REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
              i.filter_definition,
              N'(', N''), N')', N''), N'[', N''),
              N']', N''), N' ', N'') = N'Activa=1'
          AND INDEX_COL(
              N'dbo.PacientesEnfermedades',
              i.index_id, 1
          ) = N'PacienteId'
          AND INDEX_COL(
              N'dbo.PacientesEnfermedades',
              i.index_id, 2
          ) = N'EnfermedadId'
          AND
          (
              SELECT COUNT(*)
              FROM sys.index_columns AS ic
              WHERE ic.object_id = i.object_id
                AND ic.index_id = i.index_id
                AND ic.key_ordinal > 0
          ) = 2
    )
        THROW 53061,
            N'El indice de episodios activos tiene una estructura incorrecta.',
            1;
    -- =====================================================
    -- 7. CONTROL DE EVOLUCIONES MEDICAS DUPLICADAS
    -- =====================================================

    -- Verificar que no existan evoluciones duplicadas.
    IF EXISTS
    (
        SELECT 1
        FROM dbo.HistorialMedico
        WHERE CitaId IS NOT NULL
          AND TipoRegistro = N'Evolucion'
        GROUP BY CitaId
        HAVING COUNT(*) > 1
    )
        THROW 53062,
            N'Existen evoluciones duplicadas para una misma cita.',
            1;

    -- Crear el indice si todavia no existe.
    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.indexes
        WHERE object_id = OBJECT_ID(N'dbo.HistorialMedico')
          AND name = N'UX_HistorialMedico_EvolucionCita'
    )
    BEGIN

        CREATE UNIQUE INDEX UX_HistorialMedico_EvolucionCita
        ON dbo.HistorialMedico
        (
            CitaId
        )
        WHERE CitaId IS NOT NULL
          AND TipoRegistro = N'Evolucion';

    END;

    -- Verificar la estructura del indice.
    IF NOT EXISTS
    (
        SELECT 1
        FROM sys.indexes AS i
        WHERE i.object_id =
            OBJECT_ID(N'dbo.HistorialMedico')
          AND i.name =
            N'UX_HistorialMedico_EvolucionCita'
          AND i.is_unique = 1
          AND i.has_filter = 1
          AND i.is_disabled = 0
          AND i.ignore_dup_key = 0
          AND i.is_hypothetical = 0
          AND REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
              i.filter_definition,
              N'(', N''), N')', N''), N'[', N''),
              N']', N''), N' ', N'') =
              N'CitaIdISNOTNULLANDTipoRegistro=N''Evolucion'''
          AND INDEX_COL(
              N'dbo.HistorialMedico',
              i.index_id, 1
          ) = N'CitaId'
          AND
          (
              SELECT COUNT(*)
              FROM sys.index_columns AS ic
              WHERE ic.object_id = i.object_id
                AND ic.index_id = i.index_id
                AND ic.key_ordinal > 0
          ) = 1
    )
        THROW 53063,
            N'El indice del historial medico tiene una estructura incorrecta.',
            1;
    COMMIT TRANSACTION;

    SELECT
        N'APROBADO: Migracion aplicada correctamente'
        AS Resultado;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;

-- =========================================================
-- 5. VERIFICACION FINAL
-- =========================================================

SELECT
    name AS NombreRestriccion,
    is_disabled AS Deshabilitada,
    is_not_trusted AS NoConfiable
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'dbo.Citas')
  AND name IN
  (
      N'CK_Citas_Atendida',
      N'CK_Citas_Tiempos',
      N'CK_Citas_Control'
  )
ORDER BY name;

SELECT
    name AS NombreTrigger,
    is_disabled AS Deshabilitado,
    CASE
        WHEN OBJECT_DEFINITION(object_id)
             LIKE N'%THROW 52105%'
        THEN 1
        ELSE 0
    END AS NuevaValidacionImplementada
FROM sys.triggers
WHERE object_id =
    OBJECT_ID(N'dbo.TR_Citas_ProtegerHistorialMedico');

DBCC CHECKCONSTRAINTS ('dbo.Citas')
WITH ALL_CONSTRAINTS, ALL_ERRORMSGS;

SELECT @@TRANCOUNT AS TransaccionesAbiertas;
GO