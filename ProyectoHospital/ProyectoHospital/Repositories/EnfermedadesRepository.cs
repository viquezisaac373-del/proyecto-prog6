using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace ProyectoHospital.Repositories;
public sealed class EnfermedadesRepository
{
    private static readonly Regex RxCie10 =
        new(@"^[A-Z][0-9]{2}(\.[0-9A-Z]{1,4})?$", RegexOptions.Compiled);

    private readonly string _conexion;

    public EnfermedadesRepository(IConfiguration configuration)
    {
        _conexion = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException("La cadena de conexión HospitalDB no está configurada.");
    }
    /// <param name="activa">true = activas, false = inactivas, null = todas.</param>
    public async Task<List<EnfermedadResumen>> BuscarAsync(
        string? texto, string? especialidad, bool? activa)
    {
        texto = Limpiar(texto);
        especialidad = Limpiar(especialidad);
        if (texto is { Length: > 150 }) texto = texto[..150];
        string? patron = texto is null
            ? null
            : "%" + texto.Replace("\\", "\\\\").Replace("%", "\\%")
                         .Replace("_", "\\_").Replace("[", "\\[") + "%";
        const string sql = @"
SELECT TOP (@Limite) EnfermedadId, Nombre, CodigoCIE10, Especialidad, Activa
FROM dbo.Enfermedades
WHERE (@Activa IS NULL OR Activa = @Activa)
  AND (@Especialidad IS NULL
       OR Especialidad COLLATE Latin1_General_CI_AI = @Especialidad COLLATE Latin1_General_CI_AI)
  AND (@Patron IS NULL
       OR Nombre       COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR CodigoCIE10  COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR Sintomas     COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR Descripcion  COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR Especialidad COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\')
ORDER BY Nombre, EnfermedadId;";

        var resultado = new List<EnfermedadResumen>();
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.Add("@Limite", SqlDbType.Int).Value = EnfermedadesIndexViewModel.LimiteResultados;
        cmd.Parameters.Add("@Activa", SqlDbType.Bit).Value = (object?)activa ?? DBNull.Value;
        cmd.Parameters.Add("@Especialidad", SqlDbType.NVarChar, 100).Value = (object?)especialidad ?? DBNull.Value;
        cmd.Parameters.Add("@Patron", SqlDbType.NVarChar, 400).Value = (object?)patron ?? DBNull.Value;
        await using var r = await cmd.ExecuteReaderAsync();
        while (await r.ReadAsync())
            resultado.Add(new EnfermedadResumen
            {
                EnfermedadId = r.GetInt32(0),
                Nombre = r.GetString(1),
                CodigoCIE10 = r.IsDBNull(2) ? null : r.GetString(2),
                Especialidad = r.IsDBNull(3) ? null : r.GetString(3),
                Activa = r.GetBoolean(4)
            });
        return resultado;
    }

    public async Task<EnfermedadDetalle?> ObtenerAsync(int id)
    {
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        return await LeerDetalleAsync(cn, null, id, bloquear: false);
    }

    public async Task<UsoEnfermedad> ObtenerUsoAsync(int id)
    {
        const string sql = @"
SELECT
    (SELECT COUNT(*) FROM dbo.PacientesEnfermedades WHERE EnfermedadId = @Id AND Activa = 1),
    (SELECT COUNT(*) FROM dbo.Citas WHERE EnfermedadId = @Id),
    (SELECT COUNT(*) FROM dbo.Medicacion WHERE EnfermedadId = @Id);";

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
        await using var r = await cmd.ExecuteReaderAsync();
        await r.ReadAsync();
        return new UsoEnfermedad
        {
            PacientesActivos = r.GetInt32(0),
            Citas = r.GetInt32(1),
            Medicaciones = r.GetInt32(2)
        };
    }

    public async Task<List<string>> ListarEspecialidadesAsync()
    {
        const string sql = @"
SELECT DISTINCT Especialidad
FROM dbo.Enfermedades
WHERE Especialidad IS NOT NULL
ORDER BY Especialidad;";

        var lista = new List<string>();
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        await using var r = await cmd.ExecuteReaderAsync();
        while (await r.ReadAsync())
            lista.Add(r.GetString(0));
        return lista;
    }
    public async Task<int> CrearAsync(EnfermedadFormViewModel f, int actor)
    {
        var d = Normalizar(f);

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            d = await ValidarContraCatalogoAsync(cn, tx, 0, d);

            const string sql = @"
INSERT INTO dbo.Enfermedades
    (Nombre, CodigoCIE10, Descripcion, Sintomas, Tratamiento_General,
     Prevencion, Especialidad, Activa)
OUTPUT INSERTED.EnfermedadId
VALUES (@Nombre, @Cie, @Descripcion, @Sintomas, @Tratamiento,
        @Prevencion, @Especialidad, 1);";

            int id;
            using (var cmd = new SqlCommand(sql, cn, tx))
            {
                AgregarCampos(cmd, d);
                id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            }

            await AuditarAsync(cn, tx, actor, "INSERT", id, null, Describir(d, activa: true));
            tx.Commit();
            return id;
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            tx.Rollback();
            throw new InvalidOperationException("Ya existe una enfermedad con ese nombre.", ex);
        }
        catch { tx.Rollback(); throw; }
    }

    /// <exception cref="KeyNotFoundException">La enfermedad ya no existe.</exception>
    /// <exception cref="InvalidOperationException">Datos inválidos, nombre duplicado o edición simultánea.</exception>
    public async Task ActualizarAsync(EnfermedadFormViewModel f, int actor)
    {
        var d = Normalizar(f);

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            var actual = await LeerDetalleAsync(cn, tx, f.Id, bloquear: true)
                ?? throw new KeyNotFoundException("La enfermedad ya no existe.");

            if (!string.Equals(f.Huella, actual.Huella, StringComparison.Ordinal))
                throw new InvalidOperationException(
                    "Otro usuario modificó esta enfermedad mientras la editaba. " +
                    "Recargue la página para ver los datos actuales.");

            d = await ValidarContraCatalogoAsync(cn, tx, f.Id, d);

            const string sql = @"
UPDATE dbo.Enfermedades
SET Nombre = @Nombre,
    CodigoCIE10 = @Cie,
    Descripcion = @Descripcion,
    Sintomas = @Sintomas,
    Tratamiento_General = @Tratamiento,
    Prevencion = @Prevencion,
    Especialidad = @Especialidad
WHERE EnfermedadId = @Id;";

            using (var cmd = new SqlCommand(sql, cn, tx))
            {
                AgregarCampos(cmd, d);
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = f.Id;
                await cmd.ExecuteNonQueryAsync();
            }

            await AuditarAsync(cn, tx, actor, "UPDATE", f.Id,
                Describir(actual), Describir(d, actual.Activa));
            tx.Commit();
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            tx.Rollback();
            throw new InvalidOperationException("Ya existe una enfermedad con ese nombre.", ex);
        }
        catch { tx.Rollback(); throw; }
    }
    public async Task CambiarEstadoAsync(int id, bool activar, int actor)
    {
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            var actual = await LeerDetalleAsync(cn, tx, id, bloquear: true)
                ?? throw new KeyNotFoundException("La enfermedad ya no existe.");

            if (actual.Activa == activar)
                throw new InvalidOperationException("La enfermedad ya se encuentra en ese estado.");

            const string sql = "UPDATE dbo.Enfermedades SET Activa = @Activa WHERE EnfermedadId = @Id;";
            using (var cmd = new SqlCommand(sql, cn, tx))
            {
                cmd.Parameters.Add("@Activa", SqlDbType.Bit).Value = activar;
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
                await cmd.ExecuteNonQueryAsync();
            }

            await AuditarAsync(cn, tx, actor, "UPDATE", id,
                $"Activa={(actual.Activa ? 1 : 0)}",
                $"Activa={(activar ? 1 : 0)}; {(activar ? "Enfermedad reactivada" : "Enfermedad desactivada")}: {actual.Nombre}");
            tx.Commit();
        }
        catch { tx.Rollback(); throw; }
    }

    private sealed record Datos(
        string Nombre, string? Cie, string? Descripcion, string? Sintomas,
        string? Tratamiento, string? Prevencion, string Especialidad);

    private static string? Limpiar(string? v) =>
        string.IsNullOrWhiteSpace(v) ? null : v.Trim();
    private static Datos Normalizar(EnfermedadFormViewModel f)
    {
        string nombre = Regex.Replace((f.Nombre ?? string.Empty).Trim(), @"\s+", " ");
        string especialidad = Regex.Replace((f.Especialidad ?? string.Empty).Trim(), @"\s+", " ");
        string? cie = Limpiar(f.CodigoCIE10)?.ToUpperInvariant();
        string? descripcion = Limpiar(f.Descripcion);
        string? sintomas = Limpiar(f.Sintomas);
        string? tratamiento = Limpiar(f.TratamientoGeneral);
        string? prevencion = Limpiar(f.Prevencion);

        if (nombre.Length is < 3 or > 150)
            throw new InvalidOperationException("El nombre debe tener entre 3 y 150 caracteres.");
        if (!ValidacionesCatalogo.RxNombre.IsMatch(nombre))
            throw new InvalidOperationException(ValidacionesCatalogo.MensajeNombre);
        if (cie is not null && !RxCie10.IsMatch(cie))
            throw new InvalidOperationException("El código CIE-10 no es válido (ejemplos: I10, E11.9).");
        if (especialidad.Length is < 1 or > 100)
            throw new InvalidOperationException("La especialidad es obligatoria (máximo 100 caracteres).");
        if (!ValidacionesCatalogo.RxSoloLetras.IsMatch(especialidad))
            throw new InvalidOperationException("Especialidad: " + ValidacionesCatalogo.MensajeSoloLetras);
        if (descripcion?.Length > 400)
            throw new InvalidOperationException("La descripción supera los 400 caracteres.");
        if (sintomas?.Length > 300)
            throw new InvalidOperationException("Los síntomas superan los 300 caracteres.");
        if (tratamiento?.Length > 500)
            throw new InvalidOperationException("El tratamiento supera los 500 caracteres.");
        if (prevencion?.Length > 500)
            throw new InvalidOperationException("La prevención supera los 500 caracteres.");

        if (descripcion is null || sintomas is null || tratamiento is null)
            throw new InvalidOperationException("Complete descripción, síntomas y tratamiento general.");
        ValidacionesCatalogo.ExigirTexto(descripcion, "Descripción");
        ValidacionesCatalogo.ExigirTexto(sintomas, "Síntomas");
        ValidacionesCatalogo.ExigirTexto(tratamiento, "Tratamiento general");
        ValidacionesCatalogo.ExigirTexto(prevencion, "Prevención");

        return new Datos(nombre, cie, descripcion, sintomas, tratamiento, prevencion, especialidad);
    }
    private static async Task<Datos> ValidarContraCatalogoAsync(
        SqlConnection cn, SqlTransaction tx, int idExcluir, Datos d)
    {
        const string sqlNombre = @"
SELECT TOP (1) Nombre
FROM dbo.Enfermedades
WHERE EnfermedadId <> @Id
  AND Nombre COLLATE Latin1_General_CI_AI = @Nombre COLLATE Latin1_General_CI_AI;";
        using (var cmd = new SqlCommand(sqlNombre, cn, tx))
        {
            cmd.Parameters.Add("@Id", SqlDbType.Int).Value = idExcluir;
            cmd.Parameters.Add("@Nombre", SqlDbType.NVarChar, 150).Value = d.Nombre;
            if (await cmd.ExecuteScalarAsync() is string existente)
                throw new InvalidOperationException(
                    $"Ya existe una enfermedad con un nombre equivalente: \"{existente}\".");
        }

        if (d.Cie is not null)
        {
            const string sqlCie = @"
SELECT TOP (1) Nombre
FROM dbo.Enfermedades
WHERE EnfermedadId <> @Id AND CodigoCIE10 = @Cie;";
            using var cmd = new SqlCommand(sqlCie, cn, tx);
            cmd.Parameters.Add("@Id", SqlDbType.Int).Value = idExcluir;
            cmd.Parameters.Add("@Cie", SqlDbType.NVarChar, 10).Value = d.Cie;
            if (await cmd.ExecuteScalarAsync() is string otra)
                throw new InvalidOperationException(
                    $"El código CIE-10 {d.Cie} ya está asignado a \"{otra}\".");
        }

        const string sqlEspecialidad = @"
SELECT TOP (1) Especialidad
FROM dbo.Enfermedades
WHERE Especialidad COLLATE Latin1_General_CI_AI = @Esp COLLATE Latin1_General_CI_AI
GROUP BY Especialidad
ORDER BY COUNT(*) DESC, Especialidad;";
        using (var cmd = new SqlCommand(sqlEspecialidad, cn, tx))
        {
            cmd.Parameters.Add("@Esp", SqlDbType.NVarChar, 100).Value = d.Especialidad;
            string especialidad = await cmd.ExecuteScalarAsync() is string previa
                ? previa
                : ValidacionesCatalogo.PrimeraMayuscula(d.Especialidad);
            return d with { Especialidad = especialidad };
        }
    }

    private static void AgregarCampos(SqlCommand cmd, Datos d)
    {
        cmd.Parameters.Add("@Nombre", SqlDbType.NVarChar, 150).Value = d.Nombre;
        cmd.Parameters.Add("@Cie", SqlDbType.NVarChar, 10).Value = (object?)d.Cie ?? DBNull.Value;
        cmd.Parameters.Add("@Descripcion", SqlDbType.NVarChar, 400).Value = (object?)d.Descripcion ?? DBNull.Value;
        cmd.Parameters.Add("@Sintomas", SqlDbType.NVarChar, 300).Value = (object?)d.Sintomas ?? DBNull.Value;
        cmd.Parameters.Add("@Tratamiento", SqlDbType.NVarChar, 500).Value = (object?)d.Tratamiento ?? DBNull.Value;
        cmd.Parameters.Add("@Prevencion", SqlDbType.NVarChar, 500).Value = (object?)d.Prevencion ?? DBNull.Value;
        cmd.Parameters.Add("@Especialidad", SqlDbType.NVarChar, 100).Value = d.Especialidad;
    }

    private static async Task<EnfermedadDetalle?> LeerDetalleAsync(
        SqlConnection cn, SqlTransaction? tx, int id, bool bloquear)
    {
        string sql = $@"
SELECT EnfermedadId, Nombre, CodigoCIE10, Descripcion, Sintomas,
       Tratamiento_General, Prevencion, Especialidad, Activa
FROM dbo.Enfermedades{(bloquear ? " WITH (UPDLOCK, HOLDLOCK)" : string.Empty)}
WHERE EnfermedadId = @Id;";

        await using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
        await using var r = await cmd.ExecuteReaderAsync();
        if (!await r.ReadAsync()) return null;

        string? Texto(int i) => r.IsDBNull(i) ? null : r.GetString(i);

        var e = new EnfermedadDetalle
        {
            EnfermedadId = r.GetInt32(0),
            Nombre = r.GetString(1),
            CodigoCIE10 = Texto(2),
            Descripcion = Texto(3),
            Sintomas = Texto(4),
            TratamientoGeneral = Texto(5),
            Prevencion = Texto(6),
            Especialidad = Texto(7),
            Activa = r.GetBoolean(8)
        };
        e.Huella = CalcularHuella(e);
        return e;
    }

    private static string CalcularHuella(EnfermedadDetalle e)
    {
        string contenido = string.Join('\u001F',
            e.Nombre, e.CodigoCIE10 ?? "", e.Descripcion ?? "", e.Sintomas ?? "",
            e.TratamientoGeneral ?? "", e.Prevencion ?? "", e.Especialidad ?? "",
            e.Activa ? "1" : "0");
        return Convert.ToBase64String(SHA256.HashData(Encoding.UTF8.GetBytes(contenido)));
    }

    private static string Describir(Datos d, bool activa) =>
        $"Nombre={d.Nombre}; CodigoCIE10={d.Cie}; Especialidad={d.Especialidad}; " +
        $"Descripcion={d.Descripcion}; Sintomas={d.Sintomas}; Tratamiento={d.Tratamiento}; " +
        $"Prevencion={d.Prevencion}; Activa={(activa ? 1 : 0)}";

    private static string Describir(EnfermedadDetalle e) =>
        $"Nombre={e.Nombre}; CodigoCIE10={e.CodigoCIE10}; Especialidad={e.Especialidad}; " +
        $"Descripcion={e.Descripcion}; Sintomas={e.Sintomas}; Tratamiento={e.TratamientoGeneral}; " +
        $"Prevencion={e.Prevencion}; Activa={(e.Activa ? 1 : 0)}";

    private static async Task AuditarAsync(
        SqlConnection cn, SqlTransaction tx, int actor,
        string accion, int id, string? anteriores, string nuevos)
    {
        const string sql = @"
INSERT INTO dbo.BitacoraAuditoria
    (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
VALUES (@Usuario, @Accion, N'Enfermedades', @Registro, @Anteriores, @Nuevos, N'EnfermedadesController');";
        using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Usuario", SqlDbType.Int).Value = actor;
        cmd.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
        cmd.Parameters.Add("@Registro", SqlDbType.NVarChar, 100).Value = id.ToString();
        cmd.Parameters.Add("@Anteriores", SqlDbType.NVarChar, -1).Value = (object?)anteriores ?? DBNull.Value;
        cmd.Parameters.Add("@Nuevos", SqlDbType.NVarChar, -1).Value = nuevos;
        await cmd.ExecuteNonQueryAsync();
    }
}