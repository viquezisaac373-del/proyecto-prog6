using Microsoft.AspNetCore.Diagnostics;
using Microsoft.Data.SqlClient;
using System.Data;
using System.Security.Claims;

namespace ProyectoHospital.Services;

/// <summary>Registro independiente de la transacción de negocio. Una referencia por solicitud.</summary>
public sealed class RegistroIncidentesHttp(ILogger<RegistroIncidentesHttp> logger, IConfiguration configuration)
{
    public const string ClaveReferencia = "Hospinomenal.Incidente.Referencia";

    public async Task<string> RegistrarAsync(HttpContext context, string evento,
        Exception? exception = null, int? httpStatus = null)
    {
        if (context.Items.TryGetValue(ClaveReferencia, out var previa) && previa is string existente)
            return existente;
        string referencia = Guid.NewGuid().ToString("N");
        context.Items[ClaveReferencia] = referencia;
        var ruta = context.Features.Get<IExceptionHandlerFeature>()?.RouteValues ?? context.Request.RouteValues;
        string controlador = ruta.TryGetValue("controller", out var c) ? c?.ToString() ?? "Aplicacion" : "Aplicacion";
        string accion = ruta.TryGetValue("action", out var a) ? a?.ToString() ?? "Solicitud" : "Solicitud";
        // TryGetValue también cubre rutas que no corresponden a MVC.
        int? usuarioId = context.User.Identity?.IsAuthenticated == true &&
            int.TryParse(context.User.FindFirstValue(ClaimTypes.NameIdentifier), out int id) && id > 0 ? id : null;
        var errorSql = exception as SqlException;
        string tipo = exception?.GetType().Name ?? "Respuesta HTTP";
        logger.Log(exception is not null || httpStatus is >= 500 ? LogLevel.Error : LogLevel.Warning,
            "Incidente {Referencia}; evento {Evento}; usuario {UsuarioId}; tipo {Tipo}; HTTP {Http}; SQL {Numero}.",
            referencia, evento, usuarioId, tipo, httpStatus, errorSql?.Number);
        try
        {
            string cadena = configuration.GetConnectionString("HospitalDB")
                ?? throw new InvalidOperationException("Conexion no configurada.");
            var opciones = new SqlConnectionStringBuilder(cadena)
            {
                ConnectTimeout = 3, ConnectRetryCount = 0, Enlist = false
            };
            using var limite = new CancellationTokenSource(TimeSpan.FromSeconds(5));
            await using var conexion = new SqlConnection(opciones.ConnectionString);
            await conexion.OpenAsync(limite.Token);
            const string sql = """
                INSERT INTO dbo.BitacoraErrores
                    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje)
                VALUES (@UsuarioId, @Accion, @Objeto, @Numero, @Severidad, @Linea, @Mensaje);
                """;
            await using var comando = new SqlCommand(sql, conexion) { CommandTimeout = 3 };
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = (object?)usuarioId ?? DBNull.Value;
            comando.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = Recortar(evento, 100);
            comando.Parameters.Add("@Objeto", SqlDbType.NVarChar, 100).Value = Recortar($"{controlador}.{accion}", 100);
            comando.Parameters.Add("@Numero", SqlDbType.Int).Value = (object?)errorSql?.Number ?? (object?)httpStatus ?? DBNull.Value;
            comando.Parameters.Add("@Severidad", SqlDbType.Int).Value = errorSql is null ? DBNull.Value : (object)(int)errorSql.Class;
            comando.Parameters.Add("@Linea", SqlDbType.Int).Value = (object?)errorSql?.LineNumber ?? DBNull.Value;
            comando.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value =
                $"Referencia: {referencia}; Tipo: {tipo}; HTTP: {httpStatus?.ToString() ?? "no aplica"}.";
            await comando.ExecuteNonQueryAsync(limite.Token);
        }
        catch (Exception fallo)
        {
            // No revelar datos técnicos, ni depender de la BD para mostrar el error.
            logger.LogError("No fue posible persistir el incidente {Referencia}; tipo {Tipo}.", referencia, fallo.GetType().Name);
        }
        return referencia;
    }

    private static string Recortar(string valor, int maximo) =>
        valor.Length <= maximo ? valor : valor[..maximo];
}
