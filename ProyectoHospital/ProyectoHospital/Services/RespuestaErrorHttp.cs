namespace ProyectoHospital.Services;

/// <summary>Respuesta segura que no depende del layout, de la sesión ni de SQL.</summary>
public static class RespuestaErrorHttp
{
    public static bool EsJson(HttpContext context) =>
        string.Equals(context.Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest", StringComparison.OrdinalIgnoreCase) ||
        context.Request.Headers["Accept"].ToString().Contains("json", StringComparison.OrdinalIgnoreCase);

    public static bool EsNavegador(HttpContext context) =>
        !EsJson(context) && context.Request.Headers["Accept"].ToString().Contains("text/html", StringComparison.OrdinalIgnoreCase);

    public static async Task EscribirAsync(HttpContext context, string referencia, CancellationToken token)
    {
        int codigo = context.Response.StatusCode;
        var (titulo, mensaje) = codigo switch
        {
            400 => ("Solicitud incorrecta", "Revise la información y vuelva a intentarlo."),
            401 => ("Inicio de sesión requerido", "Inicie sesión para continuar."),
            403 => ("Acceso denegado", "No tiene permisos para realizar esta operación."),
            404 => ("Recurso no encontrado", "La página o el registro solicitado no está disponible."),
            405 => ("Operación no permitida", "Utilice las opciones del sistema para continuar."),
            409 => ("Operación no disponible", "El estado del registro no permite completar esta operación."),
            >= 500 => ("No pudimos completar su solicitud", "Ocurrió un inconveniente. Antes de repetir una operación, verifique si fue registrada correctamente."),
            _ => ("No pudimos completar su solicitud", "Revise la solicitud o contacte al administrador.")
        };
        context.Response.Headers["Cache-Control"] = "no-store";
        context.Response.Headers["X-Incident-Reference"] = referencia;
        if (HttpMethods.IsHead(context.Request.Method)) return;
        if (EsJson(context))
        {
            await context.Response.WriteAsJsonAsync(new { exito = false, ok = false, error = mensaje, referencia, status = codigo }, token);
            return;
        }
        context.Response.ContentType = "text/html; charset=utf-8";
        string html = $$"""
            <!doctype html>
            <html lang="es"><head><meta charset="utf-8">
            <meta name="viewport" content="width=device-width,initial-scale=1">
            <title>Hospinomenal | {{titulo}}</title>
            <style>
            *{box-sizing:border-box}body{margin:0;padding:24px;background:#f1f7f7;color:#243247;font:16px/1.6 Arial,sans-serif}
            main{max-width:620px;margin:10vh auto;padding:32px;background:#fff;border:1px solid #dce2ea;border-radius:12px}
            h1{font-size:25px;line-height:1.3}.marca{font-weight:bold;color:#51429b}.ref{background:#f1f3f6;padding:12px;overflow-wrap:anywhere}
            a{display:inline-block;padding:10px 18px;background:#51429b;color:white;text-decoration:none;border-radius:6px}
            </style></head><body><main>
            <p class="marca">Hospinomenal</p><h1>{{titulo}}</h1><p>{{mensaje}}</p>
            <p>Si el problema continúa, contacte al administrador.</p>
            <p class="ref">Referencia del incidente: {{referencia}}</p>
            <a href="/">Regresar al inicio</a>
            </main></body></html>
            """;
        await context.Response.WriteAsync(html, token);
    }
}
