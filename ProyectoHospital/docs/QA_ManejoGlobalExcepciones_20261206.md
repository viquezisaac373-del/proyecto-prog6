# QA de manejo global de excepciones — 6 de diciembre de 2026

Commit probado: 475abaf. Entorno local de integración, compilación MVC/CoreWCF satisfactoria (13,5 s). Resultados aportados por el responsable de integración, no ejecutados por CI.

| Caso | Resultado |
|---|---|
| Excepción general | Pantalla en español, referencia 162fb6bc520144eab24b6e8d067e405e; ErrorId 1, UsuarioId 1, EXCEPCION_NO_CONTROLADA, QaErrores.Simular, tipo InvalidOperationException, campos SQL NULL, Fallido, 02:41:35 |
| Excepción SQL simulada | Pantalla en español, referencia 152232f601e5457d8efcb6bb9e8ec736; ErrorId 2, UsuarioId 1, EXCEPCION_NO_CONTROLADA, QaErrores.Simular, número 54990, severidad 16, línea 2, tipo SqlException, Fallido, 02:41:59 |
| Integridad transaccional | @@TRANCOUNT = 0 en la sesión de comprobación |

El controlador QaErroresController fue un archivo local temporal; no debe versionarse. Pendientes: confirmar estado HTTP 500, respuesta JSON, indisponibilidad SQL y cobertura de excepciones capturadas individualmente. ILogger depende de los proveedores configurados; no se garantiza almacenamiento persistente cuando SQL está fuera de servicio. La prueba no certifica todas las rutas ni la auditoría integral.

## Corrección adicional
Alta de Medicacion: pasar el usuario autenticado y registrar el identificador de asociación, enfermedad y medicamento en BitacoraAuditoria dentro de la misma transacción. Los errores SQL inesperados se propagan al manejador global. Los errores de negocio conocidos conservan su mensaje amigable; no se afirma que queden registrados en BitacoraErrores. Pendiente de compilación y QA con datos de catálogo disponibles.
