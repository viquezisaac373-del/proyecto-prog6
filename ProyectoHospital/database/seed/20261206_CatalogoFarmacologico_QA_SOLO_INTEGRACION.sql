/* Catálogo de demostración, basado en los diez artículos propuestos por Maikol.
   NO es un protocolo de prescripción. Requiere revisión clínica por el equipo.
   Sin dosis, intervalos, precios, existencias ni fechas inventadas.
   Los diez artículos se mantienen NO VENDIBLES. Asociaciones por nombre, nunca por ID fijo.
   Ejecutar después del catálogo de 15 enfermedades. Prueba con rollback por defecto. */
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME()<>N'Hospital_DB4_Integracion' OR @@TRANCOUNT<>0
    THROW 54910,N'Base incorrecta o transaccion abierta.',1;
DECLARE @Aplicar BIT=0;
DECLARE @Datos TABLE(
 Codigo NVARCHAR(50) PRIMARY KEY, Nombre NVARCHAR(200), Enfermedad NVARCHAR(150),
 Descripcion NVARCHAR(300), Presentacion NVARCHAR(100), Via NVARCHAR(30),
 Indicaciones NVARCHAR(500), Restricciones NVARCHAR(500), Receta BIT
);
INSERT @Datos VALUES
(N'MED-003',N'Omeprazol 20 mg',N'Gastritis',N'Artículo de catálogo farmacológico',N'Cápsulas de 20 mg',N'Oral',N'Afecciones gástricas según valoración profesional.',N'Requiere valoración profesional; no constituye pauta de tratamiento.',1),
(N'MED-004',N'Losartán 50 mg',N'Hipertension arterial',N'Artículo de catálogo farmacológico',N'Tabletas de 50 mg',N'Oral',N'Hipertensión según valoración profesional.',N'Supervisión profesional; verificar contraindicaciones.',1),
(N'MED-005',N'Metformina 850 mg',N'Diabetes mellitus tipo 2',N'Artículo de catálogo farmacológico',N'Tabletas de 850 mg',N'Oral',N'Diabetes tipo 2 según valoración profesional.',N'Supervisión profesional; verificar contraindicaciones.',1),
(N'MED-006',N'Ibuprofeno 400 mg',N'Artritis',N'Artículo de catálogo farmacológico',N'Tabletas de 400 mg',N'Oral',N'Manejo sintomático según valoración profesional.',N'Verificar contraindicaciones; no utilizar en sospecha de dengue.',0),
(N'MED-007',N'Salbutamol',N'Asma',N'Artículo de catálogo farmacológico',N'Inhalador',N'Inhalatoria',N'Broncoespasmo según valoración profesional.',N'Supervisión profesional y verificación de técnica.',1),
(N'MED-008',N'Tobramicina 0.3%',N'Conjuntivitis',N'Artículo de catálogo farmacológico',N'Solución oftálmica',N'Oftálmica',N'Solo conjuntivitis bacteriana cuando esté indicada por el profesional.',N'No aplicar a todas las conjuntivitis; requiere valoración profesional.',1),
(N'MED-009',N'Levotiroxina 50 mcg',N'Hipotiroidismo',N'Artículo de catálogo farmacológico',N'Tabletas de 50 mcg',N'Oral',N'Hipotiroidismo según valoración profesional.',N'Requiere seguimiento y ajuste individual por profesional.',1),
(N'MED-010',N'Sulfato ferroso',N'Anemia',N'Artículo de catálogo farmacológico',N'Tabletas',N'Oral',N'Solo anemia por deficiencia de hierro confirmada según valoración.',N'No aplicar a todas las anemias; requiere valoración profesional.',0),
(N'MED-011',N'Hidroclorotiazida 25 mg',N'Hipertension arterial',N'Artículo de catálogo farmacológico',N'Tabletas de 25 mg',N'Oral',N'Hipertensión según valoración profesional.',N'Supervisión profesional; verificar contraindicaciones.',1),
(N'MED-012',N'Sales de rehidratación oral',N'Gastroenteritis',N'Artículo de catálogo farmacológico',N'Sobres',N'Oral',N'Reposición de líquidos y electrolitos según valoración.',N'Valorar gravedad y necesidad de atención profesional.',0);
BEGIN TRY
 BEGIN TRANSACTION;
 IF EXISTS (SELECT 1 FROM @Datos d WHERE (SELECT COUNT(*) FROM dbo.Enfermedades e WITH(UPDLOCK,HOLDLOCK) WHERE e.Nombre=d.Enfermedad AND e.Activa=1)<>1)
   THROW 54911,N'Falta una enfermedad activa o el nombre es ambiguo.',1;
 IF EXISTS (SELECT 1 FROM @Datos d JOIN dbo.Inventario i WITH(UPDLOCK,HOLDLOCK) ON i.Codigo=d.Codigo
 WHERE i.Nombre_del_Producto<>d.Nombre OR ISNULL(i.Categoria,N'')<>N'Medicamentos' OR i.Activo<>1 OR i.Vendible<>0 OR i.PrecioVenta<>0 OR ISNULL(i.Descripcion,N'')<>d.Descripcion)
   THROW 54912,N'Existe un código con datos diferentes. No se sobrescribirá.',1;
 IF EXISTS (SELECT 1 FROM @Datos d JOIN dbo.Inventario i WITH(UPDLOCK,HOLDLOCK) ON i.Nombre_del_Producto=d.Nombre AND i.Codigo<>d.Codigo)
   THROW 54913,N'Existe un medicamento con el mismo nombre y otro código.',1;
 INSERT dbo.Inventario (Nombre_del_Producto,Categoria,Descripcion,Codigo,StockMinimo,PrecioVenta,Vendible,FechaVencimiento,Activo)
 SELECT d.Nombre,N'Medicamentos',d.Descripcion,d.Codigo,1,0,0,NULL,1 FROM @Datos d
 WHERE NOT EXISTS(SELECT 1 FROM dbo.Inventario i WITH(UPDLOCK,HOLDLOCK) WHERE i.Codigo=d.Codigo);
 IF EXISTS (SELECT 1 FROM @Datos d JOIN dbo.Inventario i ON i.Codigo=d.Codigo
 JOIN dbo.Medicamentos m WITH(UPDLOCK,HOLDLOCK) ON m.InventarioId=i.InventarioId
 WHERE ISNULL(m.Presentacion,N'')<>d.Presentacion OR ISNULL(m.ViaAdministracion,N'')<>d.Via
 OR ISNULL(m.Indicaciones_Uso,N'')<>d.Indicaciones OR ISNULL(m.Restricciones,N'')<>d.Restricciones OR m.Requiere_Receta<>d.Receta OR m.Activo<>1 OR m.FrecuenciaHoras IS NOT NULL)
   THROW 54914,N'Existe un medicamento con datos clínicos diferentes; revisar.',1;
 INSERT dbo.Medicamentos (InventarioId,Presentacion,ViaAdministracion,Indicaciones_Uso,Restricciones,FrecuenciaHoras,Requiere_Receta,Activo)
 SELECT i.InventarioId,d.Presentacion,d.Via,d.Indicaciones,d.Restricciones,NULL,d.Receta,1
 FROM @Datos d JOIN dbo.Inventario i ON i.Codigo=d.Codigo
 WHERE NOT EXISTS(SELECT 1 FROM dbo.Medicamentos m WITH(UPDLOCK,HOLDLOCK) WHERE m.InventarioId=i.InventarioId);
 INSERT dbo.Medicacion (EnfermedadId,MedicamentoId,Dosis,Periodicidad,IntervaloHoras,Tiempo_medicacion)
 SELECT e.EnfermedadId,m.MedicamentoId,NULL,NULL,NULL,NULL FROM @Datos d
 JOIN dbo.Enfermedades e ON e.Nombre=d.Enfermedad AND e.Activa=1
 JOIN dbo.Inventario i ON i.Codigo=d.Codigo JOIN dbo.Medicamentos m ON m.InventarioId=i.InventarioId
 WHERE NOT EXISTS(SELECT 1 FROM dbo.Medicacion x WITH(UPDLOCK,HOLDLOCK) WHERE x.EnfermedadId=e.EnfermedadId AND x.MedicamentoId=m.MedicamentoId);
 IF (SELECT COUNT(*) FROM @Datos d JOIN dbo.Enfermedades e ON e.Nombre=d.Enfermedad AND e.Activa=1
 JOIN dbo.Inventario i ON i.Codigo=d.Codigo JOIN dbo.Medicamentos m ON m.InventarioId=i.InventarioId
 JOIN dbo.Medicacion x ON x.EnfermedadId=e.EnfermedadId AND x.MedicamentoId=m.MedicamentoId)<>10
   THROW 54915,N'No se confirmaron las diez asociaciones.',1;
 SELECT e.EnfermedadId,e.Nombre AS Enfermedad,i.Codigo,i.Nombre_del_Producto,m.MedicamentoId,i.Vendible,i.PrecioVenta,x.IntervaloHoras
 FROM @Datos d JOIN dbo.Enfermedades e ON e.Nombre=d.Enfermedad AND e.Activa=1
 JOIN dbo.Inventario i ON i.Codigo=d.Codigo JOIN dbo.Medicamentos m ON m.InventarioId=i.InventarioId
 JOIN dbo.Medicacion x ON x.EnfermedadId=e.EnfermedadId AND x.MedicamentoId=m.MedicamentoId ORDER BY i.Codigo;
 SELECT e.EnfermedadId,e.Nombre FROM dbo.Enfermedades e WHERE e.Activa=1
 AND NOT EXISTS(SELECT 1 FROM dbo.Medicacion x JOIN dbo.Medicamentos m ON m.MedicamentoId=x.MedicamentoId AND m.Activo=1 WHERE x.EnfermedadId=e.EnfermedadId);
 IF @Aplicar=1 BEGIN COMMIT; SELECT N'APLICADA' AS Resultado; END
 ELSE BEGIN ROLLBACK; SELECT N'PRUEBA REVERTIDA' AS Resultado; END;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
END CATCH;
SELECT @@TRANCOUNT AS TransaccionesAbiertas;
