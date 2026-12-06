using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.ModelBinding;

namespace ProyectoHospital.Models.ViewModels;
public sealed class MedicamentoResumen
{
    public int MedicamentoId { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Nombre { get; set; } = string.Empty;
    public string? Presentacion { get; set; }
    public string? ViaAdministracion { get; set; }
    public bool RequiereReceta { get; set; }
    public decimal PrecioVenta { get; set; }
    public bool Vendible { get; set; }
    public DateTime? FechaVencimiento { get; set; }
    public int StockMinimo { get; set; }
    public int StockActual { get; set; }
    public bool BajoMinimo { get; set; }
    public bool Activo { get; set; }
    public bool Vencido => FechaVencimiento.HasValue && FechaVencimiento.Value.Date < DateTime.Today;
}
public sealed class MedicamentoDetalle
{
    public int MedicamentoId { get; set; }
    public int InventarioId { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Nombre { get; set; } = string.Empty;
    public string? Descripcion { get; set; }
    public string? Presentacion { get; set; }
    public string? ViaAdministracion { get; set; }
    public int? FrecuenciaHoras { get; set; }
    public string? IndicacionesUso { get; set; }
    public string? Restricciones { get; set; }
    public bool RequiereReceta { get; set; }
    public int StockMinimo { get; set; }
    public decimal PrecioVenta { get; set; }
    public bool Vendible { get; set; }
    public DateTime? FechaVencimiento { get; set; }
    public bool ActivoMedicamento { get; set; }
    public bool ActivoInventario { get; set; }
    public bool Activo => ActivoMedicamento && ActivoInventario;
    public bool Vencido => FechaVencimiento.HasValue && FechaVencimiento.Value.Date < DateTime.Today;
    public string Huella { get; set; } = string.Empty;
}
public sealed class UsoMedicamento
{
    public int Recetas { get; set; }
    public int Medicaciones { get; set; }
    public int StockActual { get; set; }
    public bool EnUso => Recetas + Medicaciones > 0;
}

public sealed class MedicamentosIndexViewModel
{
    public string? Texto { get; set; }
    public string Estado { get; set; } = "activos";
    public string Receta { get; set; } = "todos";
    public bool BajoMinimo { get; set; }
    public List<MedicamentoResumen> Resultados { get; set; } = new();
    public bool PuedeCrear { get; set; }
    public bool PuedeEditar { get; set; }
    public const int LimiteResultados = 500;
    public bool LimiteAlcanzado => Resultados.Count >= LimiteResultados;
}

public sealed class MedicamentoDetalleViewModel
{
    public MedicamentoDetalle Medicamento { get; set; } = new();
    public UsoMedicamento Uso { get; set; } = new();
    public bool PuedeEditar { get; set; }
    public bool PuedeCambiarEstado { get; set; }
}

public sealed class MedicamentoFormViewModel : IValidatableObject
{
    public int Id { get; set; }
    public string? Huella { get; set; }

    [Required(ErrorMessage = "El nombre es obligatorio.")]
    [StringLength(200, MinimumLength = 3,
        ErrorMessage = "El nombre debe tener entre 3 y 200 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronNombre, ErrorMessage = ValidacionesCatalogo.MensajeNombre)]
    [Display(Name = "Nombre del medicamento")]
    public string Nombre { get; set; } = string.Empty;

    [Required(ErrorMessage = "El código es obligatorio.")]
    [StringLength(50, MinimumLength = 3,
        ErrorMessage = "El código debe tener entre 3 y 50 caracteres.")]
    [RegularExpression(@"^[A-Za-z0-9][A-Za-z0-9._\-]*$",
        ErrorMessage = "Use solo letras, números, punto, guion y guion bajo.")]
    [Display(Name = "Código")]
    public string Codigo { get; set; } = string.Empty;

    [Required(ErrorMessage = "Indique descripción.")]
    [StringLength(300, ErrorMessage = "La descripción admite hasta 300 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Descripción")]
    public string? Descripcion { get; set; }

    [Required(ErrorMessage = "Indique presentación.")]
    [StringLength(100, ErrorMessage = "La presentación admite hasta 100 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronPresentacion, ErrorMessage = ValidacionesCatalogo.MensajePresentacion)]
    [Display(Name = "Presentación")]
    public string? Presentacion { get; set; }

    [Required(ErrorMessage = "Indique vía de administración.")]
    [StringLength(30, ErrorMessage = "La vía admite hasta 30 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronSoloLetras, ErrorMessage = ValidacionesCatalogo.MensajeSoloLetras)]
    [Display(Name = "Vía de administración")]
    public string? ViaAdministracion { get; set; }

    [Range(1, 168, ErrorMessage = "La frecuencia debe estar entre 1 y 168 horas.")]
    [Display(Name = "Frecuencia (cada cuántas horas)")]
    public int? FrecuenciaHoras { get; set; }

    [Required(ErrorMessage = "Indique indicación de uso.")]
    [StringLength(500, ErrorMessage = "Las indicaciones admiten hasta 500 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Indicaciones de uso")]
    public string? IndicacionesUso { get; set; }

    [Required(ErrorMessage = "Indique restricciones.")]
    [StringLength(500, ErrorMessage = "Las restricciones admiten hasta 500 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Restricciones")]
    public string? Restricciones { get; set; }

    [Display(Name = "Requiere receta médica")]
    public bool RequiereReceta { get; set; }

    [Range(0, 1000000, ErrorMessage = "El stock mínimo debe estar entre 0 y 1 000 000.")]
    [Display(Name = "Stock mínimo")]
    public int StockMinimo { get; set; }

    [Range(typeof(decimal), "0", "9999999999999.99", ParseLimitsInInvariantCulture = true,
        ErrorMessage = "El precio no es válido.")]
    [Display(Name = "Precio de venta")]
    public decimal PrecioVenta { get; set; }

    [Display(Name = "Disponible para la venta")]
    public bool Vendible { get; set; } = true;

    [DataType(DataType.Date)]
    [Display(Name = "Fecha de vencimiento")]
    public DateTime? FechaVencimiento { get; set; }
    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (RequiereReceta && string.IsNullOrWhiteSpace(IndicacionesUso))
            yield return new ValidationResult(
                "Un medicamento con receta debe tener indicaciones de uso.",
                new[] { nameof(IndicacionesUso) });

        if (Vendible && PrecioVenta <= 0)
            yield return new ValidationResult(
                "Un medicamento disponible para la venta debe tener un precio mayor a 0.",
                new[] { nameof(PrecioVenta) });

        if (Vendible && !FechaVencimiento.HasValue)
            yield return new ValidationResult("Indique el vencimiento del medicamento vendible.", new[] { nameof(FechaVencimiento) });

        if (Vendible && RequiereReceta)
            yield return new ValidationResult("Los medicamentos con receta no se habilitan para venta pública en esta versión.", new[] { nameof(Vendible) });

        bool vencido = FechaVencimiento.HasValue && FechaVencimiento.Value.Date < DateTime.Today;
        if (vencido && Vendible)
            yield return new ValidationResult(
                "No se puede ofrecer a la venta un medicamento vencido.",
                new[] { nameof(FechaVencimiento) });
        else if (vencido && Id == 0)
            yield return new ValidationResult(
                "No se puede registrar un medicamento que ya está vencido.",
                new[] { nameof(FechaVencimiento) });
    }
    [BindNever]
    public List<string> ViasSugeridas { get; set; } = new();
}