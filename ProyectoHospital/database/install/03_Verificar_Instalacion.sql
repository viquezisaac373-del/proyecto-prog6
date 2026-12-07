-- Verificacion de solo lectura. Ejecutar despues de 01 y 02 y antes del alta de admin.
:on error exit
:setvar HospinomenalDB "Hospital_DB4_InstalacionQA"
USE [$(HospinomenalDB)];
GO
SET NOCOUNT ON;
IF DB_NAME() NOT IN (N'Hospital_DB4_InstalacionQA',N'Hospital_DB4_Integracion') OR DB_NAME()<>N'$(HospinomenalDB)' OR @@TRANCOUNT<>0
 THROW 51079,N'Destino incorrecto o transaccion abierta.',1;
SELECT DB_NAME() AS BaseDatos,SERVERPROPERTY('ProductVersion') AS VersionSQL,compatibility_level,collation_name
FROM sys.databases WHERE database_id=DB_ID();
SELECT tipo,esperados,observados,CASE WHEN esperados=observados THEN N'COINCIDE' ELSE N'REVISAR' END AS Resultado
FROM (VALUES
 (N'Tablas de aplicacion',39,(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'sysdiagrams')),
 (N'Procedimientos de aplicacion',21,(SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped=0 AND name NOT IN(N'sp_alterdiagram',N'sp_creatediagram',N'sp_dropdiagram',N'sp_helpdiagramdefinition',N'sp_helpdiagrams',N'sp_renamediagram',N'sp_upgraddiagrams'))),
 (N'Triggers',24,(SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0 AND parent_class=1)),
 (N'Vistas',8,(SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped=0)),
 (N'Funcion tabular',1,(SELECT COUNT(*) FROM sys.objects WHERE type=N'IF' AND is_ms_shipped=0)),
 (N'Secuencia de facturacion',1,(SELECT COUNT(*) FROM sys.sequences WHERE name=N'Seq_FacturaInterna')),
 (N'FK',63,(SELECT COUNT(*) FROM sys.foreign_keys)),
 (N'Rol SQL de registro',1,(SELECT COUNT(*) FROM sys.database_principals WHERE type=N'R' AND name=N'rol_registro_pacientes')),
 (N'Roles de aplicacion',4,(SELECT COUNT(*) FROM dbo.Roles)),
 (N'Enfermedades',15,(SELECT COUNT(*) FROM dbo.Enfermedades)),
 (N'Inventario',10,(SELECT COUNT(*) FROM dbo.Inventario)),
 (N'Medicamentos',10,(SELECT COUNT(*) FROM dbo.Medicamentos)),
 (N'Asociaciones de medicacion',10,(SELECT COUNT(*) FROM dbo.Medicacion)),
 (N'Productos vendibles',0,(SELECT COUNT(*) FROM dbo.Inventario WHERE Vendible=1)),
 (N'Usuarios',0,(SELECT COUNT(*) FROM dbo.Usuarios)),
 (N'Pacientes',0,(SELECT COUNT(*) FROM dbo.Pacientes)),
 (N'Empleados',0,(SELECT COUNT(*) FROM dbo.Empleados)),
 (N'Clientes',0,(SELECT COUNT(*) FROM dbo.Clientes)),
 (N'Citas',0,(SELECT COUNT(*) FROM dbo.Citas)),
 (N'Ventas',0,(SELECT COUNT(*) FROM dbo.Ventas)),
 (N'Movimientos',0,(SELECT COUNT(*) FROM dbo.MovimientosInventario)),
 (N'FK deshabilitadas o no confiables',0,(SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)),
 (N'CHECK deshabilitados o no confiables',0,(SELECT COUNT(*) FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)),
 (N'Triggers deshabilitados',0,(SELECT COUNT(*) FROM sys.triggers WHERE is_disabled=1)),
 (N'Tablas sin PK',0,(SELECT COUNT(*) FROM sys.tables t WHERE t.is_ms_shipped=0 AND NOT EXISTS(SELECT 1 FROM sys.key_constraints k WHERE k.parent_object_id=t.object_id AND k.type=N'PK'))),
 (N'Transacciones abiertas',0,@@TRANCOUNT)
) v(tipo,esperados,observados);
SELECT e.Nombre AS EnfermedadSinAsociacion FROM dbo.Enfermedades e WHERE e.Activa=1 AND NOT EXISTS(SELECT 1 FROM dbo.Medicacion x JOIN dbo.Medicamentos m ON m.MedicamentoId=x.MedicamentoId AND m.Activo=1 WHERE x.EnfermedadId=e.EnfermedadId) ORDER BY e.Nombre;
-- Revisar manualmente resultados y mensajes de DBCC, no asumir aprobacion automatica.
DBCC CHECKDB WITH NO_INFOMSGS, ALL_ERRORMSGS;
DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS, ALL_ERRORMSGS;
SELECT @@TRANCOUNT AS TransaccionesAbiertas;
GO
