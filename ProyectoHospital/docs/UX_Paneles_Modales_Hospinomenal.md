# Estándar de experiencia de usuario — paneles modales de Hospinomenal

**Origen:** observación de cliente: en los mantenimientos, el usuario no debe salir del listado principal para editar, crear o inspeccionar registros. Se mostró como referencia una ventana modal de edición de roles y permisos de otro sistema.

## Criterio de interacción

- Mantener visible el contexto del listado cuando el usuario consulta, agrega, edita, configura o confirma una operación.
- Utilizar diálogos modales de Bootstrap 5 para los formularios y detalles del módulo, con un título explícito, botón Cerrar, scroll dentro del diálogo y soporte para dispositivos móviles y teclado.
- La URL visible debe conservar la ruta de la pantalla principal durante el flujo normal. Es correcto que el navegador envíe peticiones HTTP a acciones MVC internas; el usuario **no debe navegar** como parte de la operación a páginas separadas del tipo `/Usuarios/Editar/1`.
- No usar ventanas modales para cambiar a módulos distintos desde la barra principal (ej. Ventas → Proveedores); la navegación entre secciones principales se mantiene.
- Mostrar validaciones y mensajes dentro del modal. Si falla una operación, conservar los datos introducidos y no redirigir a una pantalla de error.
- Tras guardar, actualizar los datos del listado/selector sin exponer una ruta de edición en la barra. Si se necesita recargar, permanecer en la misma pantalla principal.
- Priorizar controles con foco visible, etiquetas relacionadas, botones con roles claros y textos accesibles. Evitar anidar modales simultáneamente.
- En solicitudes AJAX, preservar la cookie de autenticación y el token antifalsificación. La autorización del rol y las validaciones de negocio **siempre** se verifican del lado del servidor, no solo en JavaScript.
- Usar `textContent` para los mensajes dinámicos; no inyectar mensajes de entrada en `innerHTML`. Mantener la salida Razor codificada.
- Mantener endpoints MVC alternativos cuando aporten compatibilidad, pero no enlazarlos en la interacción habitual si el cliente requiere modales.

## Aplicación inicial: HU33 Ventas

El panel `/Ventas` contiene tres modales:

1. **Registrar venta:** cliente, empleado, artículos habilitados para venta, cantidad, descuento, impuesto y total estimado.
2. **Detalle y comprobante:** consulta del pedido, cobro declarado, anulación del pendiente e impresión; sin salir de la lista.
3. **Clasificar productos:** disponible solo para Administrador; establece `Vendible` y `PrecioVenta` en el inventario existente. Un artículo `Vendible = 0` es de uso interno/no comercializable; `Vendible = 1` habilita el artículo para venta si satisface los demás controles (activo, no vencido, stock, precio). Ambos pueden existir en un mismo inventario; los movimientos definen la salida real.

**Alcance:** HU33 implementa los modales de Ventas; el resto de módulos requiere revisión específica por sus respectivas historias para aplicar el mismo criterio. No se debe afirmar que toda la aplicación ya utiliza modales.

## Arquitectura y control de cambios

- La UI modal es una decisión de presentación: **no sustituye WCF**. Se preserva la separación entre presentación MVC y las operaciones de datos/servicios.
- La HU25 incluye el servicio CoreWCF SOAP de horarios en su propia rama; la HU33 aún utiliza `VentaRepository` con SQL Server directo. La eventual integración WCF se planificará con revisión de compatibilidad antes de fusionar.
- No alterar tablas, claves foráneas o migraciones de la BD de integración por un cambio exclusivamente visual sin una necesidad comprobada.
- Evitar hacer `merge` o marcar la HU33 como terminada hasta las pruebas reales de base de datos, stock, roles, antirepetición de cobro, impresión y regresión.

## Criterios de aceptación generales para futuros módulos

- Abrir crear/editar/consultar desde el panel y cerrar sin navegación a una ruta de formulario.
- Validar y registrar desde el diálogo; errores se mantienen visibles sin perder datos.
- Guardado exitoso actualiza lista y deja evidencia en la bitácora cuando aplica.
- Autorización de rol en controlador y CSRF en operaciones de escritura.
- Accesibilidad básica de foco, escape, scroll y móvil.
- Pruebas de integración con SQL y, cuando corresponda, el intermediario WCF.
