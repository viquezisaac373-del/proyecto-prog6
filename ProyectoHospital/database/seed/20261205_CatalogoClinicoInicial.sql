/* HU29: recuperación parcial del catálogo de Danna.
   Fuente: CatalogoClinico_Danna.rpt, 2026-12-05 01:57:46.
   15 enfermedades activas; CIE10 NULL en todas.
   Medicamentos, Medicacion e inventario asociado: 0 en origen.
   Textos originales de demostración, no validados clínicamente;
   no constituyen recomendaciones ni protocolos de prescripción.
   No copiar IDs, no modificar registros existentes ni inventar asociaciones.
   Ejecutar solamente en Hospital_DB4_Integracion. */
USE Hospital_DB4_Integracion;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() <> N'Hospital_DB4_Integracion' OR @@TRANCOUNT <> 0
    THROW 54900, N'Base incorrecta o transacción abierta.', 1;
IF OBJECT_ID(N'dbo.Enfermedades', N'U') IS NULL
    THROW 54901, N'Falta tabla Enfermedades.', 1;

DECLARE @Catalogo TABLE (
    Nombre NVARCHAR(150) PRIMARY KEY,
    Descripcion NVARCHAR(400),
    Sintomas NVARCHAR(300),
    Tratamiento_General NVARCHAR(500),
    Prevencion NVARCHAR(500),
    Especialidad NVARCHAR(100)
);
INSERT INTO @Catalogo VALUES
    (N'Hipertension arterial', N'Presion arterial elevada de forma sostenida', N'Dolor de cabeza, mareos', N'Antihipertensivos y control de sal', N'Dieta sana, ejercicio', N'Medicina interna'),
    (N'Diabetes mellitus tipo 2', N'Alteracion del metabolismo de la glucosa', N'Sed excesiva, fatiga, orinar seguido', N'Dieta, ejercicio y antidiabeticos', N'Peso saludable, ejercicio', N'Endocrinologia'),
    (N'Asma', N'Inflamacion cronica de las vias respiratorias', N'Tos, silbidos, falta de aire', N'Broncodilatadores y corticoides inhalados', N'Evitar alergenos', N'Neumologia'),
    (N'Gripe (influenza)', N'Infeccion viral respiratoria', N'Fiebre, tos, dolor muscular', N'Reposo, hidratacion, antipireticos', N'Vacuna anual', N'Medicina general'),
    (N'Dengue', N'Infeccion viral transmitida por mosquito', N'Fiebre alta, dolor de ojos, erupcion', N'Hidratacion y control medico', N'Eliminar criaderos de mosquito', N'Infectologia'),
    (N'Neumonia', N'Infeccion de los pulmones', N'Fiebre, tos con flema, dolor toracico', N'Antibioticos y reposo', N'Vacunas, no fumar', N'Neumologia'),
    (N'Gastritis', N'Inflamacion de la mucosa del estomago', N'Ardor, nauseas, dolor abdominal', N'Protectores gastricos, dieta', N'Evitar irritantes', N'Gastroenterologia'),
    (N'Infeccion urinaria', N'Infeccion de las vias urinarias', N'Ardor al orinar, urgencia', N'Antibioticos e hidratacion', N'Hidratacion, higiene', N'Urologia'),
    (N'Anemia', N'Baja concentracion de hemoglobina', N'Cansancio, palidez, mareos', N'Hierro y dieta rica en hierro', N'Alimentacion balanceada', N'Hematologia'),
    (N'Migrana', N'Cefalea recurrente intensa', N'Dolor pulsatil, sensibilidad a la luz', N'Analgesicos y tratamiento preventivo', N'Identificar desencadenantes', N'Neurologia'),
    (N'Gastroenteritis', N'Infeccion del tracto digestivo', N'Diarrea, vomito, fiebre', N'Hidratacion oral', N'Higiene de manos y alimentos', N'Medicina general'),
    (N'Hipotiroidismo', N'Tiroides poco activa', N'Cansancio, aumento de peso, frio', N'Levotiroxina', N'Control periodico', N'Endocrinologia'),
    (N'Artritis', N'Inflamacion de las articulaciones', N'Dolor, rigidez, hinchazon', N'Antiinflamatorios y fisioterapia', N'Actividad fisica moderada', N'Reumatologia'),
    (N'Bronquitis', N'Inflamacion de los bronquios', N'Tos persistente, flema', N'Reposo, hidratacion, broncodilatadores', N'No fumar', N'Neumologia'),
    (N'Conjuntivitis', N'Inflamacion de la conjuntiva del ojo', N'Enrojecimiento, picazon, secrecion', N'Gotas oftalmicas', N'Higiene de manos', N'Oftalmologia');

DECLARE @Insertadas INT;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.Enfermedades
        (Nombre, CodigoCIE10, Descripcion, Sintomas, Tratamiento_General, Prevencion, Especialidad, Activa)
    SELECT s.Nombre, NULL, s.Descripcion, s.Sintomas, s.Tratamiento_General, s.Prevencion, s.Especialidad, 1
    FROM @Catalogo s
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.Enfermedades e WITH (UPDLOCK, HOLDLOCK)
        WHERE e.Nombre = s.Nombre
    );
    SET @Insertadas = @@ROWCOUNT;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT @Insertadas AS Insertadas,
       (SELECT COUNT(*) FROM @Catalogo) AS EnfermedadesOrigen,
       (SELECT COUNT(*) FROM @Catalogo s JOIN dbo.Enfermedades e ON e.Nombre=s.Nombre) AS Encontradas,
       @@TRANCOUNT AS TransaccionesAbiertas;

SELECT e.EnfermedadId, e.Nombre, e.CodigoCIE10, e.Activa,
       (SELECT COUNT(*) FROM dbo.Medicacion m WHERE m.EnfermedadId=e.EnfermedadId) AS Asociaciones
FROM dbo.Enfermedades e JOIN @Catalogo s ON s.Nombre=e.Nombre
ORDER BY e.Nombre;
GO
