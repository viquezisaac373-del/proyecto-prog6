using Microsoft.AspNetCore.Diagnostics;
using Microsoft.Data.SqlClient;
using System.Data;
using System.Security.Claims;

namespace ProyectoHospital.Services;

/// <summary>Última barrera para excepciones HTTP no controladas.</summary>
public sealed class ManejadorGlobalExcepciones(
    ILogger<ManejadorGlobalExcepciones> logger,
    IConfiguration configuration) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(
        HttpContext context, Exception exception, CancellationToken cancellationToken)
    {
        if (context.Response.HasStarted)
            return false;

        string referencia = Guid.NewGuid().ToString("N");
        // El middleware limpia los valores de ruta actuales antes de llamar al handler.
        var ruta = context.Features.Get<IExceptionHandlerFeature>()?.RouteValues;
        string controlador = ruta?["controller"]?.ToString() ?? "Aplicacion";
        string accion = ruta?["action"]?.ToString() ?? "Solicitud";
        int? usuarioId = context.User.Identity?.IsAuthenticated == true &&
            int.TryParse(context.User.FindFirstValue(ClaimTypes.NameIdentifier), out int id)
            && id > 0 ? id : null;
        var errorSql = exception as SqlException;

        // No registrar cuerpos HTTP, parámetros, credenciales ni mensajes de excepción aquí.
        logger.LogError(
            "Incidente {Referencia}; usuario {UsuarioId}; objeto {Controlador}.{Accion}; tipo {Tipo}; SQL {Numero}.",
            referencia, usuarioId, controlador, accion, exception.GetType().Name, errorSql?.Number);

        try
        {
            string cadena = configuration.GetConnectionString("HospitalDB")
                ?? throw new InvalidOperationException("Conexion no configurada.");
            var opciones = new SqlConnectionStringBuilder(cadena)
            {
                ConnectTimeout = 3,
                ConnectRetryCount = 0,
                Enlist = false
            };
            using var limite = new CancellationTokenSource(TimeSpan.FromSeconds(5));
            await using var conexion = new SqlConnection(opciones.ConnectionString);
            await conexion.OpenAsync(limite.Token);
            const string sql = """
                INSERT INTO dbo.BitacoraErrores
                    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje)
                VALUES
                    (@UsuarioId, @Accion, @Objeto, @Numero, @Severidad, @Linea, @Mensaje);
                """;
            await using var comando = new SqlCommand(sql, conexion) { CommandTimeout = 3 };
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value =
                (object?)usuarioId ?? DBNull.Value;
            comando.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value =
                "EXCEPCION_NO_CONTROLADA";
            comando.Parameters.Add("@Objeto", SqlDbType.NVarChar, 100).Value =
                Recortar($"{controlador}.{accion}", 100);
            comando.Parameters.Add("@Numero", SqlDbType.Int).Value =
                (object?)errorSql?.Number ?? DBNull.Value;
            comando.Parameters.Add("@Severidad", SqlDbType.Int).Value =
                errorSql is null ? DBNull.Value : (object)(int)errorSql.Class;
            comando.Parameters.Add("@Linea", SqlDbType.Int).Value =
                (object?)errorSql?.LineNumber ?? DBNull.Value;
            comando.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value =
                $"Referencia: {referencia}; Tipo: {exception.GetType().Name}.";
            await comando.ExecuteNonQueryAsync(limite.Token);
        }
        catch (Exception falloBitacora)
        {
            // Si la BD no responde, conservar la referencia en el logger de la aplicación.
            logger.LogError(
                "No fue posible persistir el incidente {Referencia}; tipo {Tipo}.",
                referencia, falloBitacora.GetType().Name);
        }

        context.Response.StatusCode = StatusCodes.Status500InternalServerError;
        context.Response.Headers["Cache-Control"] = "no-store";
        bool esAjax = string.Equals(context.Request.Headers["X-Requested-With"].ToString(),
            "XMLHttpRequest", StringComparison.OrdinalIgnoreCase);
        bool aceptaJson = context.Request.Headers["Accept"].ToString()
            .Contains("json", StringComparison.OrdinalIgnoreCase);
        if (esAjax || aceptaJson)
        {
            await context.Response.WriteAsJsonAsync(new
            {
                exito = false,
                ok = false,
                error = "No fue posible completar la solicitud.",
                referencia
            }, cancellationToken);
            return true;
        }

        context.Response.ContentType = "text/html; charset=utf-8";
        // Respuesta independiente del layout, la sesión y la base de datos.
        // La referencia consiste exclusivamente en dígitos hexadecimales.
        string html = $$"""
            <!doctype html>
            <html lang="es">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width,initial-scale=1">
              <title>Hospinomenal | Incidente</title>
              <style>
                * { box-sizing: border-box; }
                body { margin:0; padding:24px; font:16px/1.6 Arial,sans-serif;
                       background:#f5f7fa; color:#243247; }
                main { max-width:620px; margin:10vh auto; padding:32px; background:white;
                       border:1px solid #dce2ea; border-radius:12px; }
                h1 { font-size:25px; line-height:1.3; }
                .marca { font-weight:bold; color:#51429b; }
                .ref { background:#f1f3f6; padding:12px; overflow-wrap:anywhere; }
                a { display:inline-block; padding:10px 18px; background:#51429b;
                    color:white; text-decoration:none; border-radius:6px; }
              </style>
            </head>
            <body><main>
              <p class="marca">Hospinomenal</p>
              <h1>No pudimos completar su solicitud</h1>
              <p>Ocurrió un inconveniente inesperado. Antes de repetir una operación,
                 verifique si fue registrada correctamente.</p>
              <p>Si el problema continúa, contacte al administrador.</p>
              <p class="ref">Referencia del incidente: {{referencia}}</p>
              <a href="/">Regresar al inicio</a>
            </main></body>
            </html>
            """;
        await context.Response.WriteAsync(html, cancellationToken);
        return true;
    }

    private static string Recortar(string valor, int maximo) =>
        valor.Length <= maximo ? valor : valor[..maximo];
}
