using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.ModelBinding;

namespace ProyectoHospital.Models.ViewModels;
public sealed class EnfermedadResumen
{
    public int EnfermedadId { get; set; }
    public string Nombre { get; set; } = string.Empty;
    public string? CodigoCIE10 { get; set; }
    public string? Especialidad { get; set; }
    public bool Activa { get; set; }
}
public sealed class EnfermedadDetalle
{
    public int EnfermedadId { get; set; }
    public string Nombre { get; set; } = string.Empty;
    public string? CodigoCIE10 { get; set; }
    public string? Descripcion { get; set; }
    public string? Sintomas { get; set; }
    public string? TratamientoGeneral { get; set; }
    public string? Prevencion { get; set; }
    public string? Especialidad { get; set; }
    public bool Activa { get; set; }
    public string Huella { get; set; } = string.Empty;
}
public sealed class UsoEnfermedad
{
    public int PacientesActivos { get; set; }
    public int Citas { get; set; }
    public int Medicaciones { get; set; }
    public bool EnUso => PacientesActivos + Citas + Medicaciones > 0;
}

public sealed class EnfermedadesIndexViewModel
{
    public string? Texto { get; set; }
    public string? Especialidad { get; set; }
    public string Estado { get; set; } = "activas";
    public List<EnfermedadResumen> Resultados { get; set; } = new();
    public List<string> Especialidades { get; set; } = new();
    public bool PuedeCrear { get; set; }
    public bool PuedeEditar { get; set; }
    public const int LimiteResultados = 500;
    public bool LimiteAlcanzado => Resultados.Count >= LimiteResultados;
}

public sealed class EnfermedadDetalleViewModel
{
    public EnfermedadDetalle Enfermedad { get; set; } = new();
    public UsoEnfermedad Uso { get; set; } = new();
    public bool PuedeEditar { get; set; }
    public bool PuedeCambiarEstado { get; set; }
}

public sealed class EnfermedadFormViewModel
{
    public int Id { get; set; }
    public string? Huella { get; set; }

    [Required(ErrorMessage = "El nombre es obligatorio.")]
    [StringLength(150, MinimumLength = 3,
        ErrorMessage = "El nombre debe tener entre 3 y 150 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronNombre, ErrorMessage = ValidacionesCatalogo.MensajeNombre)]
    [Display(Name = "Nombre")]
    public string Nombre { get; set; } = string.Empty;

    [StringLength(10, ErrorMessage = "El código CIE-10 admite hasta 10 caracteres.")]
    [RegularExpression(@"^[A-Za-z][0-9]{2}(\.[0-9A-Za-z]{1,4})?$",
        ErrorMessage = "Código CIE-10 no válido (ejemplos: I10, E11.9).")]
    [Display(Name = "Código CIE-10")]
    public string? CodigoCIE10 { get; set; }

    [Required(ErrorMessage = "La especialidad es obligatoria.")]
    [StringLength(100, ErrorMessage = "La especialidad admite hasta 100 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronSoloLetras, ErrorMessage = ValidacionesCatalogo.MensajeSoloLetras)]
    [Display(Name = "Especialidad")]
    public string Especialidad { get; set; } = string.Empty;

    [Required(ErrorMessage = "Indique descripción.")]
    [StringLength(400, ErrorMessage = "La descripción admite hasta 400 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Descripción")]
    public string? Descripcion { get; set; }

    [Required(ErrorMessage = "Indique síntomas.")]
    [StringLength(300, ErrorMessage = "Los síntomas admiten hasta 300 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Síntomas")]
    public string? Sintomas { get; set; }

    [Required(ErrorMessage = "Indique tratamiento general.")]
    [StringLength(500, ErrorMessage = "El tratamiento admite hasta 500 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Tratamiento general")]
    public string? TratamientoGeneral { get; set; }

    [StringLength(500, ErrorMessage = "La prevención admite hasta 500 caracteres.")]
    [RegularExpression(ValidacionesCatalogo.PatronTexto, ErrorMessage = ValidacionesCatalogo.MensajeTexto)]
    [Display(Name = "Prevención")]
    public string? Prevencion { get; set; }
    [BindNever]
    public List<string> EspecialidadesSugeridas { get; set; } = new();
}