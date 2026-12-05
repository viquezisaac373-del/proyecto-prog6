namespace ProyectoHospital.Models.ViewModels;

public sealed class CompraClienteFormulario
{
    public List<LineaSolicitudVenta> Lineas { get; set; } =
        Enumerable.Range(0, 6).Select(_ => new LineaSolicitudVenta()).ToList();
}
public sealed class CompraClienteResumen
{
    public int VentaId { get; set; }
    public DateTime Fecha { get; set; }
    public string Estado { get; set; } = "";
    public string? NumeroFactura { get; set; }
    public decimal Total { get; set; }
}
public sealed class ClienteCatalogoPaginaViewModel
{
    public CompraClienteFormulario Formulario { get; set; } = new();
    public List<ProductoVentaOpcion> Productos { get; set; } = new();
    public List<CompraClienteResumen> Pedidos { get; set; } = new();
    public decimal ImpuestoPct { get; set; }
    public bool DatosDisponibles { get; set; } = true;
}
