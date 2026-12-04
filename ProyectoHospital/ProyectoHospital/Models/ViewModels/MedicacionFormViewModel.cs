using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Microsoft.AspNetCore.Mvc.Rendering;

namespace ProyectoHospital.Models.ViewModels;

public class MedicacionFormViewModel
{
    [Required(ErrorMessage = "Seleccione una enfermedad.")]
    public int? EnfermedadId { get; set; }

    [Required(ErrorMessage = "Seleccione un medicamento.")]
    public int? MedicamentoId { get; set; }

    [StringLength(130)]
    public string? Dosis { get; set; }

    [StringLength(130)]
    public string? Periodicidad { get; set; }

    [Range(1, 168, ErrorMessage = "El intervalo debe estar entre 1 y 168 horas.")]
    public int? IntervaloHoras { get; set; }

    [StringLength(130)]
    public string? TiempoMedicacion { get; set; }

    [BindNever]
    public List<SelectListItem> Enfermedades { get; set; } = new();

    [BindNever]
    public List<SelectListItem> Medicamentos { get; set; } = new();
}