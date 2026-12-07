using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace ProyectoHospital.Repositories;
public sealed class MedicamentosRepository
{
    private const string CategoriaInventario = "Medicamentos";
    private static readonly Regex RxCodigo =
        new(@"^[A-Z0-9][A-Z0-9._\-]{2,49}$", RegexOptions.Compiled);

    private readonly string _conexion;

    public MedicamentosRepository(IConfiguration configuration)
    {
        _conexion = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException("La cadena de conexión HospitalDB no está configurada.");
    }
    /// <param name="activo">true = activos, false = inactivos, null = todos.</param>
    /// <param name="receta">true = requieren receta, false = venta libre, null = todos.</param>
    public async Task<List<MedicamentoResumen>> BuscarAsync(
        string? texto, bool? activo, bool? receta, bool soloBajoMinimo)
    {
        texto = Limpiar(texto);
        if (texto is { Length: > 150 }) texto = texto[..150];
        string? patron = texto is null
            ? null
            : "%" + texto.Replace("\\", "\\\\").Replace("%", "\\%")
                         .Replace("_", "\\_").Replace("[", "\\[") + "%";
        const string sql = @"
SELECT TOP (@Limite)
    m.MedicamentoId, i.Codigo, i.Nombre_del_Producto, m.Presentacion, m.ViaAdministracion,
    m.Requiere_Receta, i.PrecioVenta, i.Vendible, i.FechaVencimiento,
    i.StockMinimo, s.StockActual, s.BajoMinimo, a.Activo
FROM dbo.Medicamentos AS m
JOIN dbo.Inventario AS i ON i.InventarioId = m.InventarioId
JOIN dbo.vw_StockInventario AS s ON s.InventarioId = i.InventarioId
CROSS APPLY (SELECT CAST(CASE WHEN m.Activo = 1 AND i.Activo = 1 THEN 1 ELSE 0 END AS BIT) AS Activo) AS a
WHERE (@Activo IS NULL OR a.Activo = @Activo)
  AND (@Receta IS NULL OR m.Requiere_Receta = @Receta)
  AND (@SoloBajo = 0 OR s.BajoMinimo = 1)
  AND (@Patron IS NULL
       OR i.Nombre_del_Producto COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR i.Codigo              COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR m.Presentacion        COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR m.ViaAdministracion   COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\'
       OR m.Indicaciones_Uso    COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI ESCAPE N'\')
ORDER BY i.Nombre_del_Producto, m.MedicamentoId;";

        var resultado = new List<MedicamentoResumen>();
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.Add("@Limite", SqlDbType.Int).Value = MedicamentosIndexViewModel.LimiteResultados;
        cmd.Parameters.Add("@Activo", SqlDbType.Bit).Value = (object?)activo ?? DBNull.Value;
        cmd.Parameters.Add("@Receta", SqlDbType.Bit).Value = (object?)receta ?? DBNull.Value;
        cmd.Parameters.Add("@SoloBajo", SqlDbType.Bit).Value = soloBajoMinimo;
        cmd.Parameters.Add("@Patron", SqlDbType.NVarChar, 400).Value = (object?)patron ?? DBNull.Value;
        await using var r = await cmd.ExecuteReaderAsync();
        while (await r.ReadAsync())
            resultado.Add(new MedicamentoResumen
            {
                MedicamentoId = r.GetInt32(0),
                Codigo = r.GetString(1),
                Nombre = r.GetString(2),
                Presentacion = r.IsDBNull(3) ? null : r.GetString(3),
                ViaAdministracion = r.IsDBNull(4) ? null : r.GetString(4),
                RequiereReceta = r.GetBoolean(5),
                PrecioVenta = r.GetDecimal(6),
                Vendible = r.GetBoolean(7),
                FechaVencimiento = r.IsDBNull(8) ? null : r.GetDateTime(8),
                StockMinimo = r.GetInt32(9),
                StockActual = r.GetInt32(10),
                BajoMinimo = r.GetInt32(11) == 1,
                Activo = r.GetBoolean(12)
            });
        return resultado;
    }

    public async Task<MedicamentoDetalle?> ObtenerAsync(int id)
    {
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        return await LeerDetalleAsync(cn, null, id, bloquear: false);
    }

    public async Task<UsoMedicamento> ObtenerUsoAsync(int id)
    {
        const string sql = @"
SELECT
    (SELECT COUNT(*) FROM dbo.Recetas WHERE MedicamentoId = @Id),
    (SELECT COUNT(*) FROM dbo.Medicacion WHERE MedicamentoId = @Id),
    ISNULL((SELECT s.StockActual
            FROM dbo.Medicamentos AS m
            JOIN dbo.vw_StockInventario AS s ON s.InventarioId = m.InventarioId
            WHERE m.MedicamentoId = @Id), 0);";

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
        await using var r = await cmd.ExecuteReaderAsync();
        await r.ReadAsync();
        return new UsoMedicamento
        {
            Recetas = r.GetInt32(0),
            Medicaciones = r.GetInt32(1),
            StockActual = r.GetInt32(2)
        };
    }

    public async Task<List<string>> ListarViasAsync()
    {
        const string sql = @"
SELECT DISTINCT ViaAdministracion
FROM dbo.Medicamentos
WHERE ViaAdministracion IS NOT NULL
ORDER BY ViaAdministracion;";

        var lista = new List<string>();
        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        await using var r = await cmd.ExecuteReaderAsync();
        while (await r.ReadAsync())
            lista.Add(r.GetString(0));
        return lista;
    }
    public async Task<int> CrearAsync(MedicamentoFormViewModel f, int actor)
    {
        var d = Normalizar(f, esAlta: true);

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            d = await ValidarContraCatalogoAsync(cn, tx, 0, d);

            const string sqlInventario = @"
INSERT INTO dbo.Inventario
    (Nombre_del_Producto, Categoria, Descripcion, Codigo, StockMinimo,
     PrecioVenta, Vendible, FechaVencimiento, Activo)
OUTPUT INSERTED.InventarioId
VALUES (@Nombre, @Categoria, @Descripcion, @Codigo, @StockMinimo,
        @Precio, @Vendible, @Vence, 1);";

            int inventarioId;
            using (var cmd = new SqlCommand(sqlInventario, cn, tx))
            {
                AgregarInventario(cmd, d);
                cmd.Parameters.Add("@Categoria", SqlDbType.NVarChar, 100).Value = CategoriaInventario;
                inventarioId = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            }

            const string sqlMedicamento = @"
INSERT INTO dbo.Medicamentos
    (InventarioId, Presentacion, ViaAdministracion, Indicaciones_Uso,
     Restricciones, FrecuenciaHoras, Requiere_Receta, Activo)
OUTPUT INSERTED.MedicamentoId
VALUES (@InventarioId, @Presentacion, @Via, @Indicaciones,
        @Restricciones, @Frecuencia, @Receta, 1);";

            int medicamentoId;
            using (var cmd = new SqlCommand(sqlMedicamento, cn, tx))
            {
                AgregarMedicamento(cmd, d);
                cmd.Parameters.Add("@InventarioId", SqlDbType.Int).Value = inventarioId;
                medicamentoId = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            }

            await AuditarAsync(cn, tx, actor, "INSERT", medicamentoId, null,
                Describir(d, inventarioId, activo: true));
            tx.Commit();
            return medicamentoId;
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            tx.Rollback();
            throw new InvalidOperationException("Ya existe un producto con ese código.", ex);
        }
        catch { tx.Rollback(); throw; }
    }

    /// <exception cref="KeyNotFoundException">El medicamento ya no existe.</exception>
    /// <exception cref="InvalidOperationException">Datos inválidos, código duplicado o edición simultánea.</exception>
    public async Task ActualizarAsync(MedicamentoFormViewModel f, int actor)
    {
        var d = Normalizar(f, esAlta: false);

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            var actual = await LeerDetalleAsync(cn, tx, f.Id, bloquear: true)
                ?? throw new KeyNotFoundException("El medicamento ya no existe.");

            if (!string.Equals(f.Huella, actual.Huella, StringComparison.Ordinal))
                throw new InvalidOperationException(
                    "Otro usuario modificó este medicamento mientras lo editaba. " +
                    "Recargue la página para ver los datos actuales.");

            d = await ValidarContraCatalogoAsync(cn, tx, f.Id, d);

            const string sqlInventario = @"
UPDATE dbo.Inventario
SET Nombre_del_Producto = @Nombre,
    Descripcion = @Descripcion,
    Codigo = @Codigo,
    StockMinimo = @StockMinimo,
    PrecioVenta = @Precio,
    Vendible = @Vendible,
    FechaVencimiento = @Vence
WHERE InventarioId = @InventarioId;";

            using (var cmd = new SqlCommand(sqlInventario, cn, tx))
            {
                AgregarInventario(cmd, d);
                cmd.Parameters.Add("@InventarioId", SqlDbType.Int).Value = actual.InventarioId;
                await cmd.ExecuteNonQueryAsync();
            }

            const string sqlMedicamento = @"
UPDATE dbo.Medicamentos
SET Presentacion = @Presentacion,
    ViaAdministracion = @Via,
    Indicaciones_Uso = @Indicaciones,
    Restricciones = @Restricciones,
    FrecuenciaHoras = @Frecuencia,
    Requiere_Receta = @Receta
WHERE MedicamentoId = @MedicamentoId;";

            using (var cmd = new SqlCommand(sqlMedicamento, cn, tx))
            {
                AgregarMedicamento(cmd, d);
                cmd.Parameters.Add("@MedicamentoId", SqlDbType.Int).Value = f.Id;
                await cmd.ExecuteNonQueryAsync();
            }

            await AuditarAsync(cn, tx, actor, "UPDATE", f.Id,
                Describir(actual), Describir(d, actual.InventarioId, actual.Activo));
            tx.Commit();
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            tx.Rollback();
            throw new InvalidOperationException("Ya existe un producto con ese código.", ex);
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
                ?? throw new KeyNotFoundException("El medicamento ya no existe.");

            bool yaEnEseEstado = activar
                ? actual.ActivoMedicamento && actual.ActivoInventario
                : !actual.ActivoMedicamento && !actual.ActivoInventario;
            if (yaEnEseEstado)
                throw new InvalidOperationException("El medicamento ya se encuentra en ese estado.");

            using (var cmd = new SqlCommand(
                "UPDATE dbo.Inventario SET Activo = @Activo WHERE InventarioId = @InventarioId;", cn, tx))
            {
                cmd.Parameters.Add("@Activo", SqlDbType.Bit).Value = activar;
                cmd.Parameters.Add("@InventarioId", SqlDbType.Int).Value = actual.InventarioId;
                await cmd.ExecuteNonQueryAsync();
            }

            using (var cmd = new SqlCommand(
                "UPDATE dbo.Medicamentos SET Activo = @Activo WHERE MedicamentoId = @Id;", cn, tx))
            {
                cmd.Parameters.Add("@Activo", SqlDbType.Bit).Value = activar;
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
                await cmd.ExecuteNonQueryAsync();
            }

            await AuditarAsync(cn, tx, actor, "UPDATE", id,
                $"Activo={(actual.Activo ? 1 : 0)}",
                $"Activo={(activar ? 1 : 0)}; {(activar ? "Medicamento reactivado" : "Medicamento desactivado")}: " +
                $"{actual.Codigo} - {actual.Nombre}");
            tx.Commit();
        }
        catch { tx.Rollback(); throw; }
    }
    private sealed record Datos(
        string Nombre, string Codigo, string? Descripcion, string? Presentacion,
        string? Via, byte? Frecuencia, string? Indicaciones, string? Restricciones,
        bool Receta, int StockMinimo, decimal Precio, bool Vendible, DateTime? Vence);

    private static string? Limpiar(string? v) =>
        string.IsNullOrWhiteSpace(v) ? null : v.Trim();
    private static Datos Normalizar(MedicamentoFormViewModel f, bool esAlta)
    {
        string nombre = Regex.Replace((f.Nombre ?? string.Empty).Trim(), @"\s+", " ");
        string codigo = (f.Codigo ?? string.Empty).Trim().ToUpperInvariant();
        string? descripcion = Limpiar(f.Descripcion);
        string? presentacion = Limpiar(f.Presentacion);
        string? via = Limpiar(f.ViaAdministracion);
        string? indicaciones = Limpiar(f.IndicacionesUso);
        string? restricciones = Limpiar(f.Restricciones);
        DateTime? vence = f.FechaVencimiento?.Date;

        if (nombre.Length is < 3 or > 200)
            throw new InvalidOperationException("El nombre debe tener entre 3 y 200 caracteres.");
        if (!ValidacionesCatalogo.RxNombre.IsMatch(nombre))
            throw new InvalidOperationException(ValidacionesCatalogo.MensajeNombre);
        if (!RxCodigo.IsMatch(codigo))
            throw new InvalidOperationException(
                "El código debe tener entre 3 y 50 caracteres (letras, números, punto, guion o guion bajo).");
        if (descripcion?.Length > 300)
            throw new InvalidOperationException("La descripción supera los 300 caracteres.");
        if (presentacion?.Length > 100)
            throw new InvalidOperationException("La presentación supera los 100 caracteres.");
        if (presentacion is not null && !ValidacionesCatalogo.RxPresentacion.IsMatch(presentacion))
            throw new InvalidOperationException("Presentación: " + ValidacionesCatalogo.MensajePresentacion);
        if (via?.Length > 30)
            throw new InvalidOperationException("La vía de administración supera los 30 caracteres.");
        if (via is not null && !ValidacionesCatalogo.RxSoloLetras.IsMatch(via))
            throw new InvalidOperationException("Vía de administración: " + ValidacionesCatalogo.MensajeSoloLetras);
        if (indicaciones?.Length > 500)
            throw new InvalidOperationException("Las indicaciones superan los 500 caracteres.");
        if (restricciones?.Length > 500)
            throw new InvalidOperationException("Las restricciones superan los 500 caracteres.");

        byte? frecuencia = null;
        if (f.FrecuenciaHoras is int horas)
        {
            if (horas is < 1 or > 168)
                throw new InvalidOperationException("La frecuencia debe estar entre 1 y 168 horas.");
            frecuencia = (byte)horas;
        }

        if (f.StockMinimo is < 0 or > 1_000_000)
            throw new InvalidOperationException("El stock mínimo debe estar entre 0 y 1 000 000.");

        if (f.PrecioVenta < 0 || f.PrecioVenta > 9_999_999_999_999.99m
            || decimal.Round(f.PrecioVenta, 2) != f.PrecioVenta)
            throw new InvalidOperationException("El precio debe ser positivo y tener hasta 2 decimales.");

        if (vence.HasValue && vence.Value > DateTime.Today.AddYears(30))
            throw new InvalidOperationException("La fecha de vencimiento no es razonable.");

        ValidacionesCatalogo.ExigirTexto(descripcion, "Descripción");
        ValidacionesCatalogo.ExigirTexto(indicaciones, "Indicaciones de uso");
        ValidacionesCatalogo.ExigirTexto(restricciones, "Restricciones");

        if (descripcion is null || presentacion is null || via is null || indicaciones is null || restricciones is null)
            throw new InvalidOperationException("Complete descripción, presentación, vía, indicaciones y restricciones.");
        if (f.Vendible && (f.RequiereReceta || !vence.HasValue))
            throw new InvalidOperationException("La venta requiere un medicamento sin receta y una fecha de vencimiento registrada.");
        if (esAlta && vence.HasValue && vence.Value < DateTime.Today)
            throw new InvalidOperationException("No se puede registrar un medicamento que ya está vencido.");
        if (f.Vendible && f.PrecioVenta <= 0)
            throw new InvalidOperationException("Un medicamento disponible para la venta debe tener un precio mayor a 0.");
        if (f.Vendible && vence.HasValue && vence.Value < DateTime.Today)
            throw new InvalidOperationException("No se puede ofrecer a la venta un medicamento vencido.");

        return new Datos(nombre, codigo, descripcion, presentacion, via, frecuencia,
            indicaciones, restricciones, f.RequiereReceta, f.StockMinimo,
            f.PrecioVenta, f.Vendible, vence);
    }
    private static async Task<Datos> ValidarContraCatalogoAsync(
        SqlConnection cn, SqlTransaction tx, int idExcluir, Datos d)
    {
        const string sqlDuplicado = @"
SELECT TOP (1) i.Codigo
FROM dbo.Medicamentos AS m
JOIN dbo.Inventario AS i ON i.InventarioId = m.InventarioId
WHERE m.MedicamentoId <> @Id
  AND i.Nombre_del_Producto COLLATE Latin1_General_CI_AI = @Nombre COLLATE Latin1_General_CI_AI
  AND ISNULL(m.Presentacion, N'') COLLATE Latin1_General_CI_AI = @Presentacion COLLATE Latin1_General_CI_AI;";
        using (var cmd = new SqlCommand(sqlDuplicado, cn, tx))
        {
            cmd.Parameters.Add("@Id", SqlDbType.Int).Value = idExcluir;
            cmd.Parameters.Add("@Nombre", SqlDbType.NVarChar, 200).Value = d.Nombre;
            cmd.Parameters.Add("@Presentacion", SqlDbType.NVarChar, 100).Value = d.Presentacion ?? string.Empty;
            if (await cmd.ExecuteScalarAsync() is string codigoExistente)
                throw new InvalidOperationException(
                    $"Ya existe un medicamento con el mismo nombre y presentación (código {codigoExistente}).");
        }

        if (d.Via is null) return d;

        const string sqlVia = @"
SELECT TOP (1) ViaAdministracion
FROM dbo.Medicamentos
WHERE ViaAdministracion COLLATE Latin1_General_CI_AI = @Via COLLATE Latin1_General_CI_AI
GROUP BY ViaAdministracion
ORDER BY COUNT(*) DESC, ViaAdministracion;";
        using (var cmd = new SqlCommand(sqlVia, cn, tx))
        {
            cmd.Parameters.Add("@Via", SqlDbType.NVarChar, 30).Value = d.Via;
            string via = await cmd.ExecuteScalarAsync() is string previa
                ? previa
                : ValidacionesCatalogo.PrimeraMayuscula(d.Via);
            return d with { Via = via };
        }
    }

    private static void AgregarInventario(SqlCommand cmd, Datos d)
    {
        cmd.Parameters.Add("@Nombre", SqlDbType.NVarChar, 200).Value = d.Nombre;
        cmd.Parameters.Add("@Codigo", SqlDbType.NVarChar, 50).Value = d.Codigo;
        cmd.Parameters.Add("@Descripcion", SqlDbType.NVarChar, 300).Value = (object?)d.Descripcion ?? DBNull.Value;
        cmd.Parameters.Add("@StockMinimo", SqlDbType.Int).Value = d.StockMinimo;
        var precio = cmd.Parameters.Add("@Precio", SqlDbType.Decimal);
        precio.Precision = 15;
        precio.Scale = 2;
        precio.Value = d.Precio;
        cmd.Parameters.Add("@Vendible", SqlDbType.Bit).Value = d.Vendible;
        cmd.Parameters.Add("@Vence", SqlDbType.Date).Value = (object?)d.Vence ?? DBNull.Value;
    }

    private static void AgregarMedicamento(SqlCommand cmd, Datos d)
    {
        cmd.Parameters.Add("@Presentacion", SqlDbType.NVarChar, 100).Value = (object?)d.Presentacion ?? DBNull.Value;
        cmd.Parameters.Add("@Via", SqlDbType.NVarChar, 30).Value = (object?)d.Via ?? DBNull.Value;
        cmd.Parameters.Add("@Indicaciones", SqlDbType.NVarChar, 500).Value = (object?)d.Indicaciones ?? DBNull.Value;
        cmd.Parameters.Add("@Restricciones", SqlDbType.NVarChar, 500).Value = (object?)d.Restricciones ?? DBNull.Value;
        cmd.Parameters.Add("@Frecuencia", SqlDbType.TinyInt).Value = (object?)d.Frecuencia ?? DBNull.Value;
        cmd.Parameters.Add("@Receta", SqlDbType.Bit).Value = d.Receta;
    }

    private static async Task<MedicamentoDetalle?> LeerDetalleAsync(
        SqlConnection cn, SqlTransaction? tx, int id, bool bloquear)
    {
        string hint = bloquear ? " WITH (UPDLOCK, HOLDLOCK)" : string.Empty;
        string sql = $@"
SELECT m.MedicamentoId, m.InventarioId, i.Codigo, i.Nombre_del_Producto, i.Descripcion,
       m.Presentacion, m.ViaAdministracion, m.FrecuenciaHoras, m.Indicaciones_Uso,
       m.Restricciones, m.Requiere_Receta, i.StockMinimo, i.PrecioVenta, i.Vendible,
       i.FechaVencimiento, m.Activo, i.Activo
FROM dbo.Medicamentos AS m{hint}
JOIN dbo.Inventario AS i{hint} ON i.InventarioId = m.InventarioId
WHERE m.MedicamentoId = @Id;";

        await using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
        await using var r = await cmd.ExecuteReaderAsync();
        if (!await r.ReadAsync()) return null;

        string? Texto(int i) => r.IsDBNull(i) ? null : r.GetString(i);

        var m = new MedicamentoDetalle
        {
            MedicamentoId = r.GetInt32(0),
            InventarioId = r.GetInt32(1),
            Codigo = r.GetString(2),
            Nombre = r.GetString(3),
            Descripcion = Texto(4),
            Presentacion = Texto(5),
            ViaAdministracion = Texto(6),
            FrecuenciaHoras = r.IsDBNull(7) ? null : (int)r.GetByte(7),
            IndicacionesUso = Texto(8),
            Restricciones = Texto(9),
            RequiereReceta = r.GetBoolean(10),
            StockMinimo = r.GetInt32(11),
            PrecioVenta = r.GetDecimal(12),
            Vendible = r.GetBoolean(13),
            FechaVencimiento = r.IsDBNull(14) ? null : r.GetDateTime(14),
            ActivoMedicamento = r.GetBoolean(15),
            ActivoInventario = r.GetBoolean(16)
        };
        m.Huella = CalcularHuella(m);
        return m;
    }

    private static string CalcularHuella(MedicamentoDetalle m)
    {
        string contenido = string.Join('\u001F',
            m.Codigo, m.Nombre, m.Descripcion ?? "", m.Presentacion ?? "",
            m.ViaAdministracion ?? "",
            m.FrecuenciaHoras?.ToString(CultureInfo.InvariantCulture) ?? "",
            m.IndicacionesUso ?? "", m.Restricciones ?? "",
            m.RequiereReceta ? "1" : "0",
            m.StockMinimo.ToString(CultureInfo.InvariantCulture),
            m.PrecioVenta.ToString("F2", CultureInfo.InvariantCulture),
            m.Vendible ? "1" : "0",
            m.FechaVencimiento?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) ?? "",
            m.ActivoMedicamento ? "1" : "0",
            m.ActivoInventario ? "1" : "0");
        return Convert.ToBase64String(SHA256.HashData(Encoding.UTF8.GetBytes(contenido)));
    }

    private static string Describir(Datos d, int inventarioId, bool activo) =>
        $"InventarioId={inventarioId}; Codigo={d.Codigo}; Nombre={d.Nombre}; Descripcion={d.Descripcion}; " +
        $"Presentacion={d.Presentacion}; Via={d.Via}; FrecuenciaHoras={d.Frecuencia}; " +
        $"Indicaciones={d.Indicaciones}; Restricciones={d.Restricciones}; " +
        $"RequiereReceta={(d.Receta ? 1 : 0)}; StockMinimo={d.StockMinimo}; " +
        $"PrecioVenta={d.Precio.ToString("F2", CultureInfo.InvariantCulture)}; Vendible={(d.Vendible ? 1 : 0)}; " +
        $"Vence={d.Vence?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture)}; Activo={(activo ? 1 : 0)}";

    private static string Describir(MedicamentoDetalle m) =>
        $"InventarioId={m.InventarioId}; Codigo={m.Codigo}; Nombre={m.Nombre}; Descripcion={m.Descripcion}; " +
        $"Presentacion={m.Presentacion}; Via={m.ViaAdministracion}; FrecuenciaHoras={m.FrecuenciaHoras}; " +
        $"Indicaciones={m.IndicacionesUso}; Restricciones={m.Restricciones}; " +
        $"RequiereReceta={(m.RequiereReceta ? 1 : 0)}; StockMinimo={m.StockMinimo}; " +
        $"PrecioVenta={m.PrecioVenta.ToString("F2", CultureInfo.InvariantCulture)}; Vendible={(m.Vendible ? 1 : 0)}; " +
        $"Vence={m.FechaVencimiento?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture)}; Activo={(m.Activo ? 1 : 0)}";

    private static async Task AuditarAsync(
        SqlConnection cn, SqlTransaction tx, int actor,
        string accion, int medicamentoId, string? anteriores, string nuevos)
    {
        const string sql = @"
INSERT INTO dbo.BitacoraAuditoria
    (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
VALUES (@Usuario, @Accion, N'Medicamentos', @Registro, @Anteriores, @Nuevos, N'MedicamentosController');";
        using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Usuario", SqlDbType.Int).Value = actor;
        cmd.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
        cmd.Parameters.Add("@Registro", SqlDbType.NVarChar, 100).Value = medicamentoId.ToString();
        cmd.Parameters.Add("@Anteriores", SqlDbType.NVarChar, -1).Value = (object?)anteriores ?? DBNull.Value;
        cmd.Parameters.Add("@Nuevos", SqlDbType.NVarChar, -1).Value = nuevos;
        await cmd.ExecuteNonQueryAsync();
    }
}