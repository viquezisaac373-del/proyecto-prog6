using ProyectoHospital.Models;
using Microsoft.Data.SqlClient;
using System.Data;
using ProyectoHospital.Models.ViewModels;

namespace ProyectoHospital.Repositories;

public class MedicacionRepository
{
    private readonly string _conexion;

    public MedicacionRepository(IConfiguration configuration)
    {
        _conexion = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException(
                "No se encontró la conexión HospitalDB.");
    }

    public async Task<List<MedicacionViewModel>> ListarAsync()
    {
        var lista = new List<MedicacionViewModel>();

        const string sql = @"
        SELECT md.MedicacionId,
               md.EnfermedadId,
               e.Nombre,
               md.MedicamentoId,
               i.Nombre_del_Producto,
               md.Dosis,
               md.Periodicidad,
               md.IntervaloHoras,
               md.Tiempo_medicacion
        FROM dbo.Medicacion md
        INNER JOIN dbo.Enfermedades e
            ON md.EnfermedadId = e.EnfermedadId
        INNER JOIN dbo.Medicamentos m
            ON md.MedicamentoId = m.MedicamentoId
        INNER JOIN dbo.Inventario i
            ON m.InventarioId = i.InventarioId
        ORDER BY e.Nombre, i.Nombre_del_Producto;";

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();

        await using var cmd = new SqlCommand(sql, cn);
        await using var reader = await cmd.ExecuteReaderAsync();

        while (await reader.ReadAsync())
        {
            lista.Add(new MedicacionViewModel
            {
                MedicacionId = reader.GetInt32(0),
                EnfermedadId = reader.GetInt32(1),
                Enfermedad = reader.GetString(2),
                MedicamentoId = reader.GetInt32(3),
                Medicamento = reader.GetString(4),
                Dosis = reader.IsDBNull(5) ? null : reader.GetString(5),
                Periodicidad = reader.IsDBNull(6) ? null : reader.GetString(6),
                IntervaloHoras = reader.IsDBNull(7) ? null : reader.GetByte(7),
                TiempoMedicacion = reader.IsDBNull(8) ? null : reader.GetString(8)
            });
        }

        return lista;
    }

    public async Task<List<(int Id, string Nombre)>> ListarEnfermedadesAsync()
    {
        var lista = new List<(int, string)>();

        const string sql = @"
            SELECT EnfermedadId, Nombre
            FROM dbo.Enfermedades
            WHERE Activa = 1
            ORDER BY Nombre;";

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();

        await using var cmd = new SqlCommand(sql, cn);
        await using var reader = await cmd.ExecuteReaderAsync();

        while (await reader.ReadAsync())
        {
            lista.Add((reader.GetInt32(0), reader.GetString(1)));
        }

        return lista;
    }

    public async Task<List<(int Id, string Nombre)>> ListarMedicamentosAsync()
    {
        var lista = new List<(int, string)>();

        const string sql = @"
            SELECT m.MedicamentoId, i.Nombre_del_Producto
            FROM dbo.Medicamentos m
            INNER JOIN dbo.Inventario i
                ON m.InventarioId = i.InventarioId
            WHERE m.Activo = 1
              AND i.Activo = 1
            ORDER BY i.Nombre_del_Producto;";

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();

        await using var cmd = new SqlCommand(sql, cn);
        await using var reader = await cmd.ExecuteReaderAsync();

        while (await reader.ReadAsync())
        {
            lista.Add((reader.GetInt32(0), reader.GetString(1)));
        }

        return lista;
    }

    public async Task CrearAsync(MedicacionFormViewModel form, int usuarioId)
    {
        const string sql = @"
            IF NOT EXISTS (
                SELECT 1
                FROM dbo.Enfermedades
                WHERE EnfermedadId = @EnfermedadId
                  AND Activa = 1
            )
                THROW 50001, 'La enfermedad no existe o está inactiva.', 1;

            IF NOT EXISTS (
                SELECT 1
                FROM dbo.Medicamentos m
                INNER JOIN dbo.Inventario i
                    ON m.InventarioId = i.InventarioId
                WHERE m.MedicamentoId = @MedicamentoId
                  AND m.Activo = 1
                  AND i.Activo = 1
            )
                THROW 50002, 'El medicamento no existe o está inactivo.', 1;

            IF EXISTS (
                SELECT 1
                FROM dbo.Medicacion
                WHERE EnfermedadId = @EnfermedadId
                  AND MedicamentoId = @MedicamentoId
            )
                THROW 50003, 'Este medicamento ya está asociado a esta enfermedad.', 1;

            DECLARE @Nueva TABLE (MedicacionId INT NOT NULL);

            INSERT INTO dbo.Medicacion
            (
                EnfermedadId,
                MedicamentoId,
                Dosis,
                Periodicidad,
                IntervaloHoras,
                Tiempo_medicacion
            )
            OUTPUT INSERTED.MedicacionId INTO @Nueva
            VALUES
            (
                @EnfermedadId,
                @MedicamentoId,
                @Dosis,
                @Periodicidad,
                @IntervaloHoras,
                @TiempoMedicacion
            );

            INSERT INTO dbo.BitacoraAuditoria
                (UsuarioId, Accion, Tabla_Modificada, RegistroId, VNuevos, Objeto)
            SELECT @UsuarioId, N'CREAR_MEDICACION', N'Medicacion',
                   CONVERT(NVARCHAR(100), MedicacionId),
                   CONCAT(N'EnfermedadId=', @EnfermedadId, N'; MedicamentoId=', @MedicamentoId),
                   N'MedicacionRepository.CrearAsync'
            FROM @Nueva;";

        await using var cn = new SqlConnection(_conexion);
        await cn.OpenAsync();

        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        await using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = usuarioId;

        cmd.Parameters.AddWithValue("@EnfermedadId", form.EnfermedadId!.Value);
        cmd.Parameters.AddWithValue("@MedicamentoId", form.MedicamentoId!.Value);

        cmd.Parameters.AddWithValue("@Dosis", (object?)form.Dosis ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@Periodicidad", (object?)form.Periodicidad ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@IntervaloHoras", (object?)form.IntervaloHoras ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@TiempoMedicacion", (object?)form.TiempoMedicacion ?? DBNull.Value);

        // Si el alta o la auditoría falla, la transacción no se confirma.
        await cmd.ExecuteNonQueryAsync();
        await tx.CommitAsync();
    }
}