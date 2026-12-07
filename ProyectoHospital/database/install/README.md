# Hospinomenal — instalación limpia (candidato de entrega)

Corte de datos: 7 de diciembre de 2026. Esquema exportado a las 13:01; revisión de catálogos a las 13:03. Código de referencia en develop: `036213117adf82d39fbfa8cea92b9b22716c54d2` (consulta previa a la preparación de este paquete).

## 1. Alcance

Este paquete NO reemplaza el respaldo de presentación ni modifica el histórico de migraciones. El esquema proviene de la exportación de SQL Server Management Studio aportada por Isaac. Conserva las definiciones de los objetos, restricciones, índices y permisos exportados. Se eliminan las rutas absolutas de los archivos MDF/LDF, se parametriza el nombre de la base y se desactiva AUTO_CLOSE. Se conserva la intercalación Modern_Spanish_CI_AS y el nivel de compatibilidad 160. No se incluyen registros de pacientes, cuentas, hashes, bitácoras, citas, ventas ni datos de pruebas. No se incluyen los objetos auxiliares de diagramación.

La inicialización se deriva de los cuatro roles observados y los catálogos versionados `20261205_CatalogoClinicoInicial.sql` y `20261206_CatalogoFarmacologico_QA_SOLO_INTEGRACION.sql`. Excluye los artículos de pruebas y la enfermedad de QA. Conserva los diez medicamentos no vendibles y las diez asociaciones académicas de nueve enfermedades. Seis enfermedades no tienen asociación; no se inventan dosis, intervalos ni stock. No es un catálogo validado para atención clínica.

## 2. Prueba de reconstrucción en SSMS

Requisitos: SQL Server 2022 o posterior, permisos de creación de bases de datos, SSMS. Preferir una instancia de pruebas. En una instancia compartida, mantener el nombre de destino predeterminado distinto de la base de presentación.

1. Descomprimir los archivos fuera del repositorio. Conservar el respaldo privado previo.
2. Abrir `01_Hospinomenal_Esquema_Final.sql` en SSMS. En el menú **Consulta > Modo SQLCMD**, activar dicho modo para esa ventana. Ejecutar el archivo completo (F5), sin seleccionar fragmentos. Debe crear `Hospital_DB4_InstalacionQA`, no `Hospital_DB4_Integracion`. Si aparece cualquier error, detenerse y guardar Mensajes; no ejecutar el paso siguiente. Si quedó una base parcial, no eliminarla sin comprobar su identidad.
3. Abrir `02_Inicializacion_Final.sql` en otra ventana con Modo SQLCMD activo. Ejecutar completo, solo si 01 terminó correctamente. Está diseñado para una base nueva, no para volver a ejecutarse sobre datos existentes.
4. Abrir `03_Verificar_Instalacion.sql` con Modo SQLCMD activo y ejecutarlo antes de crear el administrador. Comparar los resultados esperados y observados, y revisar las salidas de DBCC. Guardar resultados y mensajes como evidencia de QA.
5. Solo para una instalación nueva definitiva en otro ambiente, se puede usar `Hospital_DB4_Integracion` editando la línea `:setvar HospinomenalDB` en los tres archivos. No cambiar el nombre para ejecutar sobre una base existente. No reaplicar las migraciones históricas sobre este esquema consolidado: ya contiene los objetos exportados tras su aplicación.

## 3. Aplicación y servicio SOAP

Desde la raíz del repositorio aprobado, compilar `dotnet build ProyectoHospital/ProyectoHospital.slnx`. Configurar la conexión `ConnectionStrings:HospitalDB` de MVC y CoreWCF apuntando a la nueva base, usando secretos de usuario o variables de entorno locales. No publicar credenciales. Para evitar alterar la configuración de presentación, preferir una terminal independiente con la variable de entorno temporal `ConnectionStrings__HospitalDB` configurada para la base QA. Verificar expresamente el destino antes de ejecutar la herramienta de cuentas.

Crear el primer administrador de pruebas mediante `dotnet run --project tools/HU08SeedAdmin/HU08SeedAdmin.csproj`. La herramienta genera una contraseña aleatoria y solo la muestra en consola. No compartirla en capturas ni en GitHub. Si detecta un administrador existente, detenerse y revisar el destino antes de confirmar un restablecimiento.

Arrancar MVC con `dotnet run --project ProyectoHospital/ProyectoHospital/ProyectoHospital.csproj --launch-profile https` y CoreWCF, en otra terminal configurada para la misma base QA, con `dotnet run --project ProyectoHospital/Hospinomenal.WcfService/Hospinomenal.WcfService.csproj --launch-profile Local`. Consultar WSDL local en `http://127.0.0.1:5108/HorariosMedicos.svc?wsdl` y validar el login, creación de personal, pacientes, horarios, citas, recepción, atención, ventas simuladas y bitácoras. Los módulos que requieren datos operativos deben poblarse con registros ficticios desde la aplicación.

## 4. Evidencia y estado de HU31

En la base original se reportó respaldo COPY_ONLY con CHECKSUM y RESTORE VERIFYONLY correcto a las 12:48:10; no equivale a una restauración probada. El diagnóstico original de las 12:54 reportó 40 tablas, 28 procedimientos, 24 triggers, 8 vistas y 2 funciones, incluidos los nueve auxiliares de diagramas. Las restricciones verificadas no presentaron deshabilitaciones ni pérdida de confianza; tampoco se reportaron identificaciones duplicadas ni roles de cliente incompatibles. La exportación contiene 39 tablas, 21 procedimientos, 24 triggers, 8 vistas y 1 función tabular, además de una secuencia y un rol SQL. Se detectaron 63 definiciones de claves foráneas. La revisión estática de este paquete no detectó cargas de registros de usuarios, rutas de archivos MDF/LDF ni declaraciones CREATE LOGIN o CREATE USER.

## 5. Validación de la versión candidata — 07/12/2026

- Isaac: reconstrucción de `Hospital_DB4_InstalacionQA` en SQL Server 2022 Express (16.0.1000.6); inicialización correcta y 26/26 controles cuantitativos coincidentes, cero transacciones abiertas. El primer intento del script 03 falló por no activar SQLCMD; al activarlo se corrigió. Conservar mensajes específicos de DBCC como evidencia adicional.
- José Steven: compilación local de MVC y CoreWCF en 21,2 s, árbol limpio, commit `c6a24804d44a3630b9e24878e5344091ad998114`. Arranque MVC, creación del administrador, inicio de sesión y dashboard confirmados por el equipo; CoreWCF reportado verificado. Pruebas de los demás módulos y ensayo general aún sin resultado consolidado.
- GitHub Actions del commit c6a2480 reportó startup_failure sin jobs; no sustituirlo por una aprobación automática. La compilación local sí fue satisfactoria.
- PR #47 incorpora exclusivamente el paquete de instalación; PR #46 se mantiene fuera de la candidata. No modificar la base de presentación ni reaplicar migraciones históricas al esquema consolidado.
- Danna no está disponible para la aceptación formal al corte. Pendientes: ensayo, defectos bloqueantes, revisión/aceptación autorizada, integración a main y registro del commit o etiqueta real de entrega. No constituye cierre de T05 ni certificación integral.

El ambiente de Steven podrá ser el principal de la demostración si el ensayo resulta satisfactorio; conservar el ambiente de Isaac y su respaldo privado como contingencia. No publicar contraseñas, hashes, respaldos ni datos personales en evidencias.
