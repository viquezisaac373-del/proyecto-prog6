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

## Pruebas obligatorias (no ejecutadas por esta rama)
1. Administrador y Recepción/Secretaría: registrar una llegada válida a cita de hoy. Estado `EnEspera`, hora y auditoría.
2. Intento de llegada duplicada, fuera de fecha o con usuario inactivo: rechazo; sin segundo registro.
3. Llegada tardía: validar comportamiento `NoAsistio` y bitácora según HU37.
4. Médico asignado: iniciar, guardar diagnóstico, finalizar, consultar expediente en `Atendida`.
5. Recepción/Secretaría: denegación de acceso a acciones clínicas y expediente.
6. Al superar 60 minutos: alerta de revisión; demora en otros tipos. Vista y SP dentro de los límites de rendimiento del enunciado.
7. Lista vacía cuando no hay citas; navegación accesible solo por roles habilitados.

## Incidencia independiente del expediente
Steven reporta que una vista SQL impide consultar expedientes. **Esta rama solo repara el acceso al botón** en citas atendidas; no puede solucionar una vista SQL sin nombre, mensaje y contexto exactos. Pedir error textual y DB, y corregirlo en revisión posterior antes de fusionar.

La CI de compilación no sustituye las pruebas SQL ni de regresión. No fusionar hasta QA.

## Ajustes de llegada y notificaciones (4 de diciembre de 2026)
- El enunciado original no fija límite de 15 minutos para presentarse anticipadamente ni tolerancia de atraso.
- Decisión técnica provisional, sujeta al cliente: registrar llegada en cualquier momento del mismo día; una llegada después de la hora programada de Consulta/Revision se marca NoAsistio. Las emergencias requieren reglas propias.
- Se mantiene UN procedimiento compartido de llegada (HU37); recepción no inicia ni finaliza atenciones.
- Se agregan las notificaciones de HU36 para quien registra y el médico asignado (una por usuario). Se integra la campana/panel de Carlos, usando el repositorio de notificaciones ya existente.
- **Reejecutar** `20261204_HU36_HU37_LlegadaCompartida_SOLO_INTEGRACION.sql` después de actualizar la rama, ya que altera el procedimiento. No repetir las cinco migraciones HU37.
- QA: llegada anticipada mismo día → EnEspera, auditoría, aviso al médico; llegada duplicada → rechazada, sin nueva notificación; llegada posterior a la cita → NoAsistio. Probar rol Recepción real y rol Médico asignado y no asignado. Validar que recepción NO acceda a acciones clínicas.
