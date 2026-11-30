# HU33 — Catálogo comercial y proveedores no médicos (ampliación)

La HU33 admite ventas a clientes, pero el formulario de Proveedores originalmente solo mostraba
proveedores de Medicamentos, Equipos, Instrumentos y Mixto, y productos de tres categorías médicas.
Eso impedía clasificar correctamente la «Botella de agua» para las pruebas.

## Cambios

- Proveedores: nuevo tipo **Comercial**. Los existentes conservan su categoría; Mixto sigue disponible.
- Productos de inventario: categorías **Bebidas**, **Alimentos**, **Higiene personal** y **Artículos generales**,
  además de las médicas. La tabla `dbo.Inventario` utiliza una categoría textual sin CHECK de esos valores
  en el script base, por lo que este cambio solo requiere actualizar validaciones e interfaz.
- Se conserva la seguridad actual: los productos nuevos se crean con `Vendible=0`, `PrecioVenta=0`
  y existencias iniciales de cero. La clasificación para venta y el precio se administran por el
  rol Administrador desde **Ventas → Clasificar productos**.
- Solo cambia la categoría informativa del proveedor; el catálogo vendible sigue dependiendo
  de `Inventario.Vendible`, precio, actividad, vencimiento y existencias.
- Proveedores sigue usando su formulario de página existente, no modales: la conversión de
  Proveedores a modales según la observación del cliente queda pendiente del alcance de UX.
- **Migración requerida para permitir 'Comercial' en BD**:
  `database/migrations/20261130_HU33_CategoriasComerciales_SOLO_INTEGRACION.sql`.
  No se ejecutó desde GitHub. Revisar antes con responsable de BD y aplicar solo sobre
  `Hospital_DB4_Integracion`. Sin migración, puede utilizarse temporalmente un proveedor
  con categoría `Mixto`, si refleja sus tipos de suministros.

## Secuencia propuesta de prueba (datos ficticios)

1. Ingresar como administrador, crear proveedor comercial de pruebas con datos ficticios coherentes,
   o utilizar un proveedor de prueba **Mixto** existente si corresponde.
2. Crear producto *Botella de agua*, código `VENTA-PRUEBA-001`, categoría *Bebidas*.
   No se marca vendible aún.
3. Asociarlo al proveedor y registrar un abastecimiento `EntradaCompra` de, por ejemplo, 20 unidades.
   Distinguir `CostoUnitario` de `PrecioVenta`.
4. Entrar a Ventas → Clasificar productos. Habilitar venta con un precio mayor que cero.
5. Cerrar sesión de administrador; entrar como Cliente y comprobar catálogo, pedido, pago simulado,
   comprobante, salida `SalidaVenta` e historial, sin exponer suministros médicos internos.
6. Verificar bitácora y que otros clientes no accedan a las compras de otra cuenta.

No se han ejecutado pruebas con SQL Server real desde este entorno. No fusionar la HU33 sin QA.
