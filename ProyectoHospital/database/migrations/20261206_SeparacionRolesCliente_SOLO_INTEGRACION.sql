/* QA final: prohibe combinar Cliente con cualquier otro rol asignado.
   No borra cuentas, no cambia permisos existentes. No instala si hay conflictos.
   No exige vinculo al insertar UsuarioRol: el registro cliente lo crea después,
   dentro de la misma transaccion. */
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME()<>N'Hospital_DB4_Integracion' OR @@TRANCOUNT<>0
    THROW 52400,N'Base incorrecta o transaccion abierta.',1;
DECLARE @Aplicar BIT=0;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @N BIGINT;
    SELECT @N=COUNT_BIG(*) FROM dbo.UsuarioRol WITH(TABLOCKX,HOLDLOCK);
    IF EXISTS (SELECT ur.UsuarioId FROM dbo.UsuarioRol ur JOIN dbo.Roles r ON r.RolId=ur.RolId
       GROUP BY ur.UsuarioId HAVING COUNT(*)>1 AND SUM(CASE WHEN r.Nombre_del_Rol=N'Cliente' THEN 1 ELSE 0 END)>0)
       THROW 52401,N'Existen roles incompatibles; revisar cuentas antes de instalar.',1;
    IF OBJECT_ID(N'dbo.TR_UsuarioRol_SepararCliente',N'TR') IS NOT NULL
       AND OBJECT_DEFINITION(OBJECT_ID(N'dbo.TR_UsuarioRol_SepararCliente')) NOT LIKE N'%52402%'
       THROW 52403,N'Trigger existente desconocido.',1;
    EXEC sys.sp_executesql N'CREATE OR ALTER TRIGGER dbo.TR_UsuarioRol_SepararCliente ON dbo.UsuarioRol AFTER INSERT, UPDATE AS
    BEGIN
      SET NOCOUNT ON;
      IF EXISTS (SELECT ur.UsuarioId FROM dbo.UsuarioRol ur WITH(UPDLOCK,HOLDLOCK)
        JOIN dbo.Roles r ON r.RolId=ur.RolId
        JOIN (SELECT DISTINCT UsuarioId FROM inserted) i ON i.UsuarioId=ur.UsuarioId
        GROUP BY ur.UsuarioId HAVING COUNT(*)>1 AND SUM(CASE WHEN r.Nombre_del_Rol=N''Cliente'' THEN 1 ELSE 0 END)>0)
        THROW 52402,N''Cliente no puede combinarse con otros roles en la misma cuenta.'',1;
    END;';
    IF @Aplicar=1 BEGIN COMMIT; SELECT N'APLICADA' AS Resultado; END
    ELSE BEGIN ROLLBACK; SELECT N'PRUEBA REVERTIDA' AS Resultado; END;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    THROW;
END CATCH;
SELECT @@TRANCOUNT AS TransaccionesAbiertas, OBJECT_ID(N'dbo.TR_UsuarioRol_SepararCliente',N'TR') AS TriggerRoles;
