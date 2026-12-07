using System.ComponentModel.DataAnnotations;

namespace ProyectoHospital.Models.ViewModels
{
    public class IdentificacionRecienNacidoViewModel
    {
        [Range(1, int.MaxValue)]
        public int PacienteId { get; set; }

        [Required(ErrorMessage = "La identificación oficial es obligatoria.")]
        [StringLength(9, MinimumLength = 9,
            ErrorMessage = "La cédula costarricense debe contener exactamente 9 dígitos.")]
        [RegularExpression(FormatosIdentidadContacto.CedulaNumerica,
            ErrorMessage = "La cédula debe contener 9 dígitos y comenzar entre 1 y 9.")]
        public string NumeroIdentificacion { get; set; } = "";
    }
}
