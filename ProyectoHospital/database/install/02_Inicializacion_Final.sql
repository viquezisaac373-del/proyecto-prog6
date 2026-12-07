-- Datos iniciales academicos. Ejecutar despues de 01, en modo SQLCMD.
-- Fuente: roles del RPT del 07/12/2026 y catalogos versionados del 05 y 06/12/2026.
-- No son datos clinicos validados ni un protocolo de tratamiento.
-- No incluye usuarios, pacientes, ventas, stock, precios comerciales ni datos QA.
:on error exit
:setvar HospinomenalDB "Hospital_DB4_InstalacionQA"
USE [$(HospinomenalDB)];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME() NOT IN (N'Hospital_DB4_InstalacionQA',N'Hospital_DB4_Integracion') OR DB_NAME()<>N'$(HospinomenalDB)' OR @@TRANCOUNT<>0
    THROW 51074,N'Destino incorrecto o transaccion abierta.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'sysdiagrams')<>39
    THROW 51075,N'No coincide el esquema consolidado.',1;
BEGIN TRY
 BEGIN TRANSACTION;
 -- Instalacion nueva exclusivamente. No sobrescribir datos ni reutilizar IDs.
 IF EXISTS(SELECT 1 FROM dbo.Roles WITH(UPDLOCK,HOLDLOCK)) OR EXISTS(SELECT 1 FROM dbo.Usuarios WITH(UPDLOCK,HOLDLOCK))
 OR EXISTS(SELECT 1 FROM dbo.Pacientes) OR EXISTS(SELECT 1 FROM dbo.Empleados) OR EXISTS(SELECT 1 FROM dbo.Clientes)
 OR EXISTS(SELECT 1 FROM dbo.Enfermedades) OR EXISTS(SELECT 1 FROM dbo.Inventario) OR EXISTS(SELECT 1 FROM dbo.Medicamentos) OR EXISTS(SELECT 1 FROM dbo.Medicacion)
 OR EXISTS(SELECT 1 FROM dbo.Citas) OR EXISTS(SELECT 1 FROM dbo.Ventas) OR EXISTS(SELECT 1 FROM dbo.MovimientosInventario)
    THROW 51076,N'La base no esta vacia. No repetir ni ejecutar sobre la base de presentacion.',1;
 INSERT dbo.Roles(Nombre_del_Rol,Descripcion,Activo) VALUES
 (N'Administrador',N'Acceso administrativo de pruebas.',1),
 (N'Medico',N'Profesional médico autorizado para funciones clínicas.',1),
 (N'Secretaria',N'Personal administrativo de recepción.',1),
 (N'Cliente',N'Acceso limitado del cliente a servicios comerciales propios.',1);
 INSERT dbo.Enfermedades(Nombre,CodigoCIE10,Descripcion,Sintomas,Tratamiento_General,Prevencion,Especialidad,Activa) VALUES
 (N'Hipertension arterial',NULL,N'Presion arterial elevada de forma sostenida',N'Dolor de cabeza, mareos',N'Antihipertensivos y control de sal',N'Dieta sana, ejercicio',N'Medicina interna',1),
 (N'Diabetes mellitus tipo 2',NULL,N'Alteracion del metabolismo de la glucosa',N'Sed excesiva, fatiga, orinar seguido',N'Dieta, ejercicio y antidiabeticos',N'Peso saludable, ejercicio',N'Endocrinologia',1),
 (N'Asma',NULL,N'Inflamacion cronica de las vias respiratorias',N'Tos, silbidos, falta de aire',N'Broncodilatadores y corticoides inhalados',N'Evitar alergenos',N'Neumologia',1),
 (N'Gripe (influenza)',NULL,N'Infeccion viral respiratoria',N'Fiebre, tos, dolor muscular',N'Reposo, hidratacion, antipireticos',N'Vacuna anual',N'Medicina general',1),
 (N'Dengue',NULL,N'Infeccion viral transmitida por mosquito',N'Fiebre alta, dolor de ojos, erupcion',N'Hidratacion y control medico',N'Eliminar criaderos de mosquito',N'Infectologia',1),
 (N'Neumonia',NULL,N'Infeccion de los pulmones',N'Fiebre, tos con flema, dolor toracico',N'Antibioticos y reposo',N'Vacunas, no fumar',N'Neumologia',1),
 (N'Gastritis',NULL,N'Inflamacion de la mucosa del estomago',N'Ardor, nauseas, dolor abdominal',N'Protectores gastricos, dieta',N'Evitar irritantes',N'Gastroenterologia',1),
 (N'Infeccion urinaria',NULL,N'Infeccion de las vias urinarias',N'Ardor al orinar, urgencia',N'Antibioticos e hidratacion',N'Hidratacion, higiene',N'Urologia',1),
 (N'Anemia',NULL,N'Baja concentracion de hemoglobina',N'Cansancio, palidez, mareos',N'Hierro y dieta rica en hierro',N'Alimentacion balanceada',N'Hematologia',1),
 (N'Migrana',NULL,N'Cefalea recurrente intensa',N'Dolor pulsatil, sensibilidad a la luz',N'Analgesicos y tratamiento preventivo',N'Identificar desencadenantes',N'Neurologia',1),
 (N'Gastroenteritis',NULL,N'Infeccion del tracto digestivo',N'Diarrea, vomito, fiebre',N'Hidratacion oral',N'Higiene de manos y alimentos',N'Medicina general',1),
 (N'Hipotiroidismo',NULL,N'Tiroides poco activa',N'Cansancio, aumento de peso, frio',N'Levotiroxina',N'Control periodico',N'Endocrinologia',1),
 (N'Artritis',NULL,N'Inflamacion de las articulaciones',N'Dolor, rigidez, hinchazon',N'Antiinflamatorios y fisioterapia',N'Actividad fisica moderada',N'Reumatologia',1),
 (N'Bronquitis',NULL,N'Inflamacion de los bronquios',N'Tos persistente, flema',N'Reposo, hidratacion, broncodilatadores',N'No fumar',N'Neumologia',1),
 (N'Conjuntivitis',NULL,N'Inflamacion de la conjuntiva del ojo',N'Enrojecimiento, picazon, secrecion',N'Gotas oftalmicas',N'Higiene de manos',N'Oftalmologia',1);
 DECLARE @Datos TABLE(Codigo nvarchar(50) PRIMARY KEY,Nombre nvarchar(200),Enfermedad nvarchar(150),Presentacion nvarchar(100),Via nvarchar(30),Indicaciones nvarchar(500),Restricciones nvarchar(500),Receta bit);
 INSERT @Datos VALUES
 (N'MED-003',N'Omeprazol 20 mg',N'Gastritis',N'Cápsulas de 20 mg',N'Oral',N'Afecciones gástricas según valoración profesional.',N'Requiere valoración profesional; no constituye pauta de tratamiento.',1),
 (N'MED-004',N'Losartán 50 mg',N'Hipertension arterial',N'Tabletas de 50 mg',N'Oral',N'Hipertensión según valoración profesional.',N'Supervisión profesional; verificar contraindicaciones.',1),
 (N'MED-005',N'Metformina 850 mg',N'Diabetes mellitus tipo 2',N'Tabletas de 850 mg',N'Oral',N'Diabetes tipo 2 según valoración profesional.',N'Supervisión profesional; verificar contraindicaciones.',1),
 (N'MED-006',N'Ibuprofeno 400 mg',N'Artritis',N'Tabletas de 400 mg',N'Oral',N'Manejo sintomático según valoración profesional.',N'Verificar contraindicaciones; no utilizar en sospecha de dengue.',0),
 (N'MED-007',N'Salbutamol',N'Asma',N'Inhalador',N'Inhalatoria',N'Broncoespasmo según valoración profesional.',N'Supervisión profesional y verificación de técnica.',1),
 (N'MED-008',N'Tobramicina 0.3%',N'Conjuntivitis',N'Solución oftálmica',N'Oftálmica',N'Solo conjuntivitis bacteriana cuando esté indicada por el profesional.',N'No aplicar a todas las conjuntivitis; requiere valoración profesional.',1),
 (N'MED-009',N'Levotiroxina 50 mcg',N'Hipotiroidismo',N'Tabletas de 50 mcg',N'Oral',N'Hipotiroidismo según valoración profesional.',N'Requiere seguimiento y ajuste individual por profesional.',1),
 (N'MED-010',N'Sulfato ferroso',N'Anemia',N'Tabletas',N'Oral',N'Solo anemia por deficiencia de hierro confirmada según valoración.',N'No aplicar a todas las anemias; requiere valoración profesional.',0),
 (N'MED-011',N'Hidroclorotiazida 25 mg',N'Hipertension arterial',N'Tabletas de 25 mg',N'Oral',N'Hipertensión según valoración profesional.',N'Supervisión profesional; verificar contraindicaciones.',1),
 (N'MED-012',N'Sales de rehidratación oral',N'Gastroenteritis',N'Sobres',N'Oral',N'Reposición de líquidos y electrolitos según valoración.',N'Valorar gravedad y necesidad de atención profesional.',0);
 IF EXISTS(SELECT 1 FROM @Datos d WHERE (SELECT COUNT(*) FROM dbo.Enfermedades e WHERE e.Nombre=d.Enfermedad AND e.Activa=1)<>1)
    THROW 51077,N'Enfermedad no encontrada o ambigua.',1;
 INSERT dbo.Inventario(Nombre_del_Producto,Categoria,Descripcion,Codigo,StockMinimo,PrecioVenta,Vendible,FechaVencimiento,Activo)
 SELECT Nombre,N'Medicamentos',N'Artículo de catálogo farmacológico',Codigo,1,0,0,NULL,1 FROM @Datos;
 INSERT dbo.Medicamentos(InventarioId,Presentacion,ViaAdministracion,Indicaciones_Uso,Restricciones,FrecuenciaHoras,Requiere_Receta,Activo)
 SELECT i.InventarioId,d.Presentacion,d.Via,d.Indicaciones,d.Restricciones,NULL,d.Receta,1 FROM @Datos d JOIN dbo.Inventario i ON i.Codigo=d.Codigo;
 INSERT dbo.Medicacion(EnfermedadId,MedicamentoId,Dosis,Periodicidad,IntervaloHoras,Tiempo_medicacion)
 SELECT e.EnfermedadId,m.MedicamentoId,NULL,NULL,NULL,NULL FROM @Datos d JOIN dbo.Enfermedades e ON e.Nombre=d.Enfermedad
 JOIN dbo.Inventario i ON i.Codigo=d.Codigo JOIN dbo.Medicamentos m ON m.InventarioId=i.InventarioId;
 IF (SELECT COUNT(*) FROM dbo.Roles)<>4 OR (SELECT COUNT(*) FROM dbo.Enfermedades)<>15 OR (SELECT COUNT(*) FROM dbo.Inventario)<>10
 OR (SELECT COUNT(*) FROM dbo.Medicamentos)<>10 OR (SELECT COUNT(*) FROM dbo.Medicacion)<>10
    THROW 51078,N'Conteos de inicializacion inesperados.',1;
 COMMIT TRANSACTION;
 SELECT N'Inicializacion completada' AS Resultado,@@TRANCOUNT AS TransaccionesAbiertas;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
 THROW;
END CATCH;
GO
