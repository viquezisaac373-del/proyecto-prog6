using System.Data;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;

namespace ProyectoHospital.Repositories;

/// <summary>
/// HU33: ventas internas. Los precios se fijan al crear el pedido.
/// La facturación y las salidas se delegan al SP transaccional existente
/// dbo.usp_EmitirFactura. No se procesa dinero ni se emiten facturas electrónicas.
/// </summary>
public sealed class VentaRepository
{
    private readonly string _cadena;

    public VentaRepository(IConfiguration configuration)
    {
        _cadena = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException("Falta configurar HospitalDB.");
    }

    public async Task<List<VentaResumen>> ListarAsync()
    {
        const string sql = @"
SELECT TOP (100) v.VentaId, v.Fecha_Venta, v.Estado, v.NumeroFactura,
       COALESCE(d.NombreFacturacion, N'Sin cliente vinculado'),
       CASE WHEN v.EmpleadoId IS NULL THEN N'Portal de clientes'
            ELSE CONCAT(e.Nombre, N' ', e.Apellidos) END
FROM dbo.Ventas v
LEFT JOIN dbo.Empleados e ON e.EmpleadoId = v.EmpleadoId
LEFT JOIN dbo.DetalleVentasClientes d ON d.VentaId = v.VentaId
ORDER BY v.Fecha_Venta DESC, v.VentaId DESC;";
        var lista = new List<VentaResumen>();
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        await using var rd = await cmd.ExecuteReaderAsync();
        while (await rd.ReadAsync())
            lista.Add(new VentaResumen
            {
                VentaId = rd.GetInt32(0),
                Fecha = rd.GetDateTime(1),
                Estado = rd.GetString(2),
                FacturaInterna = rd.IsDBNull(3) ? null : rd.GetString(3),
                Cliente = rd.GetString(4),
                Empleado = rd.GetString(5)
            });
        return lista;
    }

    public async Task<List<OpcionVenta>> ClientesAsync()
    {
        const string sql = @"
SELECT ClienteId, CONCAT(Nombre, N' ', Apellidos, N' (', NumeroIdentificacion, N')')
FROM dbo.Clientes
WHERE Activo = 1
ORDER BY Nombre, Apellidos, ClienteId;";
        return await OpcionesAsync(sql);
    }

    public async Task<List<OpcionVenta>> EmpleadosAsync()
    {
        const string sql = @"
SELECT EmpleadoId, CONCAT(Nombre, N' ', Apellidos, N' (#', EmpleadoId, N')')
FROM dbo.Empleados
WHERE Activo = 1
ORDER BY Nombre, Apellidos, EmpleadoId;";
        return await OpcionesAsync(sql);
    }

    private async Task<List<OpcionVenta>> OpcionesAsync(string sql)
    {
        var lista = new List<OpcionVenta>();
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        await using var rd = await cmd.ExecuteReaderAsync();
        while (await rd.ReadAsync())
            lista.Add(new OpcionVenta { Id = rd.GetInt32(0), Etiqueta = rd.GetString(1) });
        return lista;
    }

    public async Task<int?> EmpleadoDeUsuarioAsync(int usuarioId)
    {
        const string sql = @"
SELECT EmpleadoId FROM dbo.Usuarios WHERE UsuarioId=@Id AND Activo=1;";
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.Add("@Id", SqlDbType.Int).Value = usuarioId;
        object? valor = await cmd.ExecuteScalarAsync();
        return valor is null or DBNull ? null : Convert.ToInt32(valor);
    }

    public async Task<List<ProductoVentaOpcion>> ProductosAsync()
    {
        const string sql = @"
SELECT i.InventarioId, i.Codigo, i.Nombre_del_Producto, i.PrecioVenta, s.StockActual
FROM dbo.Inventario i
JOIN dbo.vw_StockInventario s ON s.InventarioId = i.InventarioId
WHERE i.Activo = 1 AND i.Vendible = 1 AND i.PrecioVenta > 0
  AND (i.FechaVencimiento IS NULL OR i.FechaVencimiento >= CONVERT(date,SYSDATETIME()))
  AND NOT EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND (med.Requiere_Receta=1 OR med.Activo=0 OR i.FechaVencimiento IS NULL))
AND (COALESCE(i.Categoria,N'')<>N'Medicamentos' OR EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND med.Activo=1))
  AND s.StockActual > 0
ORDER BY i.Nombre_del_Producto, i.InventarioId;";
        var lista = new List<ProductoVentaOpcion>();
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(sql, cn);
        await using var rd = await cmd.ExecuteReaderAsync();
        while (await rd.ReadAsync())
            lista.Add(new ProductoVentaOpcion
            {
                InventarioId = rd.GetInt32(0),
                Codigo = rd.GetString(1),
                Nombre = rd.GetString(2),
                Precio = rd.GetDecimal(3),
                Stock = Convert.ToInt64(rd.GetValue(4))
            });
        return lista;
    }

    // Administración del catálogo vendible. No altera existencias ni crea movimientos.
    public async Task<List<ProductoVentaConfiguracion>> ListarConfiguracionProductosAsync()
    {
        const string sql = @"
SELECT i.InventarioId, i.Codigo, i.Nombre_del_Producto, i.Activo,
       i.Vendible, i.PrecioVenta, COALESCE(s.StockActual, 0)
FROM dbo.Inventario AS i
LEFT JOIN dbo.vw_StockInventario AS s ON s.InventarioId = i.InventarioId
ORDER BY i.Nombre_del_Producto, i.InventarioId;";
        var lista = new List<ProductoVentaConfiguracion>();
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var cmd = new SqlCommand(sql, cn);
        using var rd = await cmd.ExecuteReaderAsync();
        while (await rd.ReadAsync())
        {
            lista.Add(new ProductoVentaConfiguracion
            {
                InventarioId = rd.GetInt32(0),
                Codigo = rd.GetString(1),
                Nombre = rd.GetString(2),
                Activo = rd.GetBoolean(3),
                Vendible = rd.GetBoolean(4),
                PrecioVenta = rd.GetDecimal(5),
                StockActual = Convert.ToInt64(rd.GetValue(6))
            });
        }
        return lista;
    }

    public async Task ConfigurarProductoAsync(ConfigurarProductoVentaViewModel form, int actorId)
    {
        if (form.InventarioId <= 0 || actorId <= 0 ||
            form.PrecioVenta < 0m || form.PrecioVenta > 9999999999999.99m ||
            decimal.Round(form.PrecioVenta, 2) != form.PrecioVenta)
            throw new InvalidOperationException("Indique un producto y un precio válidos (máximo dos decimales).");
        if (form.Vendible && form.PrecioVenta <= 0m)
            throw new InvalidOperationException("Un artículo vendible requiere precio de venta mayor que cero.");

        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            await ExigirExistenciaAsync(cn, tx,
                @"SELECT COUNT(1) FROM dbo.Usuarios WITH (UPDLOCK, HOLDLOCK)
                  WHERE UsuarioId=@Id AND Activo=1;",
                actorId, "La sesión del administrador ya no está activa.");

            if (form.Vendible)
                await ExigirExistenciaAsync(cn, tx, @"SELECT COUNT(1) FROM dbo.Inventario i WITH (UPDLOCK,HOLDLOCK)
                    WHERE i.InventarioId=@Id AND i.Activo=1
                    AND (i.FechaVencimiento IS NULL OR i.FechaVencimiento>=CONVERT(date,SYSDATETIME()))
                    AND NOT EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND (med.Requiere_Receta=1 OR med.Activo=0 OR i.FechaVencimiento IS NULL))
AND (COALESCE(i.Categoria,N'')<>N'Medicamentos' OR EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND med.Activo=1))", form.InventarioId, "El producto no cumple las condiciones de venta: revise vencimiento, receta y registro clínico.");

            const string sql = @"
UPDATE dbo.Inventario
SET Vendible=@Vendible, PrecioVenta=@Precio
WHERE InventarioId=@Id AND Activo=1;
SELECT @@ROWCOUNT;";
            using (var cmd = new SqlCommand(sql, cn, tx))
            {
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = form.InventarioId;
                cmd.Parameters.Add("@Vendible", SqlDbType.Bit).Value = form.Vendible;
                var precio = cmd.Parameters.Add("@Precio", SqlDbType.Decimal);
                precio.Precision = 15;
                precio.Scale = 2;
                precio.Value = form.PrecioVenta;
                if (Convert.ToInt32(await cmd.ExecuteScalarAsync()) != 1)
                    throw new InvalidOperationException("El producto no existe o está inactivo.");
            }

            await AuditarAsync(cn, tx, actorId, form.InventarioId, "UPDATE",
                $"Inventario #{form.InventarioId}: Vendible={form.Vendible}; PrecioVenta={form.PrecioVenta:0.00}.",
                "Inventario");
            tx.Commit();
        }
        catch
        {
            tx.Rollback();
            throw;
        }
    }

    public async Task<int> CrearAsync(VentaNuevaViewModel form, int actorId, bool esAdministrador)
    {
        if (form.ClienteId <= 0 || form.EmpleadoId <= 0 ||
            form.DescuentoPct is < 0m or > 100m ||
            form.ImpuestoPct is < 0m or > 100m)
            throw new InvalidOperationException("Seleccione cliente y empleado y utilice porcentajes entre 0 y 100.");

        if (decimal.Round(form.DescuentoPct, 2) != form.DescuentoPct ||
            decimal.Round(form.ImpuestoPct, 2) != form.ImpuestoPct)
            throw new InvalidOperationException("Los porcentajes admiten como máximo dos decimales.");

        if (form.Lineas is null || form.Lineas.Count == 0 || form.Lineas.Count > 10)
            throw new InvalidOperationException("El pedido debe incluir entre 1 y 10 líneas.");

        var elegidas = form.Lineas.Where(x => x.InventarioId > 0).ToList();
        if (elegidas.Count == 0 ||
            elegidas.Any(x => x.Cantidad is < 1 or > 10000) ||
            elegidas.Select(x => x.InventarioId).Distinct().Count() != elegidas.Count ||
            form.Lineas.Any(x => x.InventarioId < 0 || (x.InventarioId == 0 && x.Cantidad != 1)))
            throw new InvalidOperationException("Seleccione productos distintos y cantidades válidas.");

        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            await ExigirExistenciaAsync(cn, tx,
                @"SELECT COUNT(1) FROM dbo.Usuarios WITH (UPDLOCK, HOLDLOCK)
                  WHERE UsuarioId=@Id AND Activo=1;", actorId, "La sesión del operador ya no está activa.");
            if (!esAdministrador)
            {
                const string sqlActorEmpleado = @"
SELECT EmpleadoId FROM dbo.Usuarios WITH (UPDLOCK, HOLDLOCK)
WHERE UsuarioId=@Id AND Activo=1;";
                using var cmdActor = new SqlCommand(sqlActorEmpleado, cn, tx);
                cmdActor.Parameters.Add("@Id", SqlDbType.Int).Value = actorId;
                object? vinculo = await cmdActor.ExecuteScalarAsync();
                if (vinculo is null or DBNull || Convert.ToInt32(vinculo) != form.EmpleadoId)
                    throw new InvalidOperationException(
                        "Solo puede registrar ventas asociadas a su propio empleado activo.");
            }
            await ExigirExistenciaAsync(cn, tx,
                @"SELECT COUNT(1) FROM dbo.Empleados WITH (UPDLOCK, HOLDLOCK)
                  WHERE EmpleadoId=@Id AND Activo=1;", form.EmpleadoId, "Seleccione un empleado activo.");

            const string buscarCliente = @"
SELECT Nombre, Apellidos, NumeroIdentificacion
FROM dbo.Clientes WITH (UPDLOCK, HOLDLOCK)
WHERE ClienteId=@Id AND Activo=1;";
            string clienteNombre, identificacion;
            using (var cmd = new SqlCommand(buscarCliente, cn, tx))
            {
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = form.ClienteId;
                using var rd = await cmd.ExecuteReaderAsync();
                if (!await rd.ReadAsync())
                    throw new InvalidOperationException("El cliente no existe o está inactivo.");
                clienteNombre = rd.GetString(0) + " " + rd.GetString(1);
                identificacion = rd.GetString(2);
            }

            // Confirmar precios de la BD: nunca confiar en precios enviados por la pantalla.
            var precios = new Dictionary<int, decimal>();
            foreach (var item in elegidas.OrderBy(x => x.InventarioId))
            {
                const string sqlProducto = @"
SELECT i.PrecioVenta, s.StockActual
FROM dbo.Inventario i WITH (UPDLOCK, HOLDLOCK)
JOIN dbo.vw_StockInventario s ON s.InventarioId=i.InventarioId
WHERE i.InventarioId=@Id AND i.Activo=1 AND i.Vendible=1
  AND i.PrecioVenta>0
  AND NOT EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND (med.Requiere_Receta=1 OR med.Activo=0 OR i.FechaVencimiento IS NULL))
AND (COALESCE(i.Categoria,N'')<>N'Medicamentos' OR EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND med.Activo=1))
  AND (i.FechaVencimiento IS NULL OR i.FechaVencimiento>=CONVERT(date,SYSDATETIME()));";
                using var cmd = new SqlCommand(sqlProducto, cn, tx);
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = item.InventarioId;
                using var rd = await cmd.ExecuteReaderAsync();
                if (!await rd.ReadAsync())
                    throw new InvalidOperationException($"Producto #{item.InventarioId} no disponible para venta.");
                decimal precio = rd.GetDecimal(0);
                long stock = Convert.ToInt64(rd.GetValue(1));
                if (stock < item.Cantidad)
                    throw new InvalidOperationException($"Stock insuficiente para producto #{item.InventarioId}.");
                precios[item.InventarioId] = precio;
            }

            const string sqlVenta = @"
INSERT INTO dbo.Ventas (EmpleadoId, Estado, DescuentoPct, ImpuestoPct)
VALUES (@EmpleadoId, N'Pendiente', @Descuento, @Impuesto);
SELECT CONVERT(int, SCOPE_IDENTITY());";
            int ventaId;
            using (var cmd = new SqlCommand(sqlVenta, cn, tx))
            {
                cmd.Parameters.Add("@EmpleadoId", SqlDbType.Int).Value = form.EmpleadoId;
                cmd.Parameters.Add("@Descuento", SqlDbType.Decimal).Value = form.DescuentoPct;
                cmd.Parameters["@Descuento"].Precision = 5;
                cmd.Parameters["@Descuento"].Scale = 2;
                cmd.Parameters.Add("@Impuesto", SqlDbType.Decimal).Value = form.ImpuestoPct;
                cmd.Parameters["@Impuesto"].Precision = 5;
                cmd.Parameters["@Impuesto"].Scale = 2;
                ventaId = Convert.ToInt32(await cmd.ExecuteScalarAsync());
            }

            const string sqlCliente = @"
INSERT INTO dbo.DetalleVentasClientes
    (VentaId, ClienteId, NombreFacturacion, IdentificacionFacturacion)
VALUES (@Venta, @Cliente, @Nombre, @Identificacion);";
            using (var cmd = new SqlCommand(sqlCliente, cn, tx))
            {
                cmd.Parameters.Add("@Venta", SqlDbType.Int).Value = ventaId;
                cmd.Parameters.Add("@Cliente", SqlDbType.Int).Value = form.ClienteId;
                cmd.Parameters.Add("@Nombre", SqlDbType.NVarChar, 230).Value = clienteNombre;
                cmd.Parameters.Add("@Identificacion", SqlDbType.NVarChar, 25).Value = identificacion;
                await cmd.ExecuteNonQueryAsync();
            }

            const string sqlLinea = @"
INSERT INTO dbo.ArticulosVentas
    (VentaId, InventarioId, Cantidad, Precio_Unitario)
VALUES (@Venta, @InventarioId, @Cantidad, @Precio);";
            foreach (var item in elegidas)
            {
                using var cmd = new SqlCommand(sqlLinea, cn, tx);
                cmd.Parameters.Add("@Venta", SqlDbType.Int).Value = ventaId;
                cmd.Parameters.Add("@InventarioId", SqlDbType.Int).Value = item.InventarioId;
                cmd.Parameters.Add("@Cantidad", SqlDbType.Int).Value = item.Cantidad;
                cmd.Parameters.Add("@Precio", SqlDbType.Decimal).Value = precios[item.InventarioId];
                cmd.Parameters["@Precio"].Precision = 15;
                cmd.Parameters["@Precio"].Scale = 2;
                await cmd.ExecuteNonQueryAsync();
            }

            await AuditarAsync(cn, tx, actorId, ventaId, "INSERT",
                $"Venta creada pendiente; ClienteId={form.ClienteId}; EmpleadoId={form.EmpleadoId}; Líneas={elegidas.Count}.");
            await NotificarVentaAsync(cn, tx, ventaId, actorId,
                $"Venta registrada correctamente: venta #{ventaId}, pendiente de cobro.",
                $"Se registró el pedido #{ventaId} a su nombre. Está pendiente de pago.");
            tx.Commit();
            return ventaId;
        }
        catch
        {
            tx.Rollback();
            throw;
        }
    }

    public async Task CobrarAsync(int ventaId, string metodo, int actorId)
    {
        if (ventaId <= 0 || metodo is not ("Efectivo" or "Tarjeta" or "SINPE" or "Transferencia"))
            throw new InvalidOperationException("Seleccione una venta y un método de pago válidos.");

        // Verificar restricciones clínicas dentro de la misma transacción que factura.
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            await ExigirMedicamentosVendiblesAsync(cn, tx, ventaId);
            await using var cmd = new SqlCommand("dbo.usp_EmitirFactura", cn, tx)
            {
                CommandType = CommandType.StoredProcedure,
                CommandTimeout = 30
            };
            cmd.Parameters.Add("@VentaId", SqlDbType.Int).Value = ventaId;
            cmd.Parameters.Add("@MetodoPago", SqlDbType.NVarChar, 30).Value = metodo;
            cmd.Parameters.Add("@UsuarioId", SqlDbType.Int).Value = actorId;
            await cmd.ExecuteNonQueryAsync();
            await NotificarVentaAsync(cn, tx, ventaId, actorId,
                $"Venta realizada correctamente: venta #{ventaId} cobrada con {metodo}.",
                $"Su compra #{ventaId} se realizó correctamente. Método de pago: {metodo}.");
            tx.Commit();
        }
        catch
        {
            // El procedimiento puede haber revertido la transacción completa.
            try { tx.Rollback(); } catch (InvalidOperationException) { } catch (SqlException) { }
            throw;
        }
    }

    internal static async Task ExigirMedicamentosVendiblesAsync(SqlConnection cn, SqlTransaction tx, int ventaId)
    {
        const string sql = @"
SELECT COUNT(1)
FROM dbo.ArticulosVentas a WITH (UPDLOCK,HOLDLOCK)
JOIN dbo.Inventario i WITH (UPDLOCK,HOLDLOCK) ON i.InventarioId=a.InventarioId
WHERE a.VentaId=@Venta
AND (
    EXISTS (SELECT 1 FROM dbo.Medicamentos med WITH (UPDLOCK,HOLDLOCK)
            WHERE med.InventarioId=i.InventarioId
            AND (med.Requiere_Receta=1 OR med.Activo=0 OR i.FechaVencimiento IS NULL))
    OR (i.Categoria=N'Medicamentos' AND NOT EXISTS
        (SELECT 1 FROM dbo.Medicamentos med WITH (UPDLOCK,HOLDLOCK)
         WHERE med.InventarioId=i.InventarioId AND med.Activo=1))
);";
        using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Venta", SqlDbType.Int).Value = ventaId;
        if (Convert.ToInt32(await cmd.ExecuteScalarAsync()) > 0)
            throw new InvalidOperationException("La venta contiene medicamentos no autorizados para venta o sin vencimiento registrado.");
    }

    public async Task AnularAsync(int ventaId, int actorId)
    {
        if (ventaId <= 0)
            throw new InvalidOperationException("Venta inválida.");
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx = cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            const string sql = @"
UPDATE dbo.Ventas SET Estado=N'Anulada'
WHERE VentaId=@Id AND Estado=N'Pendiente';";
            using (var cmd = new SqlCommand(sql, cn, tx))
            {
                cmd.Parameters.Add("@Id", SqlDbType.Int).Value = ventaId;
                if (await cmd.ExecuteNonQueryAsync() != 1)
                    throw new InvalidOperationException("Solo se pueden anular ventas pendientes.");
            }
            await AuditarAsync(cn, tx, actorId, ventaId, "UPDATE", "Estado=Anulada (antes Pendiente).");
            await NotificarVentaAsync(cn, tx, ventaId, actorId,
                $"Venta anulada correctamente: venta #{ventaId}.",
                $"Su pedido #{ventaId} fue anulado.");
            tx.Commit();
        }
        catch
        {
            tx.Rollback();
            throw;
        }
    }

    public async Task<VentaDetalleViewModel?> DetalleAsync(int id)
    {
        const string sql = @"
SELECT v.VentaId, v.Fecha_Venta, v.Estado, v.NumeroFactura,
       v.MetodoPago, v.FechaFactura, v.DescuentoPct, v.ImpuestoPct,
       COALESCE(d.NombreFacturacion, N'Sin cliente vinculado'),
       d.IdentificacionFacturacion,
       CASE WHEN v.EmpleadoId IS NULL THEN N'Portal de clientes'
            ELSE CONCAT(e.Nombre, N' ', e.Apellidos) END
FROM dbo.Ventas v
LEFT JOIN dbo.Empleados e ON e.EmpleadoId=v.EmpleadoId
LEFT JOIN dbo.DetalleVentasClientes d ON d.VentaId=v.VentaId
WHERE v.VentaId=@Id;";
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        VentaDetalleViewModel vm;
        using (var cmd = new SqlCommand(sql, cn))
        {
            cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
            using var rd = await cmd.ExecuteReaderAsync();
            if (!await rd.ReadAsync()) return null;
            vm = new VentaDetalleViewModel
            {
                VentaId = rd.GetInt32(0),
                Fecha = rd.GetDateTime(1),
                Estado = rd.GetString(2),
                FacturaInterna = rd.IsDBNull(3) ? null : rd.GetString(3),
                MetodoPago = rd.IsDBNull(4) ? null : rd.GetString(4),
                FechaFactura = rd.IsDBNull(5) ? null : rd.GetDateTime(5),
                DescuentoPct = rd.GetDecimal(6),
                ImpuestoPct = rd.GetDecimal(7),
                Cliente = rd.GetString(8),
                IdentificacionCliente = rd.IsDBNull(9) ? null : rd.GetString(9),
                Empleado = rd.GetString(10)
            };
        }
        const string itemsSql = @"
SELECT i.Nombre_del_Producto, i.Codigo, a.Cantidad, a.Precio_Unitario
FROM dbo.ArticulosVentas a
JOIN dbo.Inventario i ON i.InventarioId=a.InventarioId
WHERE a.VentaId=@Id ORDER BY a.ArticulosVentasId;";
        using (var cmd = new SqlCommand(itemsSql, cn))
        {
            cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
            using var rd = await cmd.ExecuteReaderAsync();
            while (await rd.ReadAsync())
                vm.Lineas.Add(new VentaLineaDetalle
                {
                    Producto = rd.GetString(0),
                    Codigo = rd.GetString(1),
                    Cantidad = rd.GetInt32(2),
                    Precio = rd.GetDecimal(3)
                });
        }
        return vm;
    }

    // Registrar errores fuera de la transacción revertida, sin bloquear la respuesta original.
    public async Task RegistrarErrorAsync(int? actorId, string accion, Exception ex)
    {
        var sqlEx = ex as SqlException ?? ex.InnerException as SqlException;
        const string sql = @"
INSERT INTO dbo.BitacoraErrores
    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje)
VALUES (@Usuario,@Accion,N'VentasController',@Numero,@Severidad,@Linea,@Mensaje);";
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var cmd = new SqlCommand(sql, cn);
        cmd.Parameters.Add("@Usuario", SqlDbType.Int).Value = (object?)actorId ?? DBNull.Value;
        cmd.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
        cmd.Parameters.Add("@Numero", SqlDbType.Int).Value = (object?)sqlEx?.Number ?? DBNull.Value;
        cmd.Parameters.Add("@Severidad", SqlDbType.Int).Value = (object?)sqlEx?.Class ?? DBNull.Value;
        cmd.Parameters.Add("@Linea", SqlDbType.Int).Value = (object?)sqlEx?.LineNumber ?? DBNull.Value;
        string mensaje = ex.Message.Length > 2000 ? ex.Message[..2000] : ex.Message;
        cmd.Parameters.Add("@Mensaje", SqlDbType.NVarChar, 2000).Value = mensaje;
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task ExigirExistenciaAsync(
        SqlConnection cn, SqlTransaction tx, string sql, int id, string error)
    {
        using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Id", SqlDbType.Int).Value = id;
        if (Convert.ToInt32(await cmd.ExecuteScalarAsync()) != 1)
            throw new InvalidOperationException(error);
    }

    private static async Task NotificarVentaAsync(
        SqlConnection cn, SqlTransaction tx, int ventaId, int actorId,
        string mensajeActor, string mensajeCliente)
    {
        var destinatarios = new Dictionary<int, string> { [actorId] = mensajeActor };

        foreach (int cliente in await NotificacionesSistema.UsuariosDeClienteDeVentaAsync(cn, tx, ventaId))
            destinatarios.TryAdd(cliente, mensajeCliente);

        await NotificacionesSistema.InsertarAsync(cn, tx, null, null, destinatarios);
    }

    private static async Task AuditarAsync(
        SqlConnection cn, SqlTransaction tx, int actor, int ventaId, string accion,
        string detalle, string tabla = "Ventas")
    {
        const string sql = @"
INSERT INTO dbo.BitacoraAuditoria
    (UsuarioId, Accion, Tabla_Modificada, RegistroId, VNuevos, Objeto)
VALUES (@Actor,@Accion,@Tabla,@Registro,@Detalle,N'VentasController');";
        using var cmd = new SqlCommand(sql, cn, tx);
        cmd.Parameters.Add("@Actor", SqlDbType.Int).Value = actor;
        cmd.Parameters.Add("@Accion", SqlDbType.NVarChar, 100).Value = accion;
        cmd.Parameters.Add("@Tabla", SqlDbType.NVarChar, 100).Value = tabla;
        cmd.Parameters.Add("@Registro", SqlDbType.NVarChar, 100).Value = ventaId.ToString();
        cmd.Parameters.Add("@Detalle", SqlDbType.NVarChar, -1).Value = detalle;
        await cmd.ExecuteNonQueryAsync();
    }
}
