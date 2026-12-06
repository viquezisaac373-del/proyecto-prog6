/* HU37: persistir errores del buscador sin cambiar sus reglas ni resultados.
   Ejecutar después de 20261204_Migracion_BuscadorExpedienteClinico.sql.
   Solo integración; no ejecutar con transacciones abiertas. */
USE Hospital_DB4_Integracion;
GO
SET XACT_ABORT ON;
IF DB_NAME() <> N'Hospital_DB4_Integracion' OR @@TRANCOUNT <> 0
    THROW 54820, N'Entorno o transacción no válida.', 1;
IF OBJECT_ID(N'dbo.usp_BuscarExpedientesClinicos', N'P') IS NULL
   OR OBJECT_ID(N'dbo.ufn_PacientesExpedienteAutorizados', N'IF') IS NULL
   OR OBJECT_ID(N'dbo.BitacoraErrores', N'U') IS NULL
    THROW 54821, N'Faltan dependencias del buscador.', 1;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE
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

        BEGIN TRY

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

        END TRY
        BEGIN CATCH
            DECLARE @NumeroError INT = ERROR_NUMBER(),
                    @Severidad INT = ERROR_SEVERITY(),
                    @Linea INT = ERROR_LINE();
            -- No guardar criterios de búsqueda ni datos clínicos.
            DECLARE @Mensaje NVARCHAR(2000) =
                CASE @NumeroError
                    WHEN 54810 THEN N''Usuario autenticado no identificado.''
                    WHEN 53093 THEN N''Usuario no autorizado para buscar expedientes.''
                    WHEN 54811 THEN N''Criterio de búsqueda no válido.''
                    WHEN 54812 THEN N''Valor de búsqueda requerido.''
                    WHEN 54813 THEN N''Identificador numérico no válido.''
                    ELSE N''Error técnico al buscar expedientes clínicos.''
                END;
            -- No escribir en transacciones ajenas no confirmables.
            -- En llamadas MVC normales (autocommit), el registro persiste.
            IF XACT_STATE() <> -1
            BEGIN
                BEGIN TRY
                    INSERT INTO dbo.BitacoraErrores
                    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje, Resultado)
                    VALUES
                    (CASE WHEN EXISTS (SELECT 1 FROM dbo.Usuarios WHERE UsuarioId = @UsuarioId)
                          THEN @UsuarioId ELSE NULL END,
                     N''BUSCAR_EXPEDIENTES_CLINICOS'', N''usp_BuscarExpedientesClinicos'',
                     @NumeroError, @Severidad, @Linea, @Mensaje, N''Fallido'');
                END TRY
                BEGIN CATCH
                    -- No sustituir el error original si falla la bitácora.
                    SET @Mensaje = N''No se pudo registrar el error.'';
                END CATCH;
            END;
            THROW;
        END CATCH;
    END;';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
SELECT N'APROBADO: registro de errores del buscador instalado' AS Resultado,
       @@TRANCOUNT AS TransaccionesAbiertas;
GO
