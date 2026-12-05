using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels;

public sealed class LineaSolicitudVenta
{
    public int InventarioId { get; set; }
    public int Cantidad { get; set; } = 1;
}

public sealed class VentaNuevaViewModel
{
    [Range(1, int.MaxValue, ErrorMessage = "Seleccione un cliente registrado.")]
    public int ClienteId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Seleccione un empleado activo responsable de la venta.")]
    public int EmpleadoId { get; set; }

    // El porcentaje se valida en el servidor; no implica una tarifa tributaria oficial.
    public decimal DescuentoPct { get; set; }
    public decimal ImpuestoPct { get; set; }

    public List<LineaSolicitudVenta> Lineas { get; set; } =
        Enumerable.Range(0, 6).Select(_ => new LineaSolicitudVenta()).ToList();
}

public sealed class VentaNuevaPaginaViewModel
{
    public VentaNuevaViewModel Formulario { get; set; } = new();
    public List<OpcionVenta> Clientes { get; set; } = new();
    public List<OpcionVenta> Empleados { get; set; } = new();
    public List<ProductoVentaOpcion> Productos { get; set; } = new();
}

public sealed class OpcionVenta
{
    public int Id { get; set; }
    public string Etiqueta { get; set; } = string.Empty;
}

public sealed class ProductoVentaOpcion
{
    public int InventarioId { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Nombre { get; set; } = string.Empty;
    public decimal Precio { get; set; }
    public long Stock { get; set; }
}

public sealed class ProductoVentaConfiguracion
{
    public int InventarioId { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Nombre { get; set; } = string.Empty;
    public bool Activo { get; set; }
    public bool Vendible { get; set; }
    public decimal PrecioVenta { get; set; }
    public long StockActual { get; set; }
}

public sealed class ConfigurarProductoVentaViewModel
{
    [Range(1, int.MaxValue, ErrorMessage = "Seleccione un producto válido.")]
    public int InventarioId { get; set; }

    [Range(typeof(decimal), "0", "9999999999999.99",
        ErrorMessage = "Indique un precio entre ₡0 y ₡9.999.999.999.999,99.",
        ParseLimitsInInvariantCulture = true)]
    public decimal PrecioVenta { get; set; }

    public bool Vendible { get; set; }
}

// Datos de la pantalla única de ventas: operaciones por ventanas modales.
public sealed class VentasPanelViewModel
{
    public List<VentaResumen> Ventas { get; set; } = new();
    public VentaNuevaPaginaViewModel NuevaVenta { get; set; } = new();
    public List<ProductoVentaConfiguracion> Inventario { get; set; } = new();
    public bool DatosDisponibles { get; set; } = true;
}

public sealed class VentaResumen
{
    public int VentaId { get; set; }
    public DateTime Fecha { get; set; }
    public string Estado { get; set; } = string.Empty;
    public string? FacturaInterna { get; set; }
    public string Cliente { get; set; } = string.Empty;
    public string Empleado { get; set; } = string.Empty;
}

public sealed class VentaDetalleViewModel
{
    public int VentaId { get; set; }
    public DateTime Fecha { get; set; }
    public string Estado { get; set; } = string.Empty;
    public string Cliente { get; set; } = string.Empty;
    public string? IdentificacionCliente { get; set; }
    public string Empleado { get; set; } = string.Empty;
    public string? FacturaInterna { get; set; }
    public string? MetodoPago { get; set; }
    public DateTime? FechaFactura { get; set; }
    public decimal DescuentoPct { get; set; }
    public decimal ImpuestoPct { get; set; }
    public List<VentaLineaDetalle> Lineas { get; set; } = new();

    public decimal Subtotal => Lineas.Sum(l => l.Total);
    public decimal Descuento => decimal.Round(Subtotal * DescuentoPct / 100m, 2, MidpointRounding.AwayFromZero);
    public decimal BaseGravable => Subtotal - Descuento;
    public decimal Impuesto => decimal.Round(BaseGravable * ImpuestoPct / 100m, 2, MidpointRounding.AwayFromZero);
    public decimal Total => BaseGravable + Impuesto;
}

public sealed class VentaLineaDetalle
{
    public string Producto { get; set; } = string.Empty;
    public string Codigo { get; set; } = string.Empty;
    public int Cantidad { get; set; }
    public decimal Precio { get; set; }
    public decimal Total => Cantidad * Precio;
}
