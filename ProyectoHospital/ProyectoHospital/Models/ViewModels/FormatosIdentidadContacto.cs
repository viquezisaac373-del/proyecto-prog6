using System.Text.RegularExpressions;

namespace ProyectoHospital.Models.ViewModels;

/// <summary>Formatos solicitados por el cliente, compatibles con el almacenamiento numérico actual.</summary>
public static class FormatosIdentidadContacto
{
    public const string CedulaNumerica = @"^[1-9][0-9]{8}$";
    public const string Cedula = @"^[1-9]-?[0-9]{4}-?[0-9]{4}$";
    public const string Dimex = @"^1[0-9]{10,11}$";
    public const string IdentificacionNumerica = @"^(?:[1-9]-?[0-9]{4}-?[0-9]{4}|1[0-9]{10,11})$";
    // Formatos nacionales; pasaporte se valida por longitud y alfanuméricos, no por autenticidad.
    public const string IdentificacionProveedor = @"^(?:[1-9]-?[0-9]{4}-?[0-9]{4}|[234]-?[0-9]{3}-?[A-Z0-9]{6}|1[0-9]{10,11}|(?=[A-Za-z0-9]{6,15}$)(?=.*[A-Za-z])[A-Za-z0-9]+)$";
    public const string TelefonoCR = @"^(?:\+506[ -]?)?[245678][0-9]{3}[ -]?[0-9]{4}$";
    public const string Correo = @"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$";

    public static bool CedulaValida(string? valor) =>
        valor is not null && Regex.IsMatch(valor, Cedula);

    public static bool DimexValido(string? valor) =>
        valor is not null && Regex.IsMatch(valor, Dimex);

    public static string MostrarTelefono(string? valor)
    {
        if (string.IsNullOrWhiteSpace(valor)) return "—";
        string limpio = valor.Replace(" ", "").Replace("-", "");
        if (limpio.StartsWith("506", StringComparison.Ordinal) && limpio.Length == 11)
            limpio = limpio[3..];
        if (Regex.IsMatch(limpio, @"^[245678][0-9]{7}$"))
            return $"+506 {limpio[..4]}-{limpio[4..]}";
        if (Regex.IsMatch(valor, TelefonoCR))
        {
            string local = NormalizarTelefonoCR(valor);
            return $"+506 {local[..4]}-{local[4..]}";
        }
        return valor;
    }

    // Utilizar únicamente después de validar el formato.
    public static string NormalizarIdentificacion(string valor) => valor.Replace("-", "");
    public static string NormalizarTelefonoCR(string valor)
    {
        string limpio = valor.Replace(" ", "").Replace("-", "");
        return limpio.StartsWith("+506", StringComparison.Ordinal) ? limpio[4..] : limpio;
    }
}
