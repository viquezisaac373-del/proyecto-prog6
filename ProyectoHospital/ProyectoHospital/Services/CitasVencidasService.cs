using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using System.Data;

namespace ProyectoHospital.Services
{
    public class CitasVencidasService : BackgroundService
    {
        private readonly string _connectionString;

        private readonly ILogger<CitasVencidasService> _logger;

        private static readonly TimeSpan Intervalo =
            TimeSpan.FromSeconds(15);

        public CitasVencidasService(
            IConfiguration configuration,
            ILogger<CitasVencidasService> logger)
        {
            _connectionString =
                configuration.GetConnectionString("HospitalDB")
                ?? throw new InvalidOperationException(
                    "No se configuró la conexión HospitalDB.");

            _logger = logger;
        }

        protected override async Task ExecuteAsync(
            CancellationToken stoppingToken)
        {
            _logger.LogInformation(
                "Servicio automático de citas vencidas iniciado.");

            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    await ActualizarCitasVencidasAsync(
                        stoppingToken);
                }
                catch (OperationCanceledException)
                    when (stoppingToken.IsCancellationRequested)
                {
                    break;
                }
                catch (Exception ex)
                {
                    var errorSql =
                        ex as SqlException
                        ?? ex.InnerException as SqlException;

                    _logger.LogError(
                        "No fue posible actualizar las citas vencidas. " +
                        "Tipo de error: {TipoError}. " +
                        "Número SQL: {NumeroSQL}.",
                        ex.GetType().Name,
                        errorSql?.Number);
                }

                try
                {
                    await Task.Delay(
                        Intervalo,
                        stoppingToken);
                }
                catch (OperationCanceledException)
                    when (stoppingToken.IsCancellationRequested)
                {
                    break;
                }
            }

            _logger.LogInformation(
                "Servicio automático de citas vencidas detenido.");
        }

        private async Task ActualizarCitasVencidasAsync(
            CancellationToken cancellationToken)
        {
            await using var conexion =
                new SqlConnection(_connectionString);

            await conexion.OpenAsync(cancellationToken);

            await using var comando =
                new SqlCommand(
                    "dbo.usp_ActualizarCitasVencidas",
                    conexion);

            comando.CommandType =
                CommandType.StoredProcedure;

            comando.CommandTimeout = 30;

            var resultado =
                await comando.ExecuteScalarAsync(
                    cancellationToken);

            int cantidad =
                resultado is null or DBNull
                    ? 0
                    : Convert.ToInt32(resultado);

            if (cantidad > 0)
            {
                _logger.LogInformation(
                    "Se marcaron {Cantidad} citas como NoAsistio.",
                    cantidad);
            }
        }
    }
}