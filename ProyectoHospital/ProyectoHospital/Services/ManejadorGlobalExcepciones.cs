using Microsoft.AspNetCore.Diagnostics;

namespace ProyectoHospital.Services;

public sealed class ManejadorGlobalExcepciones(RegistroIncidentesHttp incidentes) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(
        HttpContext context, Exception exception, CancellationToken cancellationToken)
    {
        string referencia = await incidentes.RegistrarAsync(context, "EXCEPCION_NO_CONTROLADA", exception, 500);
        if (context.Response.HasStarted) return false;
        context.Response.StatusCode = StatusCodes.Status500InternalServerError;
        await RespuestaErrorHttp.EscribirAsync(context, referencia, cancellationToken);
        return true;
    }
}
