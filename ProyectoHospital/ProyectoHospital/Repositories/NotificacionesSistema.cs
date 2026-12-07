using Microsoft.Data.SqlClient;
using System.Data;

namespace ProyectoHospital.Repositories
{
    public enum EventoCita
    {
        InicioAtencion,
        InformacionClinica,
        FinAtencion,
        NoAsistioLlegadaTarde,
        NoAsistioAutomatico
    }

    public static class NotificacionesSistema
    {
        private sealed record DatosCita(
            int CitaId, int PacienteId, string Paciente,
            int EmpleadoId, string Medico, DateTime FechaHora, int? UsuarioRegistroId);

        public static async Task<int> NotificarCitaAsync(
            SqlConnection conexion, SqlTransaction? transaccion,
            int citaId, EventoCita evento, int? actorId)
        {
            var cita = await ObtenerCitaAsync(conexion, transaccion, citaId);

            if (cita is null)
                return 0;

            string cuando = $"{cita.FechaHora:dd/MM/yyyy} a las {cita.FechaHora:HH:mm}";
            var medicos = await UsuariosDeMedicoAsync(conexion, transaccion, cita.EmpleadoId);
            var clientes = await UsuariosDeClientesAsync(conexion, transaccion, cita.PacienteId);
            var registrante = cita.UsuarioRegistroId.HasValue
                ? new[] { cita.UsuarioRegistroId.Value }
                : Array.Empty<int>();
            var actor = actorId.HasValue ? new[] { actorId.Value } : Array.Empty<int>();

            var destinatarios = new Dictionary<int, string>();

            void Agregar(IEnumerable<int> usuarios, string mensaje)
            {
                foreach (int usuario in usuarios)
                    destinatarios.TryAdd(usuario, mensaje);
            }

            switch (evento)
            {
                case EventoCita.InicioAtencion:
                    Agregar(actor,
                        $"Atención iniciada: cita #{cita.CitaId} de {cita.Paciente}.");
                    Agregar(medicos,
                        $"Se inició la atención de la cita #{cita.CitaId} de {cita.Paciente}.");
                    Agregar(registrante,
                        $"{cita.Paciente} pasó a consulta con {cita.Medico} (cita #{cita.CitaId}).");
                    break;

                case EventoCita.InformacionClinica:
                    Agregar(actor.Where(medicos.Contains),
                        $"Diagnóstico y resultados guardados correctamente: cita #{cita.CitaId} de {cita.Paciente}.");
                    Agregar(medicos,
                        $"Se guardaron el diagnóstico y los resultados de la cita #{cita.CitaId} de {cita.Paciente}.");
                    Agregar(clientes,
                        $"Se registraron el diagnóstico y los resultados de la consulta de {cita.Paciente} del {cuando}.");
                    break;

                case EventoCita.FinAtencion:
                    Agregar(actor,
                        $"Atención finalizada: cita #{cita.CitaId} de {cita.Paciente}.");
                    Agregar(medicos,
                        $"Se finalizó la atención de la cita #{cita.CitaId} de {cita.Paciente}.");
                    Agregar(registrante,
                        $"La cita #{cita.CitaId} que usted registró para {cita.Paciente} finalizó.");
                    break;

                case EventoCita.NoAsistioLlegadaTarde:
                    Agregar(actor,
                        $"Inasistencia registrada: la cita #{cita.CitaId} de {cita.Paciente} del {cuando} se marcó como no asistida por llegada tardía.");
                    Agregar(medicos,
                        $"La cita #{cita.CitaId} de {cita.Paciente} del {cuando} se marcó como no asistida por llegada tardía.");
                    Agregar(registrante,
                        $"La cita #{cita.CitaId} que usted registró para {cita.Paciente} se marcó como no asistida por llegada tardía.");
                    Agregar(clientes,
                        $"La cita de {cita.Paciente} con {cita.Medico} del {cuando} se marcó como no asistida por llegada tardía.");
                    break;

                case EventoCita.NoAsistioAutomatico:
                    Agregar(medicos,
                        $"La cita #{cita.CitaId} de {cita.Paciente} del {cuando} se marcó como no asistida porque el paciente no se presentó.");
                    Agregar(registrante,
                        $"La cita #{cita.CitaId} que usted registró para {cita.Paciente} se marcó como no asistida porque el paciente no se presentó.");
                    Agregar(clientes,
                        $"La cita de {cita.Paciente} con {cita.Medico} del {cuando} se marcó como no asistida porque el paciente no se presentó.");
                    break;
            }

            return await InsertarAsync(conexion, transaccion, cita.PacienteId, cita.CitaId, destinatarios);
        }

        public static async Task<int> InsertarAsync(
            SqlConnection conexion, SqlTransaction? transaccion,
            int? pacienteId, int? citaId, IReadOnlyDictionary<int, string> destinatarios)
        {
            const string sql = @"
                INSERT INTO dbo.BitacoraNotificaciones
                    (PacienteId, CitaId, Mensaje, EstadoEnvio, UsuarioDestinoId)
                SELECT @PacienteId, @CitaId, @Mensaje, N'Pendiente', u.UsuarioId
                FROM dbo.Usuarios u
                WHERE u.UsuarioId = @UsuarioDestinoId AND u.Activo = 1;";

            int total = 0;

            foreach (var (usuario, mensaje) in destinatarios)
            {
                await using var comando = new SqlCommand(sql, conexion, transaccion);
                comando.Parameters.Add("@PacienteId", SqlDbType.Int).Value = (object?)pacienteId ?? DBNull.Value;
                comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = (object?)citaId ?? DBNull.Value;
                comando.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value =
                    mensaje.Length <= 2000 ? mensaje : mensaje[..2000];
                comando.Parameters.Add("@UsuarioDestinoId", SqlDbType.Int).Value = usuario;
                total += await comando.ExecuteNonQueryAsync();
            }

            return total;
        }

        public static async Task<List<int>> UsuariosDeMedicoAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int empleadoId)
        {
            const string sql = @"
                SELECT UsuarioId FROM dbo.Usuarios
                WHERE EmpleadoId = @Id AND Activo = 1;";

            return await ListarIdsAsync(conexion, transaccion, sql, empleadoId);
        }

        public static async Task<List<int>> UsuariosDeClientesAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int pacienteId)
        {
            const string sql = @"
                IF OBJECT_ID(N'dbo.UsuarioCliente', N'U') IS NOT NULL
                    EXEC sys.sp_executesql N'
                        SELECT DISTINCT uc.UsuarioId
                        FROM dbo.ClientePaciente cp
                        JOIN dbo.UsuarioCliente uc ON uc.ClienteId = cp.ClienteId
                        JOIN dbo.Usuarios u ON u.UsuarioId = uc.UsuarioId AND u.Activo = 1
                        WHERE cp.PacienteId = @Id;',
                        N'@Id INT', @Id = @Id;";

            return await ListarIdsAsync(conexion, transaccion, sql, pacienteId);
        }

        public static async Task<List<int>> UsuariosDeClienteDeVentaAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int ventaId)
        {
            const string sql = @"
                IF OBJECT_ID(N'dbo.UsuarioCliente', N'U') IS NOT NULL
                    EXEC sys.sp_executesql N'
                        SELECT DISTINCT uc.UsuarioId
                        FROM dbo.DetalleVentasClientes d
                        JOIN dbo.UsuarioCliente uc ON uc.ClienteId = d.ClienteId
                        JOIN dbo.Usuarios u ON u.UsuarioId = uc.UsuarioId AND u.Activo = 1
                        WHERE d.VentaId = @Id;',
                        N'@Id INT', @Id = @Id;";

            return await ListarIdsAsync(conexion, transaccion, sql, ventaId);
        }

        public static async Task<string> NombrePacienteAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int pacienteId)
        {
            const string sql = @"
                SELECT CONCAT(Nombre, N' ', Apellidos) FROM dbo.Pacientes
                WHERE PacienteId = @Id;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Id", SqlDbType.Int).Value = pacienteId;
            return await comando.ExecuteScalarAsync() as string ?? $"el paciente #{pacienteId}";
        }

        public static async Task<string> NombreEmpleadoAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int empleadoId)
        {
            const string sql = @"
                SELECT CONCAT(Nombre, N' ', Apellidos) FROM dbo.Empleados
                WHERE EmpleadoId = @Id;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Id", SqlDbType.Int).Value = empleadoId;
            return await comando.ExecuteScalarAsync() as string ?? $"el médico #{empleadoId}";
        }

        public static string NombreDia(int diaSemana) => diaSemana switch
        {
            1 => "lunes", 2 => "martes", 3 => "miércoles", 4 => "jueves",
            5 => "viernes", 6 => "sábado", 7 => "domingo", _ => "día desconocido"
        };

        private static async Task<DatosCita?> ObtenerCitaAsync(
            SqlConnection conexion, SqlTransaction? transaccion, int citaId)
        {
            const string sql = @"
                SELECT c.CitaId, c.PacienteId, CONCAT(p.Nombre, N' ', p.Apellidos),
                       c.EmpleadoId, CONCAT(e.Nombre, N' ', e.Apellidos),
                       c.Fecha_Hora, c.UsuarioRegistroId
                FROM dbo.Citas c
                JOIN dbo.Pacientes p ON p.PacienteId = c.PacienteId
                JOIN dbo.Empleados e ON e.EmpleadoId = c.EmpleadoId
                WHERE c.CitaId = @CitaId;";

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@CitaId", SqlDbType.Int).Value = citaId;

            await using var lector = await comando.ExecuteReaderAsync();

            if (!await lector.ReadAsync())
                return null;

            return new DatosCita(
                lector.GetInt32(0), lector.GetInt32(1), lector.GetString(2),
                lector.GetInt32(3), lector.GetString(4), lector.GetDateTime(5),
                lector.IsDBNull(6) ? null : lector.GetInt32(6));
        }

        private static async Task<List<int>> ListarIdsAsync(
            SqlConnection conexion, SqlTransaction? transaccion, string sql, int id)
        {
            var ids = new List<int>();

            await using var comando = new SqlCommand(sql, conexion, transaccion);
            comando.Parameters.Add("@Id", SqlDbType.Int).Value = id;

            await using var lector = await comando.ExecuteReaderAsync();

            while (await lector.ReadAsync())
                ids.Add(lector.GetInt32(0));

            return ids;
        }
    }
}
