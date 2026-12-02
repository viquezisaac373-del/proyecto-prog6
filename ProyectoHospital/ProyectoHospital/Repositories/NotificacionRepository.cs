using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;
using System.Data;

namespace ProyectoHospital.Repositories
{
    public class NotificacionRepository
    {
        private readonly string _connectionString;

        public NotificacionRepository(IConfiguration configuration)
        {
            _connectionString =
                configuration.GetConnectionString("HospitalDB")
                ?? throw new InvalidOperationException(
                    "No se configuró la conexión HospitalDB.");
        }

        public async Task<int> ContarNuevasAsync(int usuarioId)
        {
            const string sql = @"
                SELECT COUNT(*) FROM dbo.BitacoraNotificaciones
                WHERE UsuarioDestinoId = @UsuarioId AND FechaLectura IS NULL;";

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;

            return Convert.ToInt32(await comando.ExecuteScalarAsync());
        }

        public async Task<(List<NotificacionUsuario> Notificaciones, int Total)> ListarAsync(
            int usuarioId, bool soloNuevas, int pagina, int tamanoPagina)
        {
            const string sql = @"
                SELECT b.NotificacionId,
                       b.FechaHora,
                       b.Mensaje,
                       CASE WHEN p.PacienteId IS NULL THEN NULL
                            ELSE CONCAT(p.Nombre, N' ', p.Apellidos) END AS Paciente,
                       b.CitaId,
                       b.FechaLectura,
                       COUNT(*) OVER () AS TotalRegistros
                FROM dbo.BitacoraNotificaciones b
                LEFT JOIN dbo.Pacientes p ON p.PacienteId = b.PacienteId
                WHERE b.UsuarioDestinoId = @UsuarioId
                  AND (@SoloNuevas = 0 OR b.FechaLectura IS NULL)
                ORDER BY b.FechaHora DESC, b.NotificacionId DESC
                OFFSET @Saltar ROWS FETCH NEXT @Tamano ROWS ONLY;";

            var lista = new List<NotificacionUsuario>();
            int total = 0;

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;
            comando.Parameters.Add("@SoloNuevas", SqlDbType.Bit).Value = soloNuevas;
            comando.Parameters.Add("@Saltar", SqlDbType.Int).Value = (pagina - 1) * tamanoPagina;
            comando.Parameters.Add("@Tamano", SqlDbType.Int).Value = tamanoPagina;

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
            {
                total = lector.GetInt32(6);
                lista.Add(new NotificacionUsuario
                {
                    NotificacionId = lector.GetInt64(0),
                    FechaHora = lector.GetDateTime(1),
                    Mensaje = lector.GetString(2),
                    Paciente = lector.IsDBNull(3) ? null : lector.GetString(3),
                    CitaId = lector.IsDBNull(4) ? null : lector.GetInt32(4),
                    FechaLectura = lector.IsDBNull(5) ? null : lector.GetDateTime(5)
                });
            }

            return (lista, total);
        }

        public async Task MarcarVistaAsync(long notificacionId, int usuarioId)
        {
            const string sql = @"
                UPDATE dbo.BitacoraNotificaciones
                SET FechaLectura = SYSDATETIME()
                WHERE NotificacionId = @NotificacionId
                  AND UsuarioDestinoId = @UsuarioId
                  AND FechaLectura IS NULL;";

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@NotificacionId", SqlDbType.BigInt).Value = notificacionId;
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;

            await comando.ExecuteNonQueryAsync();
        }

        public async Task<int> MarcarTodasAsync(int usuarioId)
        {
            const string sql = @"
                UPDATE dbo.BitacoraNotificaciones
                SET FechaLectura = SYSDATETIME()
                WHERE UsuarioDestinoId = @UsuarioId
                  AND FechaLectura IS NULL;";

            await using var conexion = new SqlConnection(_connectionString);
            await conexion.OpenAsync();

            await using var comando = new SqlCommand(sql, conexion);
            comando.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;

            return await comando.ExecuteNonQueryAsync();
        }
    }
}
