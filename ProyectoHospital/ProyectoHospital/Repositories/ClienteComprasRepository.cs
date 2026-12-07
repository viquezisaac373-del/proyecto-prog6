using System.Data;
using System.Globalization;
using Microsoft.Data.SqlClient;
using ProyectoHospital.Models.ViewModels;

namespace ProyectoHospital.Repositories;

/// <summary>
/// HU33: compras autónomas de la cuenta Cliente; pagos únicamente simulados.
/// Exige migración 20261130_HU33_ComprasPortal_SOLO_INTEGRACION.sql.
/// </summary>
public sealed class ClienteComprasRepository
{
    private readonly string _cadena;
    public decimal ImpuestoPct { get; }

    public ClienteComprasRepository(IConfiguration configuration)
    {
        _cadena = configuration.GetConnectionString("HospitalDB")
            ?? throw new InvalidOperationException("Configure HospitalDB.");
        string? iva = configuration["Ventas:ImpuestoPct"];
        if (string.IsNullOrWhiteSpace(iva)) ImpuestoPct = 0m;
        else if (decimal.TryParse(iva, NumberStyles.Number, CultureInfo.InvariantCulture, out var valor)
                 && valor is >= 0m and <= 100m && decimal.Round(valor, 2) == valor)
            ImpuestoPct = valor;
        else throw new InvalidOperationException("Ventas:ImpuestoPct debe estar entre 0 y 100 con máximo 2 decimales.");
    }

    public async Task<List<ProductoVentaOpcion>> CatalogoAsync()
    {
        const string sql = @"
SELECT TOP (100) i.InventarioId,i.Codigo,i.Nombre_del_Producto,i.PrecioVenta,s.StockActual
FROM dbo.Inventario i
JOIN dbo.vw_StockInventario s ON s.InventarioId=i.InventarioId
WHERE i.Activo=1 AND i.Vendible=1 AND i.PrecioVenta>0 AND s.StockActual>0
AND NOT EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND (med.Requiere_Receta=1 OR med.Activo=0 OR i.FechaVencimiento IS NULL))
AND (COALESCE(i.Categoria,N'')<>N'Medicamentos' OR EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND med.Activo=1))
AND (i.FechaVencimiento IS NULL OR i.FechaVencimiento>=CONVERT(date,SYSDATETIME()))
ORDER BY i.Nombre_del_Producto,i.InventarioId;";
        var lista = new List<ProductoVentaOpcion>();
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var cmd = new SqlCommand(sql, cn);
        using var rd = await cmd.ExecuteReaderAsync();
        while (await rd.ReadAsync())
            lista.Add(new ProductoVentaOpcion
            {
                InventarioId=rd.GetInt32(0), Codigo=rd.GetString(1),
                Nombre=rd.GetString(2), Precio=rd.GetDecimal(3),
                Stock=Convert.ToInt64(rd.GetValue(4))
            });
        return lista;
    }

    public async Task<List<CompraClienteResumen>> MisComprasAsync(int usuarioId)
    {
        const string sql = @"
SELECT TOP (100) v.VentaId,v.Fecha_Venta,v.Estado,v.NumeroFactura,COALESCE(t.Total,0)
FROM dbo.Ventas v
JOIN dbo.DetalleVentasClientes d ON d.VentaId=v.VentaId
JOIN dbo.UsuarioCliente uc ON uc.ClienteId=d.ClienteId
JOIN dbo.Usuarios u ON u.UsuarioId=uc.UsuarioId AND u.Activo=1
JOIN dbo.Clientes c ON c.ClienteId=uc.ClienteId AND c.Activo=1
LEFT JOIN dbo.vw_VentaTotales t ON t.VentaId=v.VentaId
WHERE uc.UsuarioId=@Usuario AND v.Origen=N'Portal'
ORDER BY v.Fecha_Venta DESC,v.VentaId DESC;";
        var lista = new List<CompraClienteResumen>();
        await using var cn = new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var cmd = new SqlCommand(sql,cn);
        cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
        using var rd = await cmd.ExecuteReaderAsync();
        while (await rd.ReadAsync())
            lista.Add(new CompraClienteResumen
            {
                VentaId=rd.GetInt32(0), Fecha=rd.GetDateTime(1), Estado=rd.GetString(2),
                NumeroFactura=rd.IsDBNull(3)?null:rd.GetString(3), Total=rd.GetDecimal(4)
            });
        return lista;
    }

    public async Task<VentaDetalleViewModel?> DetallePropioAsync(int usuarioId,int ventaId)
    {
        if(usuarioId<=0||ventaId<=0)return null;
        const string sql=@"
SELECT v.VentaId,v.Fecha_Venta,v.Estado,v.NumeroFactura,v.MetodoPago,v.FechaFactura,
v.DescuentoPct,v.ImpuestoPct,d.NombreFacturacion,d.IdentificacionFacturacion
FROM dbo.Ventas v
JOIN dbo.DetalleVentasClientes d ON d.VentaId=v.VentaId
JOIN dbo.UsuarioCliente uc ON uc.ClienteId=d.ClienteId
JOIN dbo.Usuarios u ON u.UsuarioId=uc.UsuarioId AND u.Activo=1
JOIN dbo.Clientes c ON c.ClienteId=uc.ClienteId AND c.Activo=1
WHERE uc.UsuarioId=@Usuario AND v.VentaId=@Venta AND v.Origen=N'Portal';";
        await using var cn=new SqlConnection(_cadena);
        await cn.OpenAsync();
        VentaDetalleViewModel vm;
        using(var cmd=new SqlCommand(sql,cn))
        {
            cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
            cmd.Parameters.Add("@Venta",SqlDbType.Int).Value=ventaId;
            using var rd=await cmd.ExecuteReaderAsync();
            if(!await rd.ReadAsync())return null;
            vm=new VentaDetalleViewModel
            {
                VentaId=rd.GetInt32(0),Fecha=rd.GetDateTime(1),Estado=rd.GetString(2),
                FacturaInterna=rd.IsDBNull(3)?null:rd.GetString(3),
                MetodoPago=rd.IsDBNull(4)?null:rd.GetString(4),
                FechaFactura=rd.IsDBNull(5)?null:rd.GetDateTime(5),
                DescuentoPct=rd.GetDecimal(6),ImpuestoPct=rd.GetDecimal(7),
                Cliente=rd.GetString(8),IdentificacionCliente=rd.IsDBNull(9)?null:rd.GetString(9),
                Empleado="Portal de clientes"
            };
        }
        const string items=@"
SELECT i.Nombre_del_Producto,i.Codigo,a.Cantidad,a.Precio_Unitario
FROM dbo.ArticulosVentas a
JOIN dbo.Inventario i ON i.InventarioId=a.InventarioId
WHERE a.VentaId=@Venta ORDER BY a.ArticulosVentasId;";
        using(var cmd=new SqlCommand(items,cn))
        {
            cmd.Parameters.Add("@Venta",SqlDbType.Int).Value=ventaId;
            using var rd=await cmd.ExecuteReaderAsync();
            while(await rd.ReadAsync())
                vm.Lineas.Add(new VentaLineaDetalle
                {
                    Producto=rd.GetString(0),Codigo=rd.GetString(1),
                    Cantidad=rd.GetInt32(2),Precio=rd.GetDecimal(3)
                });
        }
        return vm;
    }

    public async Task<int> CrearPedidoAsync(int usuarioId,List<LineaSolicitudVenta>? lineas)
    {
        if(usuarioId<=0 || lineas is null || lineas.Count is < 1 or > 6 ||
            lineas.Any(x=>x.InventarioId<0||(x.InventarioId==0&&x.Cantidad!=1)))
            throw new InvalidOperationException("Pedido inválido: seleccione de uno a seis productos.");
        var articulos=lineas.Where(x=>x.InventarioId>0).ToList();
        if(articulos.Count==0 || articulos.Any(x=>x.Cantidad is < 1 or > 10000) ||
            articulos.Select(x=>x.InventarioId).Distinct().Count()!=articulos.Count)
            throw new InvalidOperationException("Indique productos diferentes y cantidades válidas.");

        await using var cn=new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx=cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            int clienteId;
            string nombre,identificacion;
            const string sqlCliente=@"
SELECT c.ClienteId,CONCAT(c.Nombre,N' ',c.Apellidos),c.NumeroIdentificacion
FROM dbo.UsuarioCliente uc WITH(UPDLOCK,HOLDLOCK)
JOIN dbo.Clientes c WITH(UPDLOCK,HOLDLOCK) ON c.ClienteId=uc.ClienteId
JOIN dbo.Usuarios u WITH(UPDLOCK,HOLDLOCK) ON u.UsuarioId=uc.UsuarioId
WHERE uc.UsuarioId=@Usuario AND c.Activo=1 AND u.Activo=1;";
            using(var cmd=new SqlCommand(sqlCliente,cn,tx))
            {
                cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
                using var rd=await cmd.ExecuteReaderAsync();
                if(!await rd.ReadAsync())throw new InvalidOperationException("La cuenta Cliente ya no está activa.");
                clienteId=rd.GetInt32(0);
                nombre=rd.GetString(1);
                identificacion=rd.GetString(2);
            }
            const string sqlProducto=@"
SELECT i.PrecioVenta,s.StockActual
FROM dbo.Inventario i WITH(UPDLOCK,HOLDLOCK)
JOIN dbo.vw_StockInventario s ON s.InventarioId=i.InventarioId
WHERE i.InventarioId=@Id AND i.Activo=1 AND i.Vendible=1
AND i.PrecioVenta>0
AND NOT EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND (med.Requiere_Receta=1 OR med.Activo=0 OR i.FechaVencimiento IS NULL))
AND (COALESCE(i.Categoria,N'')<>N'Medicamentos' OR EXISTS (SELECT 1 FROM dbo.Medicamentos med WHERE med.InventarioId=i.InventarioId AND med.Activo=1))
AND (i.FechaVencimiento IS NULL OR i.FechaVencimiento>=CONVERT(date,SYSDATETIME()));";
            var precios=new Dictionary<int,decimal>();
            foreach(var item in articulos.OrderBy(x=>x.InventarioId))
            {
                using var cmd=new SqlCommand(sqlProducto,cn,tx);
                cmd.Parameters.Add("@Id",SqlDbType.Int).Value=item.InventarioId;
                using var rd=await cmd.ExecuteReaderAsync();
                if(!await rd.ReadAsync())throw new InvalidOperationException("Un artículo dejó de estar disponible para venta.");
                if(Convert.ToInt64(rd.GetValue(1))<item.Cantidad)
                    throw new InvalidOperationException("Existencias insuficientes para un artículo.");
                precios.Add(item.InventarioId,rd.GetDecimal(0));
            }
            int ventaId;
            // dbo.Ventas tiene triggers habilitados: OUTPUT sin INTO provoca SqlException 334.
            // SCOPE_IDENTITY() recupera el ID de este INSERT sin incluir IDs de los triggers.
            const string insertar=@"
INSERT INTO dbo.Ventas(EmpleadoId,Origen,Estado,DescuentoPct,ImpuestoPct)
VALUES(NULL,N'Portal',N'Pendiente',0,@Impuesto);
SELECT CONVERT(int, SCOPE_IDENTITY());";
            using(var cmd=new SqlCommand(insertar,cn,tx))
            {
                var p=cmd.Parameters.Add("@Impuesto",SqlDbType.Decimal);
                p.Precision=5;p.Scale=2;p.Value=ImpuestoPct;
                ventaId=Convert.ToInt32(await cmd.ExecuteScalarAsync());
            }
            const string relacion=@"
INSERT INTO dbo.DetalleVentasClientes(VentaId,ClienteId,NombreFacturacion,IdentificacionFacturacion)
VALUES(@Venta,@Cliente,@Nombre,@Identificacion);";
            using(var cmd=new SqlCommand(relacion,cn,tx))
            {
                cmd.Parameters.Add("@Venta",SqlDbType.Int).Value=ventaId;
                cmd.Parameters.Add("@Cliente",SqlDbType.Int).Value=clienteId;
                cmd.Parameters.Add("@Nombre",SqlDbType.NVarChar,230).Value=nombre;
                cmd.Parameters.Add("@Identificacion",SqlDbType.NVarChar,25).Value=identificacion;
                await cmd.ExecuteNonQueryAsync();
            }
            const string detalle=@"
INSERT INTO dbo.ArticulosVentas(VentaId,InventarioId,Cantidad,Precio_Unitario)
VALUES(@Venta,@Producto,@Cantidad,@Precio);";
            foreach(var item in articulos)
            {
                using var cmd=new SqlCommand(detalle,cn,tx);
                cmd.Parameters.Add("@Venta",SqlDbType.Int).Value=ventaId;
                cmd.Parameters.Add("@Producto",SqlDbType.Int).Value=item.InventarioId;
                cmd.Parameters.Add("@Cantidad",SqlDbType.Int).Value=item.Cantidad;
                var p=cmd.Parameters.Add("@Precio",SqlDbType.Decimal);
                p.Precision=15;p.Scale=2;p.Value=precios[item.InventarioId];
                await cmd.ExecuteNonQueryAsync();
            }
            await AuditarAsync(cn,tx,usuarioId,ventaId,"INSERT",
                $"Pedido del portal. ClienteId={clienteId}; Artículos={articulos.Count}.");
            await NotificarClienteAsync(cn,tx,usuarioId,
                $"Compra registrada correctamente: pedido #{ventaId}. Está pendiente de pago.");
            tx.Commit();
            return ventaId;
        }
        catch {Revertir(tx);throw;}
    }

    // Misma transacción bloquea la titularidad y ejecuta el SP de pago:
    // segundo cobro se rechaza y el descuento de inventario es atómico.
    public async Task ConfirmarPagoDemoAsync(int usuarioId,int ventaId,string metodoPago)
    {
        if(usuarioId<=0||ventaId<=0||metodoPago is not ("Efectivo" or "Tarjeta" or "SINPE" or "Transferencia"))
            throw new InvalidOperationException("Indique un método simulado válido.");
        await using var cn=new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx=cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            const string validar=@"
SELECT COUNT(1)
FROM dbo.Ventas v WITH(UPDLOCK,HOLDLOCK)
JOIN dbo.DetalleVentasClientes d ON d.VentaId=v.VentaId
JOIN dbo.UsuarioCliente uc ON uc.ClienteId=d.ClienteId
JOIN dbo.Usuarios u ON u.UsuarioId=uc.UsuarioId AND u.Activo=1
JOIN dbo.Clientes c ON c.ClienteId=uc.ClienteId AND c.Activo=1
WHERE uc.UsuarioId=@Usuario AND v.VentaId=@Venta AND v.Origen=N'Portal' AND v.Estado=N'Pendiente';";
            using(var cmd=new SqlCommand(validar,cn,tx))
            {
                cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
                cmd.Parameters.Add("@Venta",SqlDbType.Int).Value=ventaId;
                if(Convert.ToInt32(await cmd.ExecuteScalarAsync())!=1)
                    throw new InvalidOperationException("No existe un pedido propio pendiente.");
            }
            await VentaRepository.ExigirMedicamentosVendiblesAsync(cn,tx,ventaId);
            using(var cmd=new SqlCommand("dbo.usp_EmitirFactura",cn,tx))
            {
                cmd.CommandType=CommandType.StoredProcedure;cmd.CommandTimeout=30;
                cmd.Parameters.Add("@VentaId",SqlDbType.Int).Value=ventaId;
                cmd.Parameters.Add("@MetodoPago",SqlDbType.NVarChar,30).Value=metodoPago;
                cmd.Parameters.Add("@UsuarioId",SqlDbType.Int).Value=usuarioId;
                await cmd.ExecuteNonQueryAsync();
            }
            await NotificarClienteAsync(cn,tx,usuarioId,
                $"Compra realizada correctamente: pedido #{ventaId} pagado con {metodoPago}.");
            tx.Commit();
        }
        catch {Revertir(tx);throw;}
    }

    public async Task AnularPendienteAsync(int usuarioId,int ventaId)
    {
        if(usuarioId<=0||ventaId<=0)throw new InvalidOperationException("Pedido inválido.");
        await using var cn=new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var tx=cn.BeginTransaction(IsolationLevel.Serializable);
        try
        {
            const string sql=@"
UPDATE v SET Estado=N'Anulada'
FROM dbo.Ventas v
JOIN dbo.DetalleVentasClientes d ON d.VentaId=v.VentaId
JOIN dbo.UsuarioCliente uc ON uc.ClienteId=d.ClienteId
JOIN dbo.Usuarios u ON u.UsuarioId=uc.UsuarioId AND u.Activo=1
JOIN dbo.Clientes c ON c.ClienteId=uc.ClienteId AND c.Activo=1
WHERE uc.UsuarioId=@Usuario AND v.VentaId=@Venta AND v.Origen=N'Portal' AND v.Estado=N'Pendiente';";
            using(var cmd=new SqlCommand(sql,cn,tx))
            {
                cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
                cmd.Parameters.Add("@Venta",SqlDbType.Int).Value=ventaId;
                if(await cmd.ExecuteNonQueryAsync()!=1)
                    throw new InvalidOperationException("Solo se pueden anular pedidos propios pendientes.");
            }
            await AuditarAsync(cn,tx,usuarioId,ventaId,"UPDATE","Pedido portal anulado.");
            await NotificarClienteAsync(cn,tx,usuarioId,
                $"Pedido #{ventaId} anulado correctamente.");
            tx.Commit();
        }
        catch {Revertir(tx);throw;}
    }

    private static Task<int> NotificarClienteAsync(SqlConnection cn,SqlTransaction tx,int usuarioId,string mensaje)=>
        NotificacionesSistema.InsertarAsync(cn,tx,null,null,new Dictionary<int,string>{[usuarioId]=mensaje});

    public async Task RegistrarErrorAsync(int usuarioId,string accion,Exception ex)
    {
        var errorSql=ex as SqlException??ex.InnerException as SqlException;
        const string sql=@"
INSERT INTO dbo.BitacoraErrores(UsuarioId,Accion,Objeto,NumeroError,Severidad,Linea,Mensaje)
VALUES(@Usuario,@Accion,N'ClienteComprasRepository',@Numero,@Severidad,@Linea,@Mensaje);";
        await using var cn=new SqlConnection(_cadena);
        await cn.OpenAsync();
        using var cmd=new SqlCommand(sql,cn);
        cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
        cmd.Parameters.Add("@Accion",SqlDbType.NVarChar,100).Value=accion;
        cmd.Parameters.Add("@Numero",SqlDbType.Int).Value=(object?)errorSql?.Number??DBNull.Value;
        cmd.Parameters.Add("@Severidad",SqlDbType.Int).Value=(object?)errorSql?.Class??DBNull.Value;
        cmd.Parameters.Add("@Linea",SqlDbType.Int).Value=(object?)errorSql?.LineNumber??DBNull.Value;
        cmd.Parameters.Add("@Mensaje",SqlDbType.NVarChar,2000).Value=ex.Message.Length>2000?ex.Message[..2000]:ex.Message;
        await cmd.ExecuteNonQueryAsync();
    }

    private static async Task AuditarAsync(SqlConnection cn,SqlTransaction tx,int usuarioId,int ventaId,
        string accion,string detalle)
    {
        const string sql=@"
INSERT INTO dbo.BitacoraAuditoria(UsuarioId,Accion,Tabla_Modificada,RegistroId,VNuevos,Objeto)
VALUES(@Usuario,@Accion,N'Ventas',@Venta,@Detalle,N'ClienteComprasRepository');";
        using var cmd=new SqlCommand(sql,cn,tx);
        cmd.Parameters.Add("@Usuario",SqlDbType.Int).Value=usuarioId;
        cmd.Parameters.Add("@Accion",SqlDbType.NVarChar,100).Value=accion;
        cmd.Parameters.Add("@Venta",SqlDbType.NVarChar,100).Value=ventaId.ToString();
        cmd.Parameters.Add("@Detalle",SqlDbType.NVarChar,-1).Value=detalle;
        await cmd.ExecuteNonQueryAsync();
    }

    private static void Revertir(SqlTransaction tx)
    {
        // El SP puede ejecutar ROLLBACK total. Conservar la excepción original.
        try{tx.Rollback();}catch(InvalidOperationException){}catch(SqlException){}
    }
}
