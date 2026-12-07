using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;

namespace ProyectoHospital.Services;

/// <summary>Normaliza los errores de texto MVC al navegar; conserva JSON y archivos.</summary>
public sealed class FiltroErroresNavegador : IAlwaysRunResultFilter
{
    public void OnResultExecuting(ResultExecutingContext context)
    {
        if (!RespuestaErrorHttp.EsNavegador(context.HttpContext)) return;
        if (context.Result is ObjectResult { Value: string, StatusCode: >= 400 and <= 599 } objeto)
            context.Result = new StatusCodeResult(objeto.StatusCode!.Value);
        else if (context.Result is ContentResult { StatusCode: >= 400 and <= 599 } contenido &&
                 (string.IsNullOrEmpty(contenido.ContentType) || contenido.ContentType.StartsWith("text/plain", StringComparison.OrdinalIgnoreCase)))
            context.Result = new StatusCodeResult(contenido.StatusCode!.Value);
    }
    public void OnResultExecuted(ResultExecutedContext context) { }
}
