/*
    MIGRACION: BUSCADOR DE EXPEDIENTES CLINICOS

    Objetivos:
    - Buscar expedientes por nombre o apellidos.
    - Buscar por numero de identificacion.
    - Buscar por ID del paciente.
    - Buscar por ID de la cita.
    - Consultar expedientes sin depender de una cita.
    - Centralizar las validaciones de autorizacion.
    - Conservar la auditoria y la informacion existente.
*/

USE Hospital_DB4_Integracion;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

IF @@TRANCOUNT <> 0
    THROW 54800,
        N'Existen transacciones abiertas.',
        1;

BEGIN TRY

    BEGIN TRANSACTION;

    -- =================================================
    -- 1. FUNCION DE AUTORIZACION DE EXPEDIENTES.
    -- =================================================

    EXEC sys.sp_executesql N'

    CREATE OR ALTER FUNCTION
        dbo.ufn_PacientesExpedienteAutorizados
    (
        @UsuarioId INT
    )
    RETURNS TABLE
    AS
    RETURN
    (
        SELECT p.PacienteId

        FROM dbo.Pacientes AS p

        WHERE p.Activo = 1

          AND EXISTS
          (
              SELECT 1

              FROM dbo.Usuarios AS u

              INNER JOIN dbo.UsuarioRol AS ur
                  ON ur.UsuarioId = u.UsuarioId

              INNER JOIN dbo.Roles AS r
                  ON r.RolId = ur.RolId

              LEFT JOIN dbo.Empleados AS e
                  ON e.EmpleadoId = u.EmpleadoId

              WHERE u.UsuarioId = @UsuarioId
                AND u.Activo = 1
                AND r.Activo = 1

                AND
                (
                    r.Nombre_del_Rol = N''Administrador''

                    OR

                    (
                        r.Nombre_del_Rol = N''Medico''
                        AND e.Activo = 1
                        AND e.EsMedico = 1

                        AND EXISTS
                        (
                            SELECT 1
                            FROM dbo.Citas AS c

                            WHERE c.PacienteId = p.PacienteId
                              AND c.EmpleadoId = e.EmpleadoId

                              AND c.Estado IN
                              (
                                  N''Programada'',
                                  N''EnEspera'',
                                  N''EnAtencion'',
                                  N''Atendida''
                              )
                        )
                    )
                )
          )
    );

    ';

    -- =================================================
    -- 2. PROCEDIMIENTO BUSCADOR DE EXPEDIENTES.
    -- =================================================

    EXEC sys.sp_executesql N'

    CREATE OR ALTER PROCEDURE
        dbo.usp_BuscarExpedientesClinicos

        @TipoBusqueda NVARCHAR(20),
        @Buscar NVARCHAR(250)

    AS
    BEGIN

        SET NOCOUNT ON;

        DECLARE @UsuarioId INT =
            TRY_CONVERT(
                INT,
                SESSION_CONTEXT(N''UsuarioId'')
            );

        -- VALIDAR USUARIO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 54810,
                N''No se ha identificado al usuario autenticado.'',
                1;

        -- VALIDAR ROL.

        IF NOT EXISTS
        (
            SELECT 1

            FROM dbo.Usuarios AS u

            INNER JOIN dbo.UsuarioRol AS ur
                ON ur.UsuarioId = u.UsuarioId

            INNER JOIN dbo.Roles AS r
                ON r.RolId = ur.RolId

            LEFT JOIN dbo.Empleados AS e
                ON e.EmpleadoId = u.EmpleadoId

            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND r.Activo = 1

              AND
              (
                  r.Nombre_del_Rol = N''Administrador''

                  OR

                  (
                      r.Nombre_del_Rol = N''Medico''
                      AND e.Activo = 1
                      AND e.EsMedico = 1
                  )
              )
        )
            THROW 53093,
                N''El usuario no esta autorizado para buscar expedientes clinicos.'',
                1;

        -- VALIDAR CRITERIO DE BUSQUEDA.

        IF @TipoBusqueda IS NULL
           OR @TipoBusqueda NOT IN
           (
               N''Nombre'',
               N''Identificacion'',
               N''IdPaciente'',
               N''IdCita''
           )
            THROW 54811,
                N''El criterio de busqueda no es valido.'',
                1;

        SET @Buscar =
            NULLIF(LTRIM(RTRIM(@Buscar)), N'''');

        IF @Buscar IS NULL
            THROW 54812,
                N''Debe ingresar un valor para realizar la busqueda.'',
                1;

        DECLARE @Id INT =
            TRY_CONVERT(INT, @Buscar);

        IF @TipoBusqueda IN
        (
            N''IdPaciente'',
            N''IdCita''
        )
        AND
        (
            @Id IS NULL
            OR @Id <= 0
        )
            THROW 54813,
                N''Debe ingresar un identificador numerico valido.'',
                1;

        -- AUDITORIA DE BUSQUEDA.
        -- No almacenar nombres ni identificaciones buscadas.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N''BUSCAR_EXPEDIENTES_CLINICOS'',
            N''Pacientes'',
            NULL,
            NULL,
            CONCAT(
                N''Criterio de busqueda='',
                @TipoBusqueda
            ),
            N''usp_BuscarExpedientesClinicos''
        );

        -- OBTENER PACIENTES AUTORIZADOS.

        SELECT TOP (100)

            p.PacienteId,

            p.Numero_Identificacion
                AS NumeroIdentificacion,

            CONCAT(
                p.Nombre,
                N'' '',
                p.Apellidos
            ) AS NombreCompleto,

            p.TipoSangre,

            cita.CitaId,

            cita.Fecha_Hora
                AS FechaUltimaCita,

            cita.Estado
                AS EstadoCita

        FROM dbo.Pacientes AS p

        INNER JOIN
            dbo.ufn_PacientesExpedienteAutorizados(
                @UsuarioId
            ) AS permiso

            ON permiso.PacienteId = p.PacienteId

        OUTER APPLY
        (
            SELECT TOP (1)
                c.CitaId,
                c.Fecha_Hora,
                c.Estado

            FROM dbo.Citas AS c

            WHERE c.PacienteId = p.PacienteId

              AND
              (
                  @TipoBusqueda <> N''IdCita''
                  OR c.CitaId = @Id
              )

            ORDER BY
                c.Fecha_Hora DESC,
                c.CitaId DESC

        ) AS cita

        WHERE
        (
            @TipoBusqueda = N''Nombre''

            AND CHARINDEX(
                @Buscar,
                CONCAT(
                    p.Nombre,
                    N'' '',
                    p.Apellidos
                )
            ) > 0
        )

        OR
        (
            @TipoBusqueda = N''Identificacion''
            AND p.Numero_Identificacion = @Buscar
        )

        OR
        (
            @TipoBusqueda = N''IdPaciente''
            AND p.PacienteId = @Id
        )

        OR
        (
            @TipoBusqueda = N''IdCita''
            AND cita.CitaId = @Id
        )

        ORDER BY
            p.Apellidos,
            p.Nombre,
            p.PacienteId;

    END;

    ';

    -- =================================================
    -- 3. ACTUALIZAR PROCEDIMIENTO EXISTENTE.
    -- =================================================

    DECLARE @Codigo NVARCHAR(MAX) =
        OBJECT_DEFINITION(
            OBJECT_ID(N'dbo.usp_ConsultarExpedienteClinico')
        );

    IF @Codigo IS NULL
        THROW 54801,
            N'No se encontro el procedimiento del expediente.',
            1;

    -- Incorporar parametro opcional de paciente.
    -- Conservar compatibilidad con las llamadas existentes.

    IF CHARINDEX(
        N'@PacienteIdBusqueda',
        @Codigo
    ) = 0
    BEGIN

        DECLARE @FirmaAnterior NVARCHAR(50) =
            N'@CitaId INT';

        DECLARE @PosicionFirma INT =
            CHARINDEX(@FirmaAnterior, @Codigo);

        IF @PosicionFirma = 0
            THROW 54802,
                N'No se encontro la firma esperada.',
                1;

        SET @Codigo = STUFF
        (
            @Codigo,
            @PosicionFirma,
            LEN(@FirmaAnterior),

            N'@CitaId INT = NULL,
              @PacienteIdBusqueda INT = NULL'
        );

    END;

    -- =================================================
    -- 4. REEMPLAZAR VALIDACIONES DE ACCESO.
    -- =================================================

    DECLARE @Inicio INT =
        CHARINDEX(
            N'-- 3. VALIDAR IDENTIFICADOR DE CITA.',
            @Codigo
        );

    -- Permitir reejecutar la migracion.

    IF @Inicio = 0
        SET @Inicio = CHARINDEX(
            N'-- 3. VALIDAR CRITERIO DEL EXPEDIENTE.',
            @Codigo
        );

    DECLARE @Fin INT =
        CHARINDEX(
            N'-- 8. OBTENER DATOS DEL PACIENTE.',
            @Codigo
        );

    IF @Inicio = 0 OR @Fin <= @Inicio
        THROW 54803,
            N'No se encontraron las validaciones esperadas.',
            1;

    DECLARE @Validaciones NVARCHAR(MAX) = N'

        -- 3. VALIDAR CRITERIO DEL EXPEDIENTE.

        IF
        (
            @CitaId IS NULL
            AND @PacienteIdBusqueda IS NULL
        )
        OR
        (
            @CitaId IS NOT NULL
            AND @PacienteIdBusqueda IS NOT NULL
        )
        OR
        (
            @CitaId IS NOT NULL
            AND @CitaId <= 0
        )
        OR
        (
            @PacienteIdBusqueda IS NOT NULL
            AND @PacienteIdBusqueda <= 0
        )
            THROW 53091,
                N''Debe indicar una cita o un paciente valido.'',
                1;

        -- 4. IDENTIFICAR PACIENTE.

        IF @CitaId IS NOT NULL
        BEGIN

            SELECT
                @PacienteId = PacienteId,
                @EmpleadoId = EmpleadoId,
                @Estado = Estado

            FROM dbo.Citas WITH (HOLDLOCK)

            WHERE CitaId = @CitaId;

        END
        ELSE
        BEGIN

            SET @PacienteId = @PacienteIdBusqueda;

        END;

        -- 5. VALIDAR AUTORIZACION DEL USUARIO.

        IF NOT EXISTS
        (
            SELECT 1

            FROM
                dbo.ufn_PacientesExpedienteAutorizados(
                    @UsuarioId
                ) AS permiso

            WHERE permiso.PacienteId = @PacienteId
        )
            THROW 53093,
                N''El expediente no existe o el usuario no esta autorizado para consultarlo.'',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)

            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53094,
                N''El paciente no existe o se encuentra inactivo.'',
                1;

        -- 7. CONSULTA INDEPENDIENTE DEL ESTADO DE CITA.
        -- No modifica citas ni informacion clinica.

        ';

    SET @Codigo = STUFF
    (
        @Codigo,
        @Inicio,
        @Fin - @Inicio,
        @Validaciones
    );

    -- =================================================
    -- 5. CONSERVAR Y ADAPTAR AUDITORIA.
    -- =================================================

    DECLARE @InicioAuditoria INT =
        CHARINDEX(
            N'-- 12. REGISTRAR AUDITORIA DE CONSULTA.',
            @Codigo
        );

    DECLARE @FinAuditoria INT =
        CHARINDEX(
            N'-- 13. CONFIRMAR OPERACION.',
            @Codigo
        );

    IF @InicioAuditoria = 0
       OR @FinAuditoria <= @InicioAuditoria
        THROW 54804,
            N'No se encontro el bloque de auditoria.',
            1;

    DECLARE @Auditoria NVARCHAR(MAX) = N'

        -- 12. REGISTRAR AUDITORIA DE CONSULTA.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N''CONSULTAR_EXPEDIENTE_CLINICO'',
            N''Pacientes'',
            CONVERT(NVARCHAR(100), @PacienteId),
            NULL,
            CONCAT(
                N''Expediente consultado; CitaId='',
                COALESCE(
                    CONVERT(NVARCHAR(20), @CitaId),
                    N''Sin cita''
                )
            ),
            N''usp_ConsultarExpedienteClinico''
        );

        ';

    SET @Codigo = STUFF
    (
        @Codigo,
        @InicioAuditoria,
        @FinAuditoria - @InicioAuditoria,
        @Auditoria
    );

    -- =================================================
    -- 6. APLICAR PROCEDIMIENTO ACTUALIZADO.
    -- =================================================

    DECLARE @Encabezado INT =
        CHARINDEX(
            N'PROCEDURE',
            UPPER(@Codigo)
        );

    IF @Encabezado = 0
        THROW 54805,
            N'Encabezado del procedimiento no reconocido.',
            1;

    SET @Codigo =
        N'CREATE OR ALTER ' +
        SUBSTRING(
            @Codigo,
            @Encabezado,
            LEN(@Codigo)
        );

    EXEC sys.sp_executesql @Codigo;

    COMMIT TRANSACTION;

    SELECT
        N'APROBADO: Buscador de expedientes implementado'
        AS Resultado;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;
GO

-- =====================================================
-- 7. VERIFICACION FINAL.
-- =====================================================

SELECT
    name AS Objeto,
    type_desc AS Tipo,
    modify_date AS FechaModificacion

FROM sys.objects

WHERE object_id IN
(
    OBJECT_ID(
        N'dbo.ufn_PacientesExpedienteAutorizados'
    ),
    OBJECT_ID(
        N'dbo.usp_BuscarExpedientesClinicos'
    ),
    OBJECT_ID(
        N'dbo.usp_ConsultarExpedienteClinico'
    )
);

SELECT
    name AS Parametro,
    TYPE_NAME(user_type_id) AS TipoDato

FROM sys.parameters

WHERE object_id =
    OBJECT_ID(N'dbo.usp_ConsultarExpedienteClinico');

SELECT @@TRANCOUNT AS TransaccionesAbiertas;