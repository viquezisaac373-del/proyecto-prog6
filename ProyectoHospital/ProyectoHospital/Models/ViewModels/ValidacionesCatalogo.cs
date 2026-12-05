using System.Text.RegularExpressions;

namespace ProyectoHospital.Models.ViewModels;
public static class ValidacionesCatalogo
{
    private const string L = "A-Za-zÁÉÍÓÚÜÑáéíóúüñ";
    public const string PatronNombre =
        @"^\s*(?=.*[" + L + @"])[" + L + @"0-9][" + L + @"0-9 ()\-,./'’:+%]*\s*$";
    public const string MensajeNombre =
        "El nombre debe incluir al menos una letra y usar solo letras, números, espacios y ( ) - , . / ' : + %.";
    public const string PatronSoloLetras =
        @"^\s*[" + L + @"][" + L + @" \-]*\s*$";
    public const string MensajeSoloLetras =
        "Use solo letras, espacios y guiones (sin números ni símbolos).";
    public const string PatronPresentacion =
        @"^\s*[" + L + @"0-9][" + L + @"0-9 ()\-,./+%]*\s*$";
    public const string MensajePresentacion =
        "Use solo letras, números, espacios y ( ) - , . / + % (ejemplo: Tabletas 500 mg).";
    public const string PatronTexto =
        @"^\s*(?=[\s\S]*[" + L + @"])[\s\S]*$";
    public const string MensajeTexto =
        "Debe incluir texto con al menos una letra.";

    public static readonly Regex RxNombre = new(PatronNombre, RegexOptions.Compiled | RegexOptions.CultureInvariant);
    public static readonly Regex RxSoloLetras = new(PatronSoloLetras, RegexOptions.Compiled | RegexOptions.CultureInvariant);
    public static readonly Regex RxPresentacion = new(PatronPresentacion, RegexOptions.Compiled | RegexOptions.CultureInvariant);
    public static readonly Regex RxTexto = new(PatronTexto, RegexOptions.Compiled | RegexOptions.CultureInvariant);

    public static bool TieneCaracteresDeControl(string? valor, bool permitirSaltos)
    {
        if (string.IsNullOrEmpty(valor)) return false;
        foreach (char c in valor)
            if (char.IsControl(c) && !(permitirSaltos && c is '\n' or '\r' or '\t'))
                return true;
        return false;
    }
    public static void ExigirTexto(string? valor, string campo)
    {
        if (valor is null) return;
        if (TieneCaracteresDeControl(valor, permitirSaltos: true) || !RxTexto.IsMatch(valor))
            throw new InvalidOperationException(
                $"{campo}: debe incluir texto con al menos una letra y sin caracteres de control.");
    }
    public static string PrimeraMayuscula(string texto) =>
        texto.Length == 0 ? texto : char.ToUpperInvariant(texto[0]) + texto[1..].ToLowerInvariant();
}