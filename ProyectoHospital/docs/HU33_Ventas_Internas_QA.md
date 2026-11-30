# HU33 — Ventas internas y comprobantes

Rama de desarrollo: `feat/hu33-ventas-comprobante-20261129` (parte de `develop`).
**No fusionar hasta verificar manualmente todos los criterios y obtener aprobación del equipo.**

## Alcance de la implementación

- Pantallas MVC `/Ventas`, `/Ventas/Nueva` y `/Ventas/Detalle/{id}` para `Administrador`, `Secretaria` y `Recepcion` (este último rol depende de cómo se configure la BD).
- Selección de cliente registrado activo, empleado responsable y hasta seis productos de inventario diferentes. Solo se ofrecen productos vendibles, activos, no vencidos, con precio positivo y stock.
- Guarda un pedido **Pendiente** dentro de una transacción SQL, con detalle y precio capturado en la fecha del pedido; no reserva inventario.
- Porcentajes de descuento e impuesto seleccionados manualmente por el operador. El sistema **no infiere tratamientos tributarios ni verifica tarifas por producto**.
- Para confirmar el pago **ya recibido**, se utiliza el procedimiento existente `dbo.usp_EmitirFactura`: verifica disponibilidad, impide reventa, descuenta el inventario, genera un consecutivo `FAC-...` interno y deja rastro de auditoría, todo en transacción.
- Impresión de **comprobante interno**, no documento tributario ni factura electrónica.
- Anulación de pedidos pendientes sin tocar existencias. No se puede modificar ni anular una venta ya pagada mediante este módulo.

### Qué NO hace todavía
- No efectúa ni verifica cobros reales con SINPE, bancos, tarjetas o pasarelas. El operador certifica que cobró externamente.
- No emite factura electrónica de Hacienda ni registra el comprobante ante Hacienda.
- No crea clientes nuevos, no emite notas de crédito ni devoluciones, no maneja múltiples tasas de IVA por línea o descuentos complejos.
- No da por garantizada la consistencia de modificaciones de inventario de **otros** módulos concurrentes; se deben probar casos de carrera con compras y ajustes.

## Dependencias de SQL Server (sin ejecutar migraciones nuevas)

Requiere en `Hospital_DB4_Integracion` las tablas `dbo.Clientes`, `dbo.Empleados`, `dbo.Usuarios`, `dbo.Ventas`, `dbo.ArticulosVentas`, `dbo.DetalleVentasClientes`, `dbo.Inventario`, `dbo.MovimientosInventario` y `dbo.BitacoraAuditoria`, junto con `dbo.vw_StockInventario`, `dbo.usp_EmitirFactura` y `dbo.Seq_FacturaInterna`. Estas entidades ya están declaradas en `database/script-database/Hospital_DB4.sql`; verificar su presencia real en la copia de integración.

No agregar `SalarioHora` a `dbo.Empleados`. No modificar `Hospital_DB4` original ni ejecutar scripts contra producción.

### Comprobación SQL de solo lectura

```sql
USE Hospital_DB4_Integracion;
GO
SELECT
  OBJECT_ID(N'dbo.Ventas',N'U') AS Ventas,
  OBJECT_ID(N'dbo.ArticulosVentas',N'U') AS Detalles,
  OBJECT_ID(N'dbo.DetalleVentasClientes',N'U') AS ClienteVenta,
  OBJECT_ID(N'dbo.usp_EmitirFactura',N'P') AS Facturar,
  OBJECT_ID(N'dbo.vw_StockInventario',N'V') AS VistaStock,
  OBJECT_ID(N'dbo.Seq_FacturaInterna',N'SO') AS Consecutivo;
SELECT TOP (10) i.InventarioId, i.Nombre_del_Producto,
       i.PrecioVenta, i.Activo, i.Vendible,
       s.StockActual
FROM dbo.Inventario i
JOIN dbo.vw_StockInventario s ON s.InventarioId=i.InventarioId
ORDER BY i.InventarioId;
```

Los seis identificadores deben ser **no nulos**. Si faltan, detenerse y coordinar con José Steven una migración segura para la copia de integración.

## Secuencia QA propuesta (no ejecutada todavía)

1. Compilar `dotnet build ProyectoHospital/ProyectoHospital.slnx`.
2. Iniciar sesión con rol autorizado; abrir **Ventas**, registrar un pedido con cliente y artículo existentes. Confirmar registro `Pendiente`, monto, precio histórico y **sin** salida de stock.
3. Registrar un pago previamente recibido, confirmar estado `Pagada`, número de comprobante interno, `FechaFactura`, método de pago, bitácora, y exactamente una salida `SalidaVenta` por renglón.
4. Probar segundo pago: debe rechazarse sin doble descuento.
5. Probar producto vencido, no vendible, sin stock y porcentaje fuera de rango; deben rechazarse sin dejar venta pagada.
6. Probar anulación de pedido pendiente y prohibición de anular uno pagado.
7. Probar datos del cliente, autenticación, rol no autorizado, protección CSRF, impresión y comprobante sin carácter fiscal.
8. Confirmar que no se modifican los módulos clínicos ni la facturación electrónica.
9. Probar integración con abastecimientos y cambios de inventario antes de fusionar.

### Estado de avance

**Código de HU33 preparado en rama aislada. Pruebas en SQL Server y QA real pendientes.**
