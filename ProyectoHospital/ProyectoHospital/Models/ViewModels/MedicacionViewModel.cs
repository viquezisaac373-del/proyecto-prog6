namespace ProyectoHospital.Models
{
    public class MedicacionViewModel
    {
        public int MedicacionId { get; set; }
        public int EnfermedadId { get; set; }
        public string Enfermedad { get; set; } = "";

        public int MedicamentoId { get; set; }
        public string Medicamento { get; set; } = "";

        public string? Dosis { get; set; }
        public string? Periodicidad { get; set; }
        public byte? IntervaloHoras { get; set; }
        public string? TiempoMedicacion { get; set; }
    }
}
