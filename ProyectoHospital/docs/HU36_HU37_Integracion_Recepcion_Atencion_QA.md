# HU36 + HU37 — Integración de Recepción y Atención Médica

**Enfoque:** dos interfaces, una sola transición de llegada y un único flujo clínico.
**Fuente:** requisito original de citas (agendar, llegada, espera, atención, resultado, seguimiento). Vista y concepto de sala de espera de Carlos; procedimiento y expediente de Steven.

- **Citas:** registro, reprogramación, cancelación (PR #32).
- **Recepción:** agenda diaria, registro de llegada, sala de espera y advertencia ≥60 min para revisiones. Roles: Administrador, Secretaria, Recepcion.
- **Atención Médica:** inicio, diagnósticos, resultados, finalización, expediente, seguimiento. Roles: Administrador, Médico.
- Ambos llaman al mismo `dbo.usp_RegistrarLlegadaPaciente` a través de `AtencionMedicaRepository`. No importar acciones alternativas de iniciar/finalizar de la rama HU36 de Carlos.
- **Visitantes** es independiente: registra entrada/salida de visitantes, no de pacientes con cita.
- `HistorialEstadosCitas` de HU36 **no es historial completo** mientras HU37 audite en `BitacoraAuditoria` y no inserte en aquella tabla. No declarar que captura todos los cambios.

## Migraciones y dependencias
1. Respaldo completo de `Hospital_DB4_Integracion`.
2. Ejecutar las cinco migraciones HU37 en orden.
3. Ejecutar `20261202_HU36_LlegadaEspera_SOLO_INTEGRACION.sql`: diagnóstico 0, aplicación 1.
4. Ejecutar `20261204_HU36_HU37_LlegadaCompartida_SOLO_INTEGRACION.sql`: habilita recepción solo para llegada, respetando las reglas clínicas.
5. Verificar salida `PermisoRecepcion = CORRECTO`, VistaEspera numérica y transacciones 0. Si se repite la última migración de HU37, debe repetirse esta última para preservar permisos.

## Plan original de pruebas obligatorias
1. Administrador y Recepción/Secretaría: registrar una llegada válida a cita de hoy. Estado `EnEspera`, hora y auditoría.
2. Intento de llegada duplicada, fuera de fecha o con usuario inactivo: rechazo; sin segundo registro.
3. Llegada tardía: validar comportamiento `NoAsistio` y bitácora según HU37.
4. Médico asignado: iniciar, guardar diagnóstico, finalizar, consultar expediente en `Atendida`.
5. Recepción/Secretaría: denegación de acceso a acciones clínicas y expediente.
6. Al superar 60 minutos: alerta de revisión; demora en otros tipos. Vista y SP dentro de los límites de rendimiento del enunciado.
7. Lista vacía cuando no hay citas; navegación accesible solo por roles habilitados.

## Incidencia original del expediente (antecedente; ver resultados posteriores)
Steven reporta que una vista SQL impide consultar expedientes. **Esta rama solo repara el acceso al botón** en citas atendidas; no puede solucionar una vista SQL sin nombre, mensaje y contexto exactos. Pedir error textual y DB, y corregirlo en revisión posterior antes de fusionar.

La CI de compilación no sustituye las pruebas SQL ni de regresión. No fusionar hasta QA.

## Ajustes de llegada y notificaciones (4 de diciembre de 2026)
- El enunciado original no fija límite de 15 minutos para presentarse anticipadamente ni tolerancia de atraso.
- Decisión técnica provisional, sujeta al cliente: registrar llegada en cualquier momento del mismo día; una llegada después de la hora programada de Consulta/Revision se marca NoAsistio. Las emergencias requieren reglas propias.
- Se mantiene UN procedimiento compartido de llegada (HU37); recepción no inicia ni finaliza atenciones.
- Se agregan las notificaciones de HU36 para quien registra y el médico asignado (una por usuario). Se integra la campana/panel de Carlos, usando el repositorio de notificaciones ya existente.
- **Reejecutar** `20261204_HU36_HU37_LlegadaCompartida_SOLO_INTEGRACION.sql` después de actualizar la rama, ya que altera el procedimiento. No repetir las cinco migraciones HU37.
- QA: llegada anticipada mismo día → EnEspera, auditoría, aviso al médico; llegada duplicada → rechazada, sin nueva notificación; llegada posterior a la cita → NoAsistio. Probar rol Recepción real y rol Médico asignado y no asignado. Validar que recepción NO acceda a acciones clínicas.

## Evidencias de integración y QA — 4 y 5 de diciembre de 2026

Entorno de prueba local: SQL Server Express, base `Hospital_DB4_Integracion`. Evidencias reportadas por el responsable de integración mediante salidas de Git, SSMS y capturas de la aplicación; no son resultados de CI.

- Merge local de develop: `9ccc0e9`; integración del PR #41: `232d8f6`. Compilación MVC y CoreWCF satisfactoria (3,7 s en esa versión).
- Tras las migraciones HU37/HU36 y llegada compartida, se aplicó `20261204_Migracion_BuscadorExpedienteClinico.sql` el 04/12 a las 23:37. Se verificaron función de autorización, buscador, procedimiento de consulta con ambos parámetros y cero transacciones abiertas. No reaplicar migraciones anteriores indiscriminadamente.
- Cita #2: llegada anticipada 21:43:17, estado EnEspera. Notificación al médico y actor verificada. Corrección de continuidad tras medianoche en `f07047c` y `47a6a99`: captura de Recepción con cita del día anterior, 177 minutos y advertencia de demora ordinaria. No se ha probado alerta específica de revisión.
- Cita #3: inicio, registro clínico, finalización, evolución y seguimiento #4 comprobados. Consulta posterior a la migración recupera historial y diagnóstico; error 53095 no reproducido en ese caso. Auditoría de consulta #120 y búsquedas #121–131.
- Búsqueda UI por ID de paciente (3 y 5), ID de cita (2 y 3), ID inexistente (999999): resultados esperados. Pendientes nombre, identificación y apertura desde el enlace del buscador.
- Llegada duplicada (05/12): rechazo 53015, estado EnEspera y hora intactos, notificaciones 4→4, auditoría de llegada 1→1, BitacoraErrores #12, cero transacciones abiertas. Siete criterios aprobados. No equivale a prueba de concurrencia.
- Función de autorización: médico usuario 3 accede a pacientes 3 y 5; médico usuario 4 a paciente 23; clientes 2 y 5 sin pacientes; administrador con 13 pacientes activos.

### Seguridad SQL — 05/12/2026

| Usuario | Paciente | Consulta por paciente | Buscador por ID de paciente |
|---|---:|---|---|
| Médico 3 | 5 | Permitido | 1 fila |
| Médico 3 | 23 | Denegado 53093 | 0 filas |
| Médico 4 | 5 | Denegado 53093 | 0 filas |
| Médico 4 | 23 | Permitido | 1 fila |
| Cliente 2 | 5 | Denegado 53093 | Denegado 53093 |
| Cliente 5 | 3 | Denegado 53093 | Denegado 53093 |
| Administrador 1 | 5 | Permitido | 1 fila |

Cada procedimiento: 7/7 escenarios aprobados, 0 fallidos, 0 transacciones abiertas. Contexto de usuario simulado en SSMS; complementado por las pruebas HTTP descritas abajo. No se afirma seguridad integral ni rendimiento certificado.

### Pendientes antes de aprobación

- Acceso directo HTTP de Recepción/Secretaría pendiente; no había cuenta activa de Recepción en el diagnóstico. Verificar también modificación de atención ajena.
- Búsqueda por nombre e identificación, enlace directo por paciente, corrección visual de llave Razor, alerta de revisión, llegada tardía y pruebas de rendimiento.
- Catálogo de Enfermedades, Medicamentos y Medicacion vacío en la base de integración; bloquea prueba de asociación clínica y cumplimiento del mínimo de 15 enfermedades con tratamientos. Coordinar carga versionada con responsables HU28/HU29.
- Revisar bitácoras administrativas y registro de errores del buscador; no se ha acreditado persistencia de errores de este SP en BitacoraErrores.
- `HistorialEstadosCitas` no cubre el flujo compartido; trazabilidad demostrada mediante BitacoraAuditoria. No duplicar mecanismos sin decisión de equipo.
- La política de llegada tardía sigue pendiente de validación del cliente. No se confirma la verificación del último respaldo por falta de salida aportada.
- No fusionar a develop hasta revisión y aprobación de QA; este registro no cierra las HU.

### Seguridad HTTP — 05/12/2026

Resultados reportados por el responsable de integración en sesiones reales:

| Cuenta | Ruta | Resultado esperado y obtenido |
|---|---|---|
| medicoprueba01 | /AtencionMedica/ExpedientePorPaciente/5 | Permitido |
| medicoprueba01 | /AtencionMedica/ExpedientePorPaciente/23 | Denegado |
| medicoprueba01 | /AtencionMedica/Expediente/1 | Denegado |
| medicoprueba01 | /AtencionMedica/Expediente/3 | Permitido |
| clienteprueba01 | /AtencionMedica/BuscarExpediente | Acceso denegado |
| clienteprueba01 | /AtencionMedica/ExpedientePorPaciente/5 | Acceso denegado |

6/6 escenarios HTTP aprobados según reporte; no se capturaron códigos de estado HTTP. Cliente confirmó mensaje de acceso denegado en ambas rutas. No equivale a auditoría integral de seguridad. Pendientes: Recepción/Secretaría y acciones de escritura no autorizadas.
