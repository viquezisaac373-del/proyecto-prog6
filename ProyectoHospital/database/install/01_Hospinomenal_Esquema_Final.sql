-- Hospinomenal - esquema consolidado, 07/12/2026.
-- Fuente: exportacion SSMS del entorno de integracion validado localmente.
-- CANDIDATO DE ENTREGA. Ejecutar solo en modo SQLCMD, en una instancia de pruebas.
-- NO ejecutar sobre una base existente. No incluye datos ni cuentas.
-- El nombre por defecto protege la base de presentacion. Cambiarlo solo en otra instancia
-- o al instalar en un entorno nuevo. Usar el mismo nombre en los tres scripts.
:on error exit
:setvar HospinomenalDB "Hospital_DB4_InstalacionQA"
USE [master];
GO
IF N'$(HospinomenalDB)' NOT IN (N'Hospital_DB4_InstalacionQA', N'Hospital_DB4_Integracion')
    THROW 51070, N'Nombre de destino no permitido.', 1;
IF DB_ID(N'$(HospinomenalDB)') IS NOT NULL
    THROW 51071, N'La base de destino ya existe. No se aplicaran cambios.', 1;
IF TRY_CONVERT(int, SERVERPROPERTY('ProductMajorVersion')) < 16
    THROW 51072, N'Se requiere SQL Server 2022 o posterior para este esquema.', 1;
IF @@TRANCOUNT <> 0
    THROW 51073, N'No ejecutar con transacciones abiertas.', 1;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO
/****** Object:  Database [$(HospinomenalDB)]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE DATABASE [$(HospinomenalDB)] COLLATE Modern_Spanish_CI_AS;
GO
ALTER DATABASE [$(HospinomenalDB)] SET COMPATIBILITY_LEVEL = 160
GO
IF (1 = FULLTEXTSERVICEPROPERTY('IsFullTextInstalled'))
begin
EXEC [$(HospinomenalDB)].[dbo].[sp_fulltext_database] @action = 'enable'
end
GO
ALTER DATABASE [$(HospinomenalDB)] SET ANSI_NULL_DEFAULT OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET ANSI_NULLS OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET ANSI_PADDING OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET ANSI_WARNINGS OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET ARITHABORT OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET AUTO_CLOSE OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET AUTO_SHRINK OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET AUTO_UPDATE_STATISTICS ON 
GO
ALTER DATABASE [$(HospinomenalDB)] SET CURSOR_CLOSE_ON_COMMIT OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET CURSOR_DEFAULT  GLOBAL 
GO
ALTER DATABASE [$(HospinomenalDB)] SET CONCAT_NULL_YIELDS_NULL OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET NUMERIC_ROUNDABORT OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET QUOTED_IDENTIFIER OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET RECURSIVE_TRIGGERS OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET  DISABLE_BROKER 
GO
ALTER DATABASE [$(HospinomenalDB)] SET AUTO_UPDATE_STATISTICS_ASYNC OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET DATE_CORRELATION_OPTIMIZATION OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET TRUSTWORTHY OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET ALLOW_SNAPSHOT_ISOLATION OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET PARAMETERIZATION SIMPLE 
GO
ALTER DATABASE [$(HospinomenalDB)] SET READ_COMMITTED_SNAPSHOT OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET HONOR_BROKER_PRIORITY OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET RECOVERY SIMPLE 
GO
ALTER DATABASE [$(HospinomenalDB)] SET  MULTI_USER 
GO
ALTER DATABASE [$(HospinomenalDB)] SET PAGE_VERIFY CHECKSUM  
GO
ALTER DATABASE [$(HospinomenalDB)] SET DB_CHAINING OFF 
GO
ALTER DATABASE [$(HospinomenalDB)] SET FILESTREAM( NON_TRANSACTED_ACCESS = OFF ) 
GO
ALTER DATABASE [$(HospinomenalDB)] SET TARGET_RECOVERY_TIME = 60 SECONDS 
GO
ALTER DATABASE [$(HospinomenalDB)] SET DELAYED_DURABILITY = DISABLED 
GO
ALTER DATABASE [$(HospinomenalDB)] SET ACCELERATED_DATABASE_RECOVERY = OFF  
GO
ALTER DATABASE [$(HospinomenalDB)] SET QUERY_STORE = ON
GO
ALTER DATABASE [$(HospinomenalDB)] SET QUERY_STORE (OPERATION_MODE = READ_WRITE, CLEANUP_POLICY = (STALE_QUERY_THRESHOLD_DAYS = 30), DATA_FLUSH_INTERVAL_SECONDS = 900, INTERVAL_LENGTH_MINUTES = 60, MAX_STORAGE_SIZE_MB = 1000, QUERY_CAPTURE_MODE = AUTO, SIZE_BASED_CLEANUP_MODE = AUTO, MAX_PLANS_PER_QUERY = 200, WAIT_STATS_CAPTURE_MODE = ON)
GO
USE [$(HospinomenalDB)]
GO
/****** Object:  DatabaseRole [rol_registro_pacientes]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE ROLE [rol_registro_pacientes]
GO
GRANT VIEW ANY COLUMN ENCRYPTION KEY DEFINITION TO [public] AS [dbo]
GO
GRANT VIEW ANY COLUMN MASTER KEY DEFINITION TO [public] AS [dbo]
GO
USE [$(HospinomenalDB)]
GO
/****** Object:  Sequence [dbo].[Seq_FacturaInterna]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE SEQUENCE [dbo].[Seq_FacturaInterna] 
 AS [bigint]
 START WITH 1
 INCREMENT BY 1
 MINVALUE -9223372036854775808
 MAXVALUE 9223372036854775807
 NO CACHE 
GO
/****** Object:  Table [dbo].[Inventario]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Inventario](
	[InventarioId] [int] IDENTITY(1,1) NOT NULL,
	[Nombre_del_Producto] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Categoria] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[Descripcion] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[Codigo] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[StockMinimo] [int] NOT NULL,
	[PrecioVenta] [decimal](15, 2) NOT NULL,
	[Vendible] [bit] NOT NULL,
	[FechaVencimiento] [date] NULL,
	[Activo] [bit] NOT NULL,
 CONSTRAINT [PK_Inventario] PRIMARY KEY CLUSTERED 
(
	[InventarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Inventario_Codigo] UNIQUE NONCLUSTERED 
(
	[Codigo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[MovimientosInventario]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[MovimientosInventario](
	[MovimientoId] [bigint] IDENTITY(1,1) NOT NULL,
	[InventarioId] [int] NOT NULL,
	[TipoMovimiento] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Cantidad] [int] NOT NULL,
	[CostoUnitario] [decimal](15, 2) NULL,
	[Proveedor] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[ArticulosVentasId] [int] NULL,
	[UsuarioId] [int] NULL,
	[FechaHora] [datetime2](7) NOT NULL,
	[Observacion] [nvarchar](250) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_MovimientosInventario] PRIMARY KEY CLUSTERED 
(
	[MovimientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_StockInventario]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- 04. VISTAS


-- Por seguridad, NO se crea un administrador con una contrasena conocida.
-- El alta del primer usuario se debe realizar desde la aplicacion o un
-- script de aprovisionamiento SEPARADO que use un hasher robusto compatible
-- con ASP.NET Identity. Nunca subir secretos a GitHub.

/* =====================================================================
   VIEWS (valores calculados: no se guardan en tablas)
   ===================================================================== */

-- Stock actual = entradas - salidas
CREATE VIEW [dbo].[vw_StockInventario]
AS
SELECT
    i.InventarioId,
    i.Codigo,
    i.Nombre_del_Producto,
    i.StockMinimo,
    s.StockActual,
    CASE WHEN s.StockActual <= i.StockMinimo THEN 1 ELSE 0 END AS BajoMinimo
FROM dbo.Inventario i
CROSS APPLY (
    SELECT ISNULL(SUM(
        CASE
            WHEN m.TipoMovimiento IN (N'EntradaCompra', N'AjusteEntrada')
                THEN m.Cantidad

            WHEN m.TipoMovimiento IN (N'SalidaUsoMedico', N'SalidaVenta', N'AjusteSalida')
                THEN -m.Cantidad

            ELSE 0
    END
), 0) AS StockActual
    FROM dbo.MovimientosInventario m
    WHERE m.InventarioId = i.InventarioId
) s;
GO
/****** Object:  Table [dbo].[Ventas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Ventas](
	[VentaId] [int] IDENTITY(1,1) NOT NULL,
	[EmpleadoId] [int] NULL,
	[Fecha_Venta] [datetime2](7) NOT NULL,
	[Estado] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[DescuentoPct] [decimal](5, 2) NOT NULL,
	[ImpuestoPct] [decimal](5, 2) NOT NULL,
	[NumeroFactura] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[MetodoPago] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaFactura] [datetime2](7) NULL,
	[Origen] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_Ventas] PRIMARY KEY CLUSTERED 
(
	[VentaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ArticulosVentas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ArticulosVentas](
	[ArticulosVentasId] [int] IDENTITY(1,1) NOT NULL,
	[VentaId] [int] NOT NULL,
	[InventarioId] [int] NOT NULL,
	[Cantidad] [int] NOT NULL,
	[Precio_Unitario] [decimal](15, 2) NOT NULL,
 CONSTRAINT [PK_ArticulosVentas] PRIMARY KEY CLUSTERED 
(
	[ArticulosVentasId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_ArticulosVentas] UNIQUE NONCLUSTERED 
(
	[VentaId] ASC,
	[InventarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_VentaTotales]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Totales de venta/factura: subtotal - descuento + impuesto
CREATE VIEW [dbo].[vw_VentaTotales]
AS
SELECT
    v.VentaId,
    v.NumeroFactura,
    v.Estado,
    t.Subtotal,
    CAST(t.Subtotal * v.DescuentoPct / 100.0 AS DECIMAL(15,2)) AS Descuento,
    CAST((t.Subtotal - t.Subtotal * v.DescuentoPct / 100.0) * v.ImpuestoPct / 100.0 AS DECIMAL(15,2)) AS Impuesto,
    CAST((t.Subtotal - t.Subtotal * v.DescuentoPct / 100.0) * (1 + v.ImpuestoPct / 100.0) AS DECIMAL(15,2)) AS Total
FROM dbo.Ventas v
CROSS APPLY (
    SELECT ISNULL(SUM(a.Cantidad * a.Precio_Unitario), 0) AS Subtotal
    FROM dbo.ArticulosVentas a
    WHERE a.VentaId = v.VentaId
) t;
GO
/****** Object:  Table [dbo].[Citas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Citas](
	[CitaId] [int] IDENTITY(1,1) NOT NULL,
	[PacienteId] [int] NOT NULL,
	[EmpleadoId] [int] NOT NULL,
	[UsuarioRegistroId] [int] NULL,
	[Fecha_Hora] [datetime2](0) NOT NULL,
	[TipoCita] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Estado] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Motivo] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[HoraLlegada] [datetime2](0) NULL,
	[HoraInicioAtencion] [datetime2](0) NULL,
	[HoraFinAtencion] [datetime2](0) NULL,
	[EnfermedadId] [int] NULL,
	[Diagnostico] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[Observaciones] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[RequiereControl] [bit] NOT NULL,
	[FechaControlSugerida] [date] NULL,
	[IndicacionesControl] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaRegistro] [datetime2](7) NOT NULL,
	[ResultadosConsulta] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[Triaje] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[DiagnosticoPreliminar] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[TratamientoEmergencia] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_Citas] PRIMARY KEY CLUSTERED 
(
	[CitaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_EsperaCitas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

        CREATE   VIEW [dbo].[vw_EsperaCitas]
        AS
        SELECT
            c.CitaId,
            c.PacienteId,
            c.EmpleadoId,
            c.TipoCita,
            c.Estado,
            c.HoraLlegada,
            c.HoraInicioAtencion,
            DATEDIFF(MINUTE, c.HoraLlegada, ISNULL(c.HoraInicioAtencion, SYSDATETIME())) AS MinutosEspera,
            CASE WHEN DATEDIFF(MINUTE, c.HoraLlegada, ISNULL(c.HoraInicioAtencion, SYSDATETIME())) >= 60
                 THEN 1 ELSE 0 END AS ExcedeUnaHora,
            CASE WHEN c.TipoCita = N'Revision'
                  AND DATEDIFF(MINUTE, c.HoraLlegada, ISNULL(c.HoraInicioAtencion, SYSDATETIME())) >= 60
                 THEN 1 ELSE 0 END AS AdvertenciaRevision
        FROM dbo.Citas c
        WHERE c.HoraLlegada IS NOT NULL;
GO
/****** Object:  Table [dbo].[Medicamentos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Medicamentos](
	[MedicamentoId] [int] IDENTITY(1,1) NOT NULL,
	[InventarioId] [int] NOT NULL,
	[Presentacion] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[ViaAdministracion] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[Indicaciones_Uso] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[Restricciones] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[FrecuenciaHoras] [tinyint] NULL,
	[Requiere_Receta] [bit] NOT NULL,
	[Activo] [bit] NOT NULL,
 CONSTRAINT [PK_Medicamentos] PRIMARY KEY CLUSTERED 
(
	[MedicamentoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Medicamentos_Inventario] UNIQUE NONCLUSTERED 
(
	[InventarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_MedicamentosVendibles]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Medicamentos disponibles para seleccion en ventas
CREATE VIEW [dbo].[vw_MedicamentosVendibles]
AS
SELECT
    m.MedicamentoId,
    m.InventarioId,
    i.Codigo,
    i.Nombre_del_Producto,
    i.PrecioVenta,
    m.Presentacion,
    m.Requiere_Receta
FROM dbo.Medicamentos m
JOIN dbo.Inventario i ON i.InventarioId = m.InventarioId
WHERE i.Activo = 1 AND i.Vendible = 1 AND m.Activo = 1;
GO
/****** Object:  Table [dbo].[RegistroVisitas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[RegistroVisitas](
	[RegistroVisitaId] [int] IDENTITY(1,1) NOT NULL,
	[VisitanteId] [int] NOT NULL,
	[PacienteId] [int] NULL,
	[Motivo_Visita] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaHoraEntrada] [datetime2](0) NOT NULL,
	[FechaHoraSalida] [datetime2](0) NULL,
	[UsuarioEntradaId] [int] NULL,
	[UsuarioSalidaId] [int] NULL,
 CONSTRAINT [PK_RegistroVisitas] PRIMARY KEY CLUSTERED 
(
	[RegistroVisitaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Visitantes]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Visitantes](
	[VisitanteId] [int] IDENTITY(1,1) NOT NULL,
	[NumeroIdentificacion] [nvarchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Nombre] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Apellidos] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Telefono] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_Visitantes] PRIMARY KEY CLUSTERED 
(
	[VisitanteId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Visitantes_Identificacion] UNIQUE NONCLUSTERED 
(
	[NumeroIdentificacion] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_DuracionVisitas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Duracion de cada visita; separa persona de cada visita
CREATE VIEW [dbo].[vw_DuracionVisitas]
AS
SELECT
    rv.RegistroVisitaId,
    vt.VisitanteId,
    vt.NumeroIdentificacion,
    vt.Nombre,
    vt.Apellidos,
    rv.PacienteId,
    rv.FechaHoraEntrada,
    rv.FechaHoraSalida,
    DATEDIFF(MINUTE, rv.FechaHoraEntrada, ISNULL(rv.FechaHoraSalida, SYSDATETIME())) AS MinutosEnHospital,
    CASE WHEN rv.FechaHoraSalida IS NULL THEN N'Adentro' ELSE N'Salio' END AS EstadoVisita
FROM dbo.RegistroVisitas rv
JOIN dbo.Visitantes vt ON vt.VisitanteId = rv.VisitanteId;
GO
/****** Object:  Table [dbo].[BitacoraAccesos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[BitacoraAccesos](
	[AccesoId] [bigint] IDENTITY(1,1) NOT NULL,
	[UsuarioId] [int] NULL,
	[NombreUsuario] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[Ip] [nvarchar](45) COLLATE Modern_Spanish_CI_AS NULL,
	[Accion] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Resultado] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Mensaje] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaHora] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_BitacoraAccesos] PRIMARY KEY CLUSTERED 
(
	[AccesoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_BitacoraAccesos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   VIEW [dbo].[vw_BitacoraAccesos]
AS
SELECT
    b.AccesoId,
    ISNULL(CAST(b.UsuarioId AS NVARCHAR(20)), N'Sin registro') AS UsuarioId,
    ISNULL(b.NombreUsuario, N'Sin nombre') AS NombreUsuario,
    CASE WHEN b.UsuarioId IS NULL THEN N'No registrado' ELSE N'Registrado' END AS TipoUsuario,
    ISNULL(b.Ip, N'No disponible') AS Ip,
    b.Accion,
    b.Resultado,
    ISNULL(b.Mensaje, N'Sin descripción') AS Mensaje,
    CONVERT(DATE, b.FechaHora) AS Fecha,
    CONVERT(TIME(0), b.FechaHora) AS Hora
FROM dbo.BitacoraAccesos b
GO
/****** Object:  Table [dbo].[HorariosMedicos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[HorariosMedicos](
	[HorarioId] [int] IDENTITY(1,1) NOT NULL,
	[EmpleadoId] [int] NOT NULL,
	[DiaSemana] [tinyint] NOT NULL,
	[HoraInicio] [time](0) NOT NULL,
	[HoraFin] [time](0) NOT NULL,
	[Activo] [bit] NOT NULL,
	[FechaRegistro] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_HorariosMedicos] PRIMARY KEY CLUSTERED 
(
	[HorarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Empleados]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Empleados](
	[EmpleadoId] [int] IDENTITY(1,1) NOT NULL,
	[Numero_Identificacion] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Nombre] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Apellidos] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Telefono] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Correo] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NULL,
	[Puesto] [nvarchar](80) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Especialidad] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[EsMedico] [bit] NOT NULL,
	[HoraEntrada] [time](0) NULL,
	[HoraSalida] [time](0) NULL,
	[DuracionCitaMin] [smallint] NULL,
	[PacienteId] [int] NULL,
	[FechaIngreso] [date] NOT NULL,
	[Activo] [bit] NOT NULL,
 CONSTRAINT [PK_Empleados] PRIMARY KEY CLUSTERED 
(
	[EmpleadoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Empleados_Identificacion] UNIQUE NONCLUSTERED 
(
	[Numero_Identificacion] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  View [dbo].[vw_HorariosMedicosPorEspecialidad]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   VIEW [dbo].[vw_HorariosMedicosPorEspecialidad]
AS
SELECT
    h.HorarioId,
    e.EmpleadoId,
    CONCAT(e.Nombre, N' ', e.Apellidos) AS NombreMedico,
    e.Especialidad,
    h.DiaSemana,
    CASE h.DiaSemana
        WHEN 1 THEN N'Lunes'
        WHEN 2 THEN N'Martes'
        WHEN 3 THEN N'Miercoles'
        WHEN 4 THEN N'Jueves'
        WHEN 5 THEN N'Viernes'
        WHEN 6 THEN N'Sabado'
        WHEN 7 THEN N'Domingo'
    END AS NombreDia,
    h.HoraInicio,
    h.HoraFin,
    e.DuracionCitaMin
FROM dbo.HorariosMedicos AS h
JOIN dbo.Empleados AS e ON e.EmpleadoId = h.EmpleadoId
WHERE e.EsMedico = 1 AND e.Activo = 1 AND h.Activo = 1;
GO
/****** Object:  Table [dbo].[Usuarios]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Usuarios](
	[UsuarioId] [int] IDENTITY(1,1) NOT NULL,
	[Usuario] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[PasswordHash] [varbinary](64) NULL,
	[PasswordSalt] [varbinary](16) NULL,
	[EmpleadoId] [int] NULL,
	[IntentosFallidos] [tinyint] NOT NULL,
	[BloqueadoHasta] [datetime2](7) NULL,
	[Activo] [bit] NOT NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
	[UpdatedAt] [datetime2](7) NULL,
	[PasswordHashIdentity] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_Usuarios] PRIMARY KEY CLUSTERED 
(
	[UsuarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Usuarios_Usuario] UNIQUE NONCLUSTERED 
(
	[Usuario] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Pacientes]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Pacientes](
	[PacienteId] [int] IDENTITY(1,1) NOT NULL,
	[Numero_Identificacion] [nvarchar](25) COLLATE Modern_Spanish_CI_AS NULL,
	[Nombre] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Apellidos] [nvarchar](130) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Fecha_Nacimiento] [date] NOT NULL,
	[Genero] [nvarchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[TipoSangre] [nvarchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Numero_Telefono] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Correo] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Direccion] [nvarchar](250) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ContactoEmergencia] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[TelefonoEmergencia] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaRegistro] [datetime2](7) NOT NULL,
	[Activo] [bit] NOT NULL,
 CONSTRAINT [PK_Pacientes] PRIMARY KEY CLUSTERED 
(
	[PacienteId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
DENY INSERT ON [dbo].[Pacientes] TO [rol_registro_pacientes] AS [dbo]
GO
DENY UPDATE ON [dbo].[Pacientes] ([Numero_Identificacion]) TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  Table [dbo].[UsuarioRol]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[UsuarioRol](
	[UsuarioId] [int] NOT NULL,
	[RolId] [int] NOT NULL,
	[FechaAsignacion] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_UsuarioRol] PRIMARY KEY CLUSTERED 
(
	[UsuarioId] ASC,
	[RolId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Roles]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Roles](
	[RolId] [int] IDENTITY(1,1) NOT NULL,
	[Nombre_del_Rol] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Descripcion] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaCreacion] [datetime2](0) NOT NULL,
	[FechaModificacion] [datetime2](0) NULL,
	[Activo] [bit] NOT NULL,
 CONSTRAINT [PK_Roles] PRIMARY KEY CLUSTERED 
(
	[RolId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Roles_Nombre] UNIQUE NONCLUSTERED 
(
	[Nombre_del_Rol] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  UserDefinedFunction [dbo].[ufn_PacientesExpedienteAutorizados]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO


    CREATE   FUNCTION
        [dbo].[ufn_PacientesExpedienteAutorizados]
    (
        @UsuarioId INT
    )
    RETURNS TABLE
    AS
    RETURN
    (
        SELECT p.PacienteId

        FROM dbo.Pacientes AS p

        WHERE p.Activo = 1

          AND EXISTS
          (
              SELECT 1

              FROM dbo.Usuarios AS u

              INNER JOIN dbo.UsuarioRol AS ur
                  ON ur.UsuarioId = u.UsuarioId

              INNER JOIN dbo.Roles AS r
                  ON r.RolId = ur.RolId

              LEFT JOIN dbo.Empleados AS e
                  ON e.EmpleadoId = u.EmpleadoId

              WHERE u.UsuarioId = @UsuarioId
                AND u.Activo = 1
                AND r.Activo = 1

                AND
                (
                    r.Nombre_del_Rol = N'Administrador'

                    OR

                    (
                        r.Nombre_del_Rol = N'Medico'
                        AND e.Activo = 1
                        AND e.EsMedico = 1

                        AND EXISTS
                        (
                            SELECT 1
                            FROM dbo.Citas AS c

                            WHERE c.PacienteId = p.PacienteId
                              AND c.EmpleadoId = e.EmpleadoId

                              AND c.Estado IN
                              (
                                  N'Programada',
                                  N'EnEspera',
                                  N'EnAtencion',
                                  N'Atendida'
                              )
                        )
                    )
                )
          )
    );

    
GO
/****** Object:  View [dbo].[vw_AuditoriaRelaciones]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Vista de auditoria de relaciones, para comprobar que se ajustaron las FK.
CREATE VIEW [dbo].[vw_AuditoriaRelaciones] AS
SELECT OBJECT_NAME(f.parent_object_id) TablaOrigen,
       OBJECT_NAME(f.referenced_object_id) TablaDestino,
       f.name NombreFK
FROM sys.foreign_keys f;
GO
/****** Object:  Table [dbo].[AbastecimientosHospitalarios]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[AbastecimientosHospitalarios](
	[AbastecimientoId] [int] IDENTITY(1,1) NOT NULL,
	[ProveedorId] [int] NOT NULL,
	[InventarioId] [int] NOT NULL,
	[Cantidad] [int] NOT NULL,
	[CostoUnitario] [decimal](15, 2) NOT NULL,
	[Referencia] [nvarchar](60) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaRecepcion] [date] NOT NULL,
	[Observacion] [nvarchar](250) COLLATE Modern_Spanish_CI_AS NULL,
	[MovimientoId] [bigint] NOT NULL,
	[UsuarioRegistroId] [int] NOT NULL,
	[FechaRegistro] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_AbastecimientosHospitalarios] PRIMARY KEY CLUSTERED 
(
	[AbastecimientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_AbastecimientosHospitalarios_Entrega] UNIQUE NONCLUSTERED 
(
	[ProveedorId] ASC,
	[InventarioId] ASC,
	[Referencia] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_AbastecimientosHospitalarios_Movimiento] UNIQUE NONCLUSTERED 
(
	[MovimientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[BitacoraAuditoria]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[BitacoraAuditoria](
	[AuditoriaId] [bigint] IDENTITY(1,1) NOT NULL,
	[UsuarioId] [int] NULL,
	[Accion] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Tabla_Modificada] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[RegistroId] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[VAnteriores] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[VNuevos] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[Objeto] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaHora] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_BitacoraAuditoria] PRIMARY KEY CLUSTERED 
(
	[AuditoriaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[BitacoraErrores]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[BitacoraErrores](
	[ErrorId] [bigint] IDENTITY(1,1) NOT NULL,
	[UsuarioId] [int] NULL,
	[Accion] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Objeto] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[NumeroError] [int] NULL,
	[Severidad] [int] NULL,
	[Linea] [int] NULL,
	[Mensaje] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Resultado] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaHora] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_BitacoraErrores] PRIMARY KEY CLUSTERED 
(
	[ErrorId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[BitacoraNotificaciones]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[BitacoraNotificaciones](
	[NotificacionId] [bigint] IDENTITY(1,1) NOT NULL,
	[PacienteId] [int] NULL,
	[CitaId] [int] NULL,
	[Mensaje] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[EstadoEnvio] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaHora] [datetime2](7) NOT NULL,
	[UsuarioDestinoId] [int] NULL,
	[FechaLectura] [datetime2](0) NULL,
 CONSTRAINT [PK_BitacoraNotificaciones] PRIMARY KEY CLUSTERED 
(
	[NotificacionId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
DENY INSERT ON [dbo].[BitacoraNotificaciones] TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  Table [dbo].[ClientePaciente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ClientePaciente](
	[ClienteId] [int] NOT NULL,
	[PacienteId] [int] NOT NULL,
	[FechaAsociacion] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_ClientePaciente] PRIMARY KEY CLUSTERED 
(
	[ClienteId] ASC,
	[PacienteId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Clientes]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Clientes](
	[ClienteId] [int] IDENTITY(1,1) NOT NULL,
	[NumeroIdentificacion] [nvarchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Nombre] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Apellidos] [nvarchar](130) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Telefono] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Activo] [bit] NOT NULL,
	[FechaCreacion] [datetime2](0) NOT NULL,
	[FechaModificacion] [datetime2](0) NULL,
 CONSTRAINT [PK_Clientes] PRIMARY KEY CLUSTERED 
(
	[ClienteId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DetalleVentasClientes]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[DetalleVentasClientes](
	[VentaId] [int] NOT NULL,
	[ClienteId] [int] NOT NULL,
	[NombreFacturacion] [nvarchar](230) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[IdentificacionFacturacion] [nvarchar](25) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaVinculacion] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_DetalleVentasClientes] PRIMARY KEY CLUSTERED 
(
	[VentaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DisponibilidadMedicaSemanal]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[DisponibilidadMedicaSemanal](
	[BloqueId] [int] IDENTITY(1,1) NOT NULL,
	[EmpleadoId] [int] NOT NULL,
	[DiaSemana] [int] NOT NULL,
	[HoraInicio] [time](0) NOT NULL,
	[HoraFin] [time](0) NOT NULL,
	[Activo] [bit] NOT NULL,
	[UsuarioRegistroId] [int] NOT NULL,
	[FechaRegistro] [datetime2](0) NOT NULL,
	[FechaActualizacion] [datetime2](0) NULL,
 CONSTRAINT [PK_DisponibilidadMedicaSemanal] PRIMARY KEY CLUSTERED 
(
	[BloqueId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[DocumentosEmergencias]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[DocumentosEmergencias](
	[DocumentoId] [int] IDENTITY(1,1) NOT NULL,
	[CitaId] [int] NOT NULL,
	[UsuarioRegistroId] [int] NOT NULL,
	[NombreArchivo] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[TipoContenido] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Contenido] [varbinary](max) NOT NULL,
	[FechaRegistro] [datetime2](6) NOT NULL,
	[Activo] [bit] NOT NULL,
	[MotivoDesactivacion] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_DocumentosEmergencias] PRIMARY KEY CLUSTERED 
(
	[DocumentoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Enfermedades]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Enfermedades](
	[EnfermedadId] [int] IDENTITY(1,1) NOT NULL,
	[Nombre] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[CodigoCIE10] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[Descripcion] [nvarchar](400) COLLATE Modern_Spanish_CI_AS NULL,
	[Sintomas] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[Tratamiento_General] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[Prevencion] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[Especialidad] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[Activa] [bit] NOT NULL,
 CONSTRAINT [PK_Enfermedades] PRIMARY KEY CLUSTERED 
(
	[EnfermedadId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Enfermedades_Nombre] UNIQUE NONCLUSTERED 
(
	[Nombre] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[HistorialEstadosCitas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[HistorialEstadosCitas](
	[HistorialEstadoId] [int] IDENTITY(1,1) NOT NULL,
	[CitaId] [int] NOT NULL,
	[EstadoAnterior] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[EstadoNuevo] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaHora] [datetime2](0) NOT NULL,
	[UsuarioId] [int] NULL,
 CONSTRAINT [PK_HistorialEstadosCitas] PRIMARY KEY CLUSTERED 
(
	[HistorialEstadoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[HistorialMedico]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[HistorialMedico](
	[HistorialId] [int] IDENTITY(1,1) NOT NULL,
	[PacienteId] [int] NOT NULL,
	[CitaId] [int] NULL,
	[NacimientoId] [int] NULL,
	[TipoRegistro] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Descripcion] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaRegistro] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_HistorialMedico] PRIMARY KEY CLUSTERED 
(
	[HistorialId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Medicacion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Medicacion](
	[MedicacionId] [int] IDENTITY(1,1) NOT NULL,
	[EnfermedadId] [int] NOT NULL,
	[MedicamentoId] [int] NOT NULL,
	[Dosis] [nvarchar](130) COLLATE Modern_Spanish_CI_AS NULL,
	[Periodicidad] [nvarchar](130) COLLATE Modern_Spanish_CI_AS NULL,
	[IntervaloHoras] [tinyint] NULL,
	[Tiempo_medicacion] [nvarchar](130) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaRegistro] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_Medicacion] PRIMARY KEY CLUSTERED 
(
	[MedicacionId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Medicacion_Par] UNIQUE NONCLUSTERED 
(
	[EnfermedadId] ASC,
	[MedicamentoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Nacimientos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Nacimientos](
	[NacimientoId] [int] IDENTITY(1,1) NOT NULL,
	[MadrePacienteId] [int] NOT NULL,
	[BebePacienteId] [int] NOT NULL,
	[EmpleadoId] [int] NOT NULL,
	[Fecha_Hora_Nacimiento] [datetime2](0) NOT NULL,
	[TipoParto] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Semanas_Gestacion] [tinyint] NULL,
	[Peso_en_Gramos] [int] NULL,
	[Talla_Centimetros] [decimal](6, 2) NULL,
	[Apgar1Min] [tinyint] NULL,
	[Apgar5Min] [tinyint] NULL,
	[Respiracion] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[EstadoSalud] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NULL,
	[Mal_formaciones_Observadas] [nvarchar](400) COLLATE Modern_Spanish_CI_AS NULL,
	[Observaciones_Medicas] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaRegistro] [datetime2](7) NOT NULL,
	[Activo] [bit] NOT NULL,
 CONSTRAINT [PK_Nacimientos] PRIMARY KEY CLUSTERED 
(
	[NacimientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Nacimientos_Bebe] UNIQUE NONCLUSTERED 
(
	[BebePacienteId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
DENY INSERT ON [dbo].[Nacimientos] TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  Table [dbo].[PacientesEnfermedades]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[PacientesEnfermedades](
	[PacienteId] [int] NOT NULL,
	[EnfermedadId] [int] NOT NULL,
	[FechaIdentificacion] [date] NOT NULL,
	[Activa] [bit] NOT NULL,
	[EpisodioId] [int] IDENTITY(1,1) NOT NULL,
 CONSTRAINT [PK_PacientesEnfermedades] PRIMARY KEY CLUSTERED 
(
	[EpisodioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Permisos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Permisos](
	[PermisoId] [int] IDENTITY(1,1) NOT NULL,
	[Codigo] [nvarchar](60) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Descripcion] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[FechaCreacion] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_Permisos] PRIMARY KEY CLUSTERED 
(
	[PermisoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Permisos_Codigo] UNIQUE NONCLUSTERED 
(
	[Codigo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ProveedoresHospitalarios]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ProveedoresHospitalarios](
	[ProveedorId] [int] IDENTITY(1,1) NOT NULL,
	[RazonSocial] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Identificacion] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Telefono] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Correo] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NULL,
	[Direccion] [nvarchar](250) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Categoria] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[Activo] [bit] NOT NULL,
	[UsuarioRegistroId] [int] NOT NULL,
	[FechaRegistro] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_ProveedoresHospitalarios] PRIMARY KEY CLUSTERED 
(
	[ProveedorId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_ProveedoresHospitalarios_Identificacion] UNIQUE NONCLUSTERED 
(
	[Identificacion] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ProveedorProductos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ProveedorProductos](
	[ProveedorId] [int] NOT NULL,
	[InventarioId] [int] NOT NULL,
	[FechaVinculacion] [datetime2](0) NOT NULL,
	[UsuarioRegistroId] [int] NOT NULL,
 CONSTRAINT [PK_ProveedorProductos] PRIMARY KEY CLUSTERED 
(
	[ProveedorId] ASC,
	[InventarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[ReagendamientosCitas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[ReagendamientosCitas](
	[ReagendamientoId] [int] IDENTITY(1,1) NOT NULL,
	[CitaId] [int] NOT NULL,
	[CitaPrioritariaId] [int] NULL,
	[FechaHoraAnterior] [datetime2](0) NOT NULL,
	[FechaHoraNueva] [datetime2](0) NOT NULL,
	[Motivo] [nvarchar](250) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[UsuarioId] [int] NULL,
	[FechaRegistro] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_ReagendamientosCitas] PRIMARY KEY CLUSTERED 
(
	[ReagendamientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[Recetas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Recetas](
	[RecetaId] [int] IDENTITY(1,1) NOT NULL,
	[CitaId] [int] NOT NULL,
	[MedicamentoId] [int] NOT NULL,
	[Dosis] [nvarchar](60) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FrecuenciaHoras] [tinyint] NOT NULL,
	[DuracionDias] [smallint] NOT NULL,
	[Indicaciones] [nvarchar](250) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_Recetas] PRIMARY KEY CLUSTERED 
(
	[RecetaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Recetas] UNIQUE NONCLUSTERED 
(
	[CitaId] ASC,
	[MedicamentoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[RecomendacionesReposo]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[RecomendacionesReposo](
	[RecomendacionId] [int] IDENTITY(1,1) NOT NULL,
	[PacienteId] [int] NOT NULL,
	[EmpleadoId] [int] NOT NULL,
	[UsuarioRegistroId] [int] NOT NULL,
	[FechaInicio] [date] NOT NULL,
	[FechaFin] [date] NOT NULL,
	[Justificacion] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[FechaRegistro] [datetime2](0) NOT NULL,
	[CitaId] [int] NULL,
 CONSTRAINT [PK_RecomendacionesReposo] PRIMARY KEY CLUSTERED 
(
	[RecomendacionId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_RecomendacionesReposo_Duplicado] UNIQUE NONCLUSTERED 
(
	[PacienteId] ASC,
	[EmpleadoId] ASC,
	[FechaInicio] ASC,
	[FechaFin] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[RolPermiso]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[RolPermiso](
	[RolId] [int] NOT NULL,
	[PermisoId] [int] NOT NULL,
	[FechaAsignacion] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_RolPermiso] PRIMARY KEY CLUSTERED 
(
	[RolId] ASC,
	[PermisoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[SeguimientosCitas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[SeguimientosCitas](
	[SeguimientoId] [int] IDENTITY(1,1) NOT NULL,
	[CitaOrigenId] [int] NOT NULL,
	[CitaSeguimientoId] [int] NOT NULL,
 CONSTRAINT [PK_SeguimientosCitas] PRIMARY KEY CLUSTERED 
(
	[SeguimientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_Seg_Seguimiento] UNIQUE NONCLUSTERED 
(
	[CitaSeguimientoId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Table [dbo].[UsuarioCliente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[UsuarioCliente](
	[UsuarioId] [int] NOT NULL,
	[ClienteId] [int] NOT NULL,
	[FechaAsociacion] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_UsuarioCliente] PRIMARY KEY CLUSTERED 
(
	[UsuarioId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_UsuarioCliente_Cliente] UNIQUE NONCLUSTERED 
(
	[ClienteId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
GO
/****** Object:  Index [IX_Abastecimientos_ProveedorFecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Abastecimientos_ProveedorFecha] ON [dbo].[AbastecimientosHospitalarios]
(
	[ProveedorId] ASC,
	[FechaRecepcion] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_ArticulosVentas_Venta]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_ArticulosVentas_Venta] ON [dbo].[ArticulosVentas]
(
	[VentaId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_BitAcc_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_BitAcc_Fecha] ON [dbo].[BitacoraAccesos]
(
	[FechaHora] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_BitAud_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_BitAud_Fecha] ON [dbo].[BitacoraAuditoria]
(
	[FechaHora] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_BitErr_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_BitErr_Fecha] ON [dbo].[BitacoraErrores]
(
	[FechaHora] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_BitNot_Destino]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_BitNot_Destino] ON [dbo].[BitacoraNotificaciones]
(
	[UsuarioDestinoId] ASC,
	[FechaLectura] ASC
)
INCLUDE([FechaHora]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_BitNot_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_BitNot_Fecha] ON [dbo].[BitacoraNotificaciones]
(
	[FechaHora] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Citas_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Citas_Fecha] ON [dbo].[Citas]
(
	[Fecha_Hora] ASC
)
INCLUDE([EmpleadoId],[Estado]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Citas_Paciente_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Citas_Paciente_Fecha] ON [dbo].[Citas]
(
	[PacienteId] ASC,
	[Fecha_Hora] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_Citas_Medico_EnAtencion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Citas_Medico_EnAtencion] ON [dbo].[Citas]
(
	[EmpleadoId] ASC
)
WHERE ([Estado]=N'EnAtencion')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_Citas_Medico_FechaHora]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Citas_Medico_FechaHora] ON [dbo].[Citas]
(
	[EmpleadoId] ASC,
	[Fecha_Hora] ASC
)
WHERE ([Estado]<>N'Cancelada')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_Citas_Paciente_FechaHora]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Citas_Paciente_FechaHora] ON [dbo].[Citas]
(
	[PacienteId] ASC,
	[Fecha_Hora] ASC
)
WHERE ([Estado] IN (N'Programada', N'EnEspera', N'EnAtencion'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
/****** Object:  Index [UX_Clientes_Identificacion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Clientes_Identificacion] ON [dbo].[Clientes]
(
	[NumeroIdentificacion] ASC
)
WHERE ([NumeroIdentificacion] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_DisponibilidadMedicaSemanal_InicioActivo]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_DisponibilidadMedicaSemanal_InicioActivo] ON [dbo].[DisponibilidadMedicaSemanal]
(
	[EmpleadoId] ASC,
	[DiaSemana] ASC,
	[HoraInicio] ASC
)
WHERE ([Activo]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_DocumentosEmergencias_CitaId]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_DocumentosEmergencias_CitaId] ON [dbo].[DocumentosEmergencias]
(
	[CitaId] ASC,
	[Activo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_Empleados_Paciente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Empleados_Paciente] ON [dbo].[Empleados]
(
	[PacienteId] ASC
)
WHERE ([PacienteId] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_HistorialEstadosCitas_Cita]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_HistorialEstadosCitas_Cita] ON [dbo].[HistorialEstadosCitas]
(
	[CitaId] ASC,
	[FechaHora] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Historial_Paciente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Historial_Paciente] ON [dbo].[HistorialMedico]
(
	[PacienteId] ASC,
	[FechaRegistro] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_HistorialMedico_EvolucionCita]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_HistorialMedico_EvolucionCita] ON [dbo].[HistorialMedico]
(
	[CitaId] ASC
)
WHERE ([CitaId] IS NOT NULL AND [TipoRegistro]=N'Evolucion')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_HorariosMedicos_HorarioActivo]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_HorariosMedicos_HorarioActivo] ON [dbo].[HorariosMedicos]
(
	[EmpleadoId] ASC,
	[DiaSemana] ASC,
	[HoraInicio] ASC,
	[HoraFin] ASC
)
WHERE ([Activo]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Mov_Inventario]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Mov_Inventario] ON [dbo].[MovimientosInventario]
(
	[InventarioId] ASC
)
INCLUDE([TipoMovimiento],[Cantidad]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_Mov_SalidaVenta_Articulo]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Mov_SalidaVenta_Articulo] ON [dbo].[MovimientosInventario]
(
	[ArticulosVentasId] ASC
)
WHERE ([TipoMovimiento]=N'SalidaVenta' AND [ArticulosVentasId] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
/****** Object:  Index [UX_Pacientes_Identificacion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Pacientes_Identificacion] ON [dbo].[Pacientes]
(
	[Numero_Identificacion] ASC
)
WHERE ([Numero_Identificacion] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_PacEnf_Enfermedad]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_PacEnf_Enfermedad] ON [dbo].[PacientesEnfermedades]
(
	[EnfermedadId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_PacientesEnfermedades_EpisodioActivo]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_PacientesEnfermedades_EpisodioActivo] ON [dbo].[PacientesEnfermedades]
(
	[PacienteId] ASC,
	[EnfermedadId] ASC
)
WHERE ([Activa]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Reag_Cita_Fecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Reag_Cita_Fecha] ON [dbo].[ReagendamientosCitas]
(
	[CitaId] ASC,
	[FechaRegistro] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_RecomendacionesReposo_MedicoFecha]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_RecomendacionesReposo_MedicoFecha] ON [dbo].[RecomendacionesReposo]
(
	[EmpleadoId] ASC,
	[FechaRegistro] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_RegVis_Entrada]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_RegVis_Entrada] ON [dbo].[RegistroVisitas]
(
	[FechaHoraEntrada] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_RegVis_Visitante]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_RegVis_Visitante] ON [dbo].[RegistroVisitas]
(
	[VisitanteId] ASC,
	[FechaHoraEntrada] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_RegistroVisitas_VisitaActiva]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_RegistroVisitas_VisitaActiva] ON [dbo].[RegistroVisitas]
(
	[VisitanteId] ASC
)
WHERE ([FechaHoraSalida] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [IX_Seg_Origen]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE NONCLUSTERED INDEX [IX_Seg_Origen] ON [dbo].[SeguimientosCitas]
(
	[CitaOrigenId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
/****** Object:  Index [UX_Usuarios_Empleado]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Usuarios_Empleado] ON [dbo].[Usuarios]
(
	[EmpleadoId] ASC
)
WHERE ([EmpleadoId] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON
GO
/****** Object:  Index [UX_Ventas_NumeroFactura]    Script Date: 07/12/2026 01:01:52 p. m. ******/
CREATE UNIQUE NONCLUSTERED INDEX [UX_Ventas_NumeroFactura] ON [dbo].[Ventas]
(
	[NumeroFactura] ASC
)
WHERE ([NumeroFactura] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios] ADD  CONSTRAINT [DF_AbastecimientosHospitalarios_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[BitacoraAccesos] ADD  CONSTRAINT [DF_BitAcc_Fecha]  DEFAULT (sysdatetime()) FOR [FechaHora]
GO
ALTER TABLE [dbo].[BitacoraAuditoria] ADD  CONSTRAINT [DF_BitAud_Fecha]  DEFAULT (sysdatetime()) FOR [FechaHora]
GO
ALTER TABLE [dbo].[BitacoraErrores] ADD  CONSTRAINT [DF_BitErr_Resultado]  DEFAULT (N'Fallido') FOR [Resultado]
GO
ALTER TABLE [dbo].[BitacoraErrores] ADD  CONSTRAINT [DF_BitErr_Fecha]  DEFAULT (sysdatetime()) FOR [FechaHora]
GO
ALTER TABLE [dbo].[BitacoraNotificaciones] ADD  CONSTRAINT [DF_BitNot_Estado]  DEFAULT (N'Pendiente') FOR [EstadoEnvio]
GO
ALTER TABLE [dbo].[BitacoraNotificaciones] ADD  CONSTRAINT [DF_BitNot_Fecha]  DEFAULT (sysdatetime()) FOR [FechaHora]
GO
ALTER TABLE [dbo].[Citas] ADD  CONSTRAINT [DF_Citas_Tipo]  DEFAULT (N'Consulta') FOR [TipoCita]
GO
ALTER TABLE [dbo].[Citas] ADD  CONSTRAINT [DF_Citas_Estado]  DEFAULT (N'Programada') FOR [Estado]
GO
ALTER TABLE [dbo].[Citas] ADD  CONSTRAINT [DF_Citas_Control]  DEFAULT ((0)) FOR [RequiereControl]
GO
ALTER TABLE [dbo].[Citas] ADD  CONSTRAINT [DF_Citas_Registro]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[ClientePaciente] ADD  CONSTRAINT [DF__ClientePa__Fecha__778AC167]  DEFAULT (sysutcdatetime()) FOR [FechaAsociacion]
GO
ALTER TABLE [dbo].[Clientes] ADD  CONSTRAINT [DF_Clientes_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[Clientes] ADD  CONSTRAINT [DF__Clientes__FechaC__4D94879B]  DEFAULT (sysutcdatetime()) FOR [FechaCreacion]
GO
ALTER TABLE [dbo].[DetalleVentasClientes] ADD  CONSTRAINT [DF__DetalleVe__Fecha__531856C7]  DEFAULT (sysutcdatetime()) FOR [FechaVinculacion]
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] ADD  CONSTRAINT [DF_DisponibilidadMedicaSemanal_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] ADD  CONSTRAINT [DF_DisponibilidadMedicaSemanal_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[DocumentosEmergencias] ADD  CONSTRAINT [DF_DocumentosEmergencias_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[DocumentosEmergencias] ADD  CONSTRAINT [DF_DocumentosEmergencias_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[Empleados] ADD  CONSTRAINT [DF_Empleados_EsMedico]  DEFAULT ((0)) FOR [EsMedico]
GO
ALTER TABLE [dbo].[Empleados] ADD  CONSTRAINT [DF_Empleados_Ingreso]  DEFAULT (CONVERT([date],sysdatetime())) FOR [FechaIngreso]
GO
ALTER TABLE [dbo].[Empleados] ADD  CONSTRAINT [DF_Empleados_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[Enfermedades] ADD  CONSTRAINT [DF_Enfermedades_Activa]  DEFAULT ((1)) FOR [Activa]
GO
ALTER TABLE [dbo].[HistorialEstadosCitas] ADD  CONSTRAINT [DF_HistorialEstadosCitas_Fecha]  DEFAULT (sysdatetime()) FOR [FechaHora]
GO
ALTER TABLE [dbo].[HistorialMedico] ADD  CONSTRAINT [DF_Historial_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[HorariosMedicos] ADD  CONSTRAINT [DF_HorariosMedicos_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[HorariosMedicos] ADD  CONSTRAINT [DF_HorariosMedicos_FechaRegistro]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[Inventario] ADD  CONSTRAINT [DF_Inventario_StockMin]  DEFAULT ((0)) FOR [StockMinimo]
GO
ALTER TABLE [dbo].[Inventario] ADD  CONSTRAINT [DF_Inventario_Precio]  DEFAULT ((0)) FOR [PrecioVenta]
GO
ALTER TABLE [dbo].[Inventario] ADD  CONSTRAINT [DF_Inventario_Vendible]  DEFAULT ((1)) FOR [Vendible]
GO
ALTER TABLE [dbo].[Inventario] ADD  CONSTRAINT [DF_Inventario_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[Medicacion] ADD  CONSTRAINT [DF_Medicacion_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[Medicamentos] ADD  CONSTRAINT [DF_Medicamentos_Receta]  DEFAULT ((0)) FOR [Requiere_Receta]
GO
ALTER TABLE [dbo].[Medicamentos] ADD  CONSTRAINT [DF_Medicamentos_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[MovimientosInventario] ADD  CONSTRAINT [DF_Mov_Fecha]  DEFAULT (sysdatetime()) FOR [FechaHora]
GO
ALTER TABLE [dbo].[Nacimientos] ADD  CONSTRAINT [DF_Nacimientos_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[Nacimientos] ADD  CONSTRAINT [DF_Nacimientos_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[Pacientes] ADD  CONSTRAINT [DF_Pacientes_TipoSangre]  DEFAULT (N'ND') FOR [TipoSangre]
GO
ALTER TABLE [dbo].[Pacientes] ADD  CONSTRAINT [DF_Pacientes_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[Pacientes] ADD  CONSTRAINT [DF_Pacientes_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[PacientesEnfermedades] ADD  CONSTRAINT [DF_PacEnf_Fecha]  DEFAULT (CONVERT([date],sysdatetime())) FOR [FechaIdentificacion]
GO
ALTER TABLE [dbo].[PacientesEnfermedades] ADD  CONSTRAINT [DF_PacEnf_Activa]  DEFAULT ((1)) FOR [Activa]
GO
ALTER TABLE [dbo].[Permisos] ADD  CONSTRAINT [DF__Permisos__FechaC__6B24EA82]  DEFAULT (sysutcdatetime()) FOR [FechaCreacion]
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios] ADD  CONSTRAINT [DF_ProveedoresHospitalarios_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios] ADD  CONSTRAINT [DF_ProveedoresHospitalarios_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[ProveedorProductos] ADD  CONSTRAINT [DF_ProveedorProductos_Fecha]  DEFAULT (sysdatetime()) FOR [FechaVinculacion]
GO
ALTER TABLE [dbo].[ReagendamientosCitas] ADD  CONSTRAINT [DF_Reag_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[RecomendacionesReposo] ADD  CONSTRAINT [DF_RecomendacionesReposo_Fecha]  DEFAULT (sysdatetime()) FOR [FechaRegistro]
GO
ALTER TABLE [dbo].[RegistroVisitas] ADD  CONSTRAINT [DF_RegistroVisitas_Entrada]  DEFAULT (sysdatetime()) FOR [FechaHoraEntrada]
GO
ALTER TABLE [dbo].[Roles] ADD  CONSTRAINT [DF_Roles_Creado]  DEFAULT (sysutcdatetime()) FOR [FechaCreacion]
GO
ALTER TABLE [dbo].[Roles] ADD  CONSTRAINT [DF_Roles_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[RolPermiso] ADD  CONSTRAINT [DF__RolPermis__Fecha__123EB7A3]  DEFAULT (sysutcdatetime()) FOR [FechaAsignacion]
GO
ALTER TABLE [dbo].[UsuarioCliente] ADD  CONSTRAINT [DF_UsuarioCliente_Fecha]  DEFAULT (sysutcdatetime()) FOR [FechaAsociacion]
GO
ALTER TABLE [dbo].[UsuarioRol] ADD  CONSTRAINT [DF__UsuarioRo__Fecha__607251E5]  DEFAULT (sysutcdatetime()) FOR [FechaAsignacion]
GO
ALTER TABLE [dbo].[Usuarios] ADD  CONSTRAINT [DF_Usuarios_Intentos]  DEFAULT ((0)) FOR [IntentosFallidos]
GO
ALTER TABLE [dbo].[Usuarios] ADD  CONSTRAINT [DF_Usuarios_Activo]  DEFAULT ((1)) FOR [Activo]
GO
ALTER TABLE [dbo].[Usuarios] ADD  CONSTRAINT [DF_Usuarios_Created]  DEFAULT (sysutcdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [dbo].[Ventas] ADD  CONSTRAINT [DF_Ventas_Fecha]  DEFAULT (sysdatetime()) FOR [Fecha_Venta]
GO
ALTER TABLE [dbo].[Ventas] ADD  CONSTRAINT [DF_Ventas_Estado]  DEFAULT (N'Pendiente') FOR [Estado]
GO
ALTER TABLE [dbo].[Ventas] ADD  CONSTRAINT [DF_Ventas_Desc]  DEFAULT ((0)) FOR [DescuentoPct]
GO
ALTER TABLE [dbo].[Ventas] ADD  CONSTRAINT [DF_Ventas_IVA]  DEFAULT ((0)) FOR [ImpuestoPct]
GO
ALTER TABLE [dbo].[Ventas] ADD  CONSTRAINT [DF_Ventas_Origen]  DEFAULT (N'Presencial') FOR [Origen]
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios]  WITH CHECK ADD  CONSTRAINT [FK_AbastecimientosHospitalarios_Movimiento] FOREIGN KEY([MovimientoId])
REFERENCES [dbo].[MovimientosInventario] ([MovimientoId])
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios] CHECK CONSTRAINT [FK_AbastecimientosHospitalarios_Movimiento]
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios]  WITH CHECK ADD  CONSTRAINT [FK_AbastecimientosHospitalarios_ProductoProveedor] FOREIGN KEY([ProveedorId], [InventarioId])
REFERENCES [dbo].[ProveedorProductos] ([ProveedorId], [InventarioId])
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios] CHECK CONSTRAINT [FK_AbastecimientosHospitalarios_ProductoProveedor]
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios]  WITH CHECK ADD  CONSTRAINT [FK_AbastecimientosHospitalarios_Usuario] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios] CHECK CONSTRAINT [FK_AbastecimientosHospitalarios_Usuario]
GO
ALTER TABLE [dbo].[ArticulosVentas]  WITH CHECK ADD  CONSTRAINT [FK_ArticulosVentas_Inventario] FOREIGN KEY([InventarioId])
REFERENCES [dbo].[Inventario] ([InventarioId])
GO
ALTER TABLE [dbo].[ArticulosVentas] CHECK CONSTRAINT [FK_ArticulosVentas_Inventario]
GO
ALTER TABLE [dbo].[ArticulosVentas]  WITH CHECK ADD  CONSTRAINT [FK_ArticulosVentas_Ventas] FOREIGN KEY([VentaId])
REFERENCES [dbo].[Ventas] ([VentaId])
GO
ALTER TABLE [dbo].[ArticulosVentas] CHECK CONSTRAINT [FK_ArticulosVentas_Ventas]
GO
ALTER TABLE [dbo].[BitacoraNotificaciones]  WITH CHECK ADD  CONSTRAINT [FK_BitNot_UsuarioDestino] FOREIGN KEY([UsuarioDestinoId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[BitacoraNotificaciones] CHECK CONSTRAINT [FK_BitNot_UsuarioDestino]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [FK_Citas_Empleados] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [FK_Citas_Empleados]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [FK_Citas_Enfermedades] FOREIGN KEY([EnfermedadId])
REFERENCES [dbo].[Enfermedades] ([EnfermedadId])
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [FK_Citas_Enfermedades]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [FK_Citas_Pacientes] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [FK_Citas_Pacientes]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [FK_Citas_Usuarios] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [FK_Citas_Usuarios]
GO
ALTER TABLE [dbo].[ClientePaciente]  WITH CHECK ADD  CONSTRAINT [FK_ClientePaciente_Cliente] FOREIGN KEY([ClienteId])
REFERENCES [dbo].[Clientes] ([ClienteId])
GO
ALTER TABLE [dbo].[ClientePaciente] CHECK CONSTRAINT [FK_ClientePaciente_Cliente]
GO
ALTER TABLE [dbo].[ClientePaciente]  WITH CHECK ADD  CONSTRAINT [FK_ClientePaciente_Paciente] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[ClientePaciente] CHECK CONSTRAINT [FK_ClientePaciente_Paciente]
GO
ALTER TABLE [dbo].[DetalleVentasClientes]  WITH CHECK ADD  CONSTRAINT [FK_DetVentaCliente_Cliente] FOREIGN KEY([ClienteId])
REFERENCES [dbo].[Clientes] ([ClienteId])
GO
ALTER TABLE [dbo].[DetalleVentasClientes] CHECK CONSTRAINT [FK_DetVentaCliente_Cliente]
GO
ALTER TABLE [dbo].[DetalleVentasClientes]  WITH CHECK ADD  CONSTRAINT [FK_DetVentaCliente_Venta] FOREIGN KEY([VentaId])
REFERENCES [dbo].[Ventas] ([VentaId])
GO
ALTER TABLE [dbo].[DetalleVentasClientes] CHECK CONSTRAINT [FK_DetVentaCliente_Venta]
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal]  WITH CHECK ADD  CONSTRAINT [FK_DisponibilidadMedicaSemanal_Empleados] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] CHECK CONSTRAINT [FK_DisponibilidadMedicaSemanal_Empleados]
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal]  WITH CHECK ADD  CONSTRAINT [FK_DisponibilidadMedicaSemanal_Usuarios] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] CHECK CONSTRAINT [FK_DisponibilidadMedicaSemanal_Usuarios]
GO
ALTER TABLE [dbo].[DocumentosEmergencias]  WITH CHECK ADD  CONSTRAINT [FK_DocumentosEmergencias_Citas] FOREIGN KEY([CitaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[DocumentosEmergencias] CHECK CONSTRAINT [FK_DocumentosEmergencias_Citas]
GO
ALTER TABLE [dbo].[DocumentosEmergencias]  WITH CHECK ADD  CONSTRAINT [FK_DocumentosEmergencias_Usuarios] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[DocumentosEmergencias] CHECK CONSTRAINT [FK_DocumentosEmergencias_Usuarios]
GO
ALTER TABLE [dbo].[Empleados]  WITH CHECK ADD  CONSTRAINT [FK_Empleados_Pacientes] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[Empleados] CHECK CONSTRAINT [FK_Empleados_Pacientes]
GO
ALTER TABLE [dbo].[HistorialEstadosCitas]  WITH CHECK ADD  CONSTRAINT [FK_HistorialEstadosCitas_Citas] FOREIGN KEY([CitaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[HistorialEstadosCitas] CHECK CONSTRAINT [FK_HistorialEstadosCitas_Citas]
GO
ALTER TABLE [dbo].[HistorialEstadosCitas]  WITH CHECK ADD  CONSTRAINT [FK_HistorialEstadosCitas_Usuarios] FOREIGN KEY([UsuarioId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[HistorialEstadosCitas] CHECK CONSTRAINT [FK_HistorialEstadosCitas_Usuarios]
GO
ALTER TABLE [dbo].[HistorialMedico]  WITH CHECK ADD  CONSTRAINT [FK_Historial_Citas] FOREIGN KEY([CitaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[HistorialMedico] CHECK CONSTRAINT [FK_Historial_Citas]
GO
ALTER TABLE [dbo].[HistorialMedico]  WITH CHECK ADD  CONSTRAINT [FK_Historial_Nacimientos] FOREIGN KEY([NacimientoId])
REFERENCES [dbo].[Nacimientos] ([NacimientoId])
GO
ALTER TABLE [dbo].[HistorialMedico] CHECK CONSTRAINT [FK_Historial_Nacimientos]
GO
ALTER TABLE [dbo].[HistorialMedico]  WITH CHECK ADD  CONSTRAINT [FK_Historial_Pacientes] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[HistorialMedico] CHECK CONSTRAINT [FK_Historial_Pacientes]
GO
ALTER TABLE [dbo].[HorariosMedicos]  WITH CHECK ADD  CONSTRAINT [FK_HorariosMedicos_Empleados] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[HorariosMedicos] CHECK CONSTRAINT [FK_HorariosMedicos_Empleados]
GO
ALTER TABLE [dbo].[Medicacion]  WITH CHECK ADD  CONSTRAINT [FK_Medicacion_Enfermedades] FOREIGN KEY([EnfermedadId])
REFERENCES [dbo].[Enfermedades] ([EnfermedadId])
GO
ALTER TABLE [dbo].[Medicacion] CHECK CONSTRAINT [FK_Medicacion_Enfermedades]
GO
ALTER TABLE [dbo].[Medicacion]  WITH CHECK ADD  CONSTRAINT [FK_Medicacion_Medicamentos] FOREIGN KEY([MedicamentoId])
REFERENCES [dbo].[Medicamentos] ([MedicamentoId])
GO
ALTER TABLE [dbo].[Medicacion] CHECK CONSTRAINT [FK_Medicacion_Medicamentos]
GO
ALTER TABLE [dbo].[Medicamentos]  WITH CHECK ADD  CONSTRAINT [FK_Medicamentos_Inventario] FOREIGN KEY([InventarioId])
REFERENCES [dbo].[Inventario] ([InventarioId])
GO
ALTER TABLE [dbo].[Medicamentos] CHECK CONSTRAINT [FK_Medicamentos_Inventario]
GO
ALTER TABLE [dbo].[MovimientosInventario]  WITH CHECK ADD  CONSTRAINT [FK_Mov_Articulos] FOREIGN KEY([ArticulosVentasId])
REFERENCES [dbo].[ArticulosVentas] ([ArticulosVentasId])
GO
ALTER TABLE [dbo].[MovimientosInventario] CHECK CONSTRAINT [FK_Mov_Articulos]
GO
ALTER TABLE [dbo].[MovimientosInventario]  WITH CHECK ADD  CONSTRAINT [FK_Mov_Inventario] FOREIGN KEY([InventarioId])
REFERENCES [dbo].[Inventario] ([InventarioId])
GO
ALTER TABLE [dbo].[MovimientosInventario] CHECK CONSTRAINT [FK_Mov_Inventario]
GO
ALTER TABLE [dbo].[MovimientosInventario]  WITH CHECK ADD  CONSTRAINT [FK_Mov_Usuarios] FOREIGN KEY([UsuarioId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[MovimientosInventario] CHECK CONSTRAINT [FK_Mov_Usuarios]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [FK_Nacimientos_Bebe] FOREIGN KEY([BebePacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [FK_Nacimientos_Bebe]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [FK_Nacimientos_Madre] FOREIGN KEY([MadrePacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [FK_Nacimientos_Madre]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [FK_Nacimientos_Medico] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [FK_Nacimientos_Medico]
GO
ALTER TABLE [dbo].[PacientesEnfermedades]  WITH CHECK ADD  CONSTRAINT [FK_PacEnf_Enfermedades] FOREIGN KEY([EnfermedadId])
REFERENCES [dbo].[Enfermedades] ([EnfermedadId])
GO
ALTER TABLE [dbo].[PacientesEnfermedades] CHECK CONSTRAINT [FK_PacEnf_Enfermedades]
GO
ALTER TABLE [dbo].[PacientesEnfermedades]  WITH CHECK ADD  CONSTRAINT [FK_PacEnf_Pacientes] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[PacientesEnfermedades] CHECK CONSTRAINT [FK_PacEnf_Pacientes]
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios]  WITH CHECK ADD  CONSTRAINT [FK_ProveedoresHospitalarios_Usuarios] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios] CHECK CONSTRAINT [FK_ProveedoresHospitalarios_Usuarios]
GO
ALTER TABLE [dbo].[ProveedorProductos]  WITH CHECK ADD  CONSTRAINT [FK_ProveedorProductos_Inventario] FOREIGN KEY([InventarioId])
REFERENCES [dbo].[Inventario] ([InventarioId])
GO
ALTER TABLE [dbo].[ProveedorProductos] CHECK CONSTRAINT [FK_ProveedorProductos_Inventario]
GO
ALTER TABLE [dbo].[ProveedorProductos]  WITH CHECK ADD  CONSTRAINT [FK_ProveedorProductos_Proveedor] FOREIGN KEY([ProveedorId])
REFERENCES [dbo].[ProveedoresHospitalarios] ([ProveedorId])
GO
ALTER TABLE [dbo].[ProveedorProductos] CHECK CONSTRAINT [FK_ProveedorProductos_Proveedor]
GO
ALTER TABLE [dbo].[ProveedorProductos]  WITH CHECK ADD  CONSTRAINT [FK_ProveedorProductos_Usuario] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[ProveedorProductos] CHECK CONSTRAINT [FK_ProveedorProductos_Usuario]
GO
ALTER TABLE [dbo].[ReagendamientosCitas]  WITH CHECK ADD  CONSTRAINT [FK_Reag_Cita] FOREIGN KEY([CitaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[ReagendamientosCitas] CHECK CONSTRAINT [FK_Reag_Cita]
GO
ALTER TABLE [dbo].[ReagendamientosCitas]  WITH CHECK ADD  CONSTRAINT [FK_Reag_Prioritaria] FOREIGN KEY([CitaPrioritariaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[ReagendamientosCitas] CHECK CONSTRAINT [FK_Reag_Prioritaria]
GO
ALTER TABLE [dbo].[ReagendamientosCitas]  WITH CHECK ADD  CONSTRAINT [FK_Reag_Usuario] FOREIGN KEY([UsuarioId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[ReagendamientosCitas] CHECK CONSTRAINT [FK_Reag_Usuario]
GO
ALTER TABLE [dbo].[Recetas]  WITH CHECK ADD  CONSTRAINT [FK_Recetas_Citas] FOREIGN KEY([CitaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[Recetas] CHECK CONSTRAINT [FK_Recetas_Citas]
GO
ALTER TABLE [dbo].[Recetas]  WITH CHECK ADD  CONSTRAINT [FK_Recetas_Medicamentos] FOREIGN KEY([MedicamentoId])
REFERENCES [dbo].[Medicamentos] ([MedicamentoId])
GO
ALTER TABLE [dbo].[Recetas] CHECK CONSTRAINT [FK_Recetas_Medicamentos]
GO
ALTER TABLE [dbo].[RecomendacionesReposo]  WITH CHECK ADD  CONSTRAINT [FK_RecomendacionesReposo_Citas] FOREIGN KEY([CitaId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[RecomendacionesReposo] CHECK CONSTRAINT [FK_RecomendacionesReposo_Citas]
GO
ALTER TABLE [dbo].[RecomendacionesReposo]  WITH CHECK ADD  CONSTRAINT [FK_RecomendacionesReposo_Empleado] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[RecomendacionesReposo] CHECK CONSTRAINT [FK_RecomendacionesReposo_Empleado]
GO
ALTER TABLE [dbo].[RecomendacionesReposo]  WITH CHECK ADD  CONSTRAINT [FK_RecomendacionesReposo_Paciente] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[RecomendacionesReposo] CHECK CONSTRAINT [FK_RecomendacionesReposo_Paciente]
GO
ALTER TABLE [dbo].[RecomendacionesReposo]  WITH CHECK ADD  CONSTRAINT [FK_RecomendacionesReposo_Usuario] FOREIGN KEY([UsuarioRegistroId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[RecomendacionesReposo] CHECK CONSTRAINT [FK_RecomendacionesReposo_Usuario]
GO
ALTER TABLE [dbo].[RegistroVisitas]  WITH CHECK ADD  CONSTRAINT [FK_RegVis_Pacientes] FOREIGN KEY([PacienteId])
REFERENCES [dbo].[Pacientes] ([PacienteId])
GO
ALTER TABLE [dbo].[RegistroVisitas] CHECK CONSTRAINT [FK_RegVis_Pacientes]
GO
ALTER TABLE [dbo].[RegistroVisitas]  WITH CHECK ADD  CONSTRAINT [FK_RegVis_UsuarioEntrada] FOREIGN KEY([UsuarioEntradaId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[RegistroVisitas] CHECK CONSTRAINT [FK_RegVis_UsuarioEntrada]
GO
ALTER TABLE [dbo].[RegistroVisitas]  WITH CHECK ADD  CONSTRAINT [FK_RegVis_UsuarioSalida] FOREIGN KEY([UsuarioSalidaId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[RegistroVisitas] CHECK CONSTRAINT [FK_RegVis_UsuarioSalida]
GO
ALTER TABLE [dbo].[RegistroVisitas]  WITH CHECK ADD  CONSTRAINT [FK_RegVis_Visitantes] FOREIGN KEY([VisitanteId])
REFERENCES [dbo].[Visitantes] ([VisitanteId])
GO
ALTER TABLE [dbo].[RegistroVisitas] CHECK CONSTRAINT [FK_RegVis_Visitantes]
GO
ALTER TABLE [dbo].[RolPermiso]  WITH CHECK ADD  CONSTRAINT [FK_RolPermiso_Permiso] FOREIGN KEY([PermisoId])
REFERENCES [dbo].[Permisos] ([PermisoId])
GO
ALTER TABLE [dbo].[RolPermiso] CHECK CONSTRAINT [FK_RolPermiso_Permiso]
GO
ALTER TABLE [dbo].[RolPermiso]  WITH CHECK ADD  CONSTRAINT [FK_RolPermiso_Rol] FOREIGN KEY([RolId])
REFERENCES [dbo].[Roles] ([RolId])
GO
ALTER TABLE [dbo].[RolPermiso] CHECK CONSTRAINT [FK_RolPermiso_Rol]
GO
ALTER TABLE [dbo].[SeguimientosCitas]  WITH CHECK ADD  CONSTRAINT [FK_Seg_Origen] FOREIGN KEY([CitaOrigenId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[SeguimientosCitas] CHECK CONSTRAINT [FK_Seg_Origen]
GO
ALTER TABLE [dbo].[SeguimientosCitas]  WITH CHECK ADD  CONSTRAINT [FK_Seg_Seguimiento] FOREIGN KEY([CitaSeguimientoId])
REFERENCES [dbo].[Citas] ([CitaId])
GO
ALTER TABLE [dbo].[SeguimientosCitas] CHECK CONSTRAINT [FK_Seg_Seguimiento]
GO
ALTER TABLE [dbo].[UsuarioCliente]  WITH CHECK ADD  CONSTRAINT [FK_UsuarioCliente_Cliente] FOREIGN KEY([ClienteId])
REFERENCES [dbo].[Clientes] ([ClienteId])
GO
ALTER TABLE [dbo].[UsuarioCliente] CHECK CONSTRAINT [FK_UsuarioCliente_Cliente]
GO
ALTER TABLE [dbo].[UsuarioCliente]  WITH CHECK ADD  CONSTRAINT [FK_UsuarioCliente_Usuario] FOREIGN KEY([UsuarioId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[UsuarioCliente] CHECK CONSTRAINT [FK_UsuarioCliente_Usuario]
GO
ALTER TABLE [dbo].[UsuarioRol]  WITH CHECK ADD  CONSTRAINT [FK_UsuarioRol_Rol] FOREIGN KEY([RolId])
REFERENCES [dbo].[Roles] ([RolId])
GO
ALTER TABLE [dbo].[UsuarioRol] CHECK CONSTRAINT [FK_UsuarioRol_Rol]
GO
ALTER TABLE [dbo].[UsuarioRol]  WITH CHECK ADD  CONSTRAINT [FK_UsuarioRol_Usuario] FOREIGN KEY([UsuarioId])
REFERENCES [dbo].[Usuarios] ([UsuarioId])
GO
ALTER TABLE [dbo].[UsuarioRol] CHECK CONSTRAINT [FK_UsuarioRol_Usuario]
GO
ALTER TABLE [dbo].[Usuarios]  WITH CHECK ADD  CONSTRAINT [FK_Usuarios_Empleados] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[Usuarios] CHECK CONSTRAINT [FK_Usuarios_Empleados]
GO
ALTER TABLE [dbo].[Ventas]  WITH CHECK ADD  CONSTRAINT [FK_Ventas_Empleados] FOREIGN KEY([EmpleadoId])
REFERENCES [dbo].[Empleados] ([EmpleadoId])
GO
ALTER TABLE [dbo].[Ventas] CHECK CONSTRAINT [FK_Ventas_Empleados]
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios]  WITH CHECK ADD  CONSTRAINT [CK_AbastecimientosHospitalarios_Cantidad] CHECK  (([Cantidad]>(0)))
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios] CHECK CONSTRAINT [CK_AbastecimientosHospitalarios_Cantidad]
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios]  WITH CHECK ADD  CONSTRAINT [CK_AbastecimientosHospitalarios_Costo] CHECK  (([CostoUnitario]>=(0)))
GO
ALTER TABLE [dbo].[AbastecimientosHospitalarios] CHECK CONSTRAINT [CK_AbastecimientosHospitalarios_Costo]
GO
ALTER TABLE [dbo].[ArticulosVentas]  WITH CHECK ADD  CONSTRAINT [CK_ArticulosVentas_Cant] CHECK  (([Cantidad]>(0)))
GO
ALTER TABLE [dbo].[ArticulosVentas] CHECK CONSTRAINT [CK_ArticulosVentas_Cant]
GO
ALTER TABLE [dbo].[ArticulosVentas]  WITH CHECK ADD  CONSTRAINT [CK_ArticulosVentas_Precio] CHECK  (([Precio_Unitario]>=(0)))
GO
ALTER TABLE [dbo].[ArticulosVentas] CHECK CONSTRAINT [CK_ArticulosVentas_Precio]
GO
ALTER TABLE [dbo].[BitacoraAccesos]  WITH CHECK ADD  CONSTRAINT [CK_BitAcc_Accion] CHECK  ((len(ltrim(rtrim([Accion])))>(0)))
GO
ALTER TABLE [dbo].[BitacoraAccesos] CHECK CONSTRAINT [CK_BitAcc_Accion]
GO
ALTER TABLE [dbo].[BitacoraAccesos]  WITH CHECK ADD  CONSTRAINT [CK_BitAcc_Resultado] CHECK  ((len(ltrim(rtrim([Resultado])))>(0)))
GO
ALTER TABLE [dbo].[BitacoraAccesos] CHECK CONSTRAINT [CK_BitAcc_Resultado]
GO
ALTER TABLE [dbo].[BitacoraNotificaciones]  WITH CHECK ADD  CONSTRAINT [CK_BitNot_Estado] CHECK  (([EstadoEnvio]=N'Fallida' OR [EstadoEnvio]=N'Enviada' OR [EstadoEnvio]=N'Pendiente'))
GO
ALTER TABLE [dbo].[BitacoraNotificaciones] CHECK CONSTRAINT [CK_BitNot_Estado]
GO
ALTER TABLE [dbo].[BitacoraNotificaciones]  WITH CHECK ADD  CONSTRAINT [CK_BitNot_Mensaje] CHECK  ((len(ltrim(rtrim([Mensaje])))>(0)))
GO
ALTER TABLE [dbo].[BitacoraNotificaciones] CHECK CONSTRAINT [CK_BitNot_Mensaje]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Atendida] CHECK  (([Estado]<>N'Atendida' OR nullif(ltrim(rtrim(replace(replace(replace([Diagnostico],nchar((9)),N' '),nchar((10)),N' '),nchar((13)),N' '))),N'') IS NOT NULL))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Atendida]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Control] CHECK  (([RequiereControl]=(0) OR [FechaControlSugerida] IS NOT NULL AND ([HoraFinAtencion] IS NULL OR [FechaControlSugerida]>=CONVERT([date],[HoraFinAtencion]))))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Control]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_DatosEmergencia] CHECK  (([TipoCita]=N'Emergencia' OR [Triaje] IS NULL AND [DiagnosticoPreliminar] IS NULL AND [TratamientoEmergencia] IS NULL))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_DatosEmergencia]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_DiagnosticoPreliminar] CHECK  (([DiagnosticoPreliminar] IS NULL OR nullif(ltrim(rtrim(replace(replace(replace([DiagnosticoPreliminar],nchar((9)),N' '),nchar((10)),N' '),nchar((13)),N' '))),N'') IS NOT NULL))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_DiagnosticoPreliminar]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Estado] CHECK  (([Estado]=N'NoAsistio' OR [Estado]=N'Cancelada' OR [Estado]=N'Atendida' OR [Estado]=N'EnAtencion' OR [Estado]=N'EnEspera' OR [Estado]=N'Programada'))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Estado]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Motivo_NoVacio] CHECK  ((len(ltrim(rtrim([Motivo])))>(0)))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Motivo_NoVacio]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Tiempos] CHECK  ((([HoraInicioAtencion] IS NULL OR [HoraLlegada] IS NULL OR [HoraInicioAtencion]>=[HoraLlegada]) AND ([HoraFinAtencion] IS NULL OR [HoraInicioAtencion] IS NULL OR [HoraFinAtencion]>=[HoraInicioAtencion]) AND (NOT ([Estado]=N'Atendida' OR [Estado]=N'EnAtencion' OR [Estado]=N'EnEspera') OR [HoraLlegada] IS NOT NULL) AND (NOT ([Estado]=N'Atendida' OR [Estado]=N'EnAtencion') OR [HoraInicioAtencion] IS NOT NULL) AND ([Estado]<>N'Atendida' OR [HoraFinAtencion] IS NOT NULL)))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Tiempos]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Tipo] CHECK  (([TipoCita]=N'Emergencia' OR [TipoCita]=N'Revision' OR [TipoCita]=N'Consulta'))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Tipo]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_TratamientoEmergencia] CHECK  (([TratamientoEmergencia] IS NULL OR nullif(ltrim(rtrim(replace(replace(replace([TratamientoEmergencia],nchar((9)),N' '),nchar((10)),N' '),nchar((13)),N' '))),N'') IS NOT NULL))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_TratamientoEmergencia]
GO
ALTER TABLE [dbo].[Citas]  WITH CHECK ADD  CONSTRAINT [CK_Citas_Triaje] CHECK  (([Triaje] IS NULL OR ([Triaje]=N'Azul' OR [Triaje]=N'Verde' OR [Triaje]=N'Amarillo' OR [Triaje]=N'Naranja' OR [Triaje]=N'Rojo')))
GO
ALTER TABLE [dbo].[Citas] CHECK CONSTRAINT [CK_Citas_Triaje]
GO
ALTER TABLE [dbo].[Clientes]  WITH CHECK ADD  CONSTRAINT [CK_Clientes_Apellidos_NoVacios] CHECK  ((len(ltrim(rtrim([Apellidos])))>(0)))
GO
ALTER TABLE [dbo].[Clientes] CHECK CONSTRAINT [CK_Clientes_Apellidos_NoVacios]
GO
ALTER TABLE [dbo].[Clientes]  WITH CHECK ADD  CONSTRAINT [CK_Clientes_Identificacion_Digitos] CHECK  ((datalength([NumeroIdentificacion])>(0) AND NOT ([NumeroIdentificacion]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([NumeroIdentificacion])=datalength(rtrim([NumeroIdentificacion]))))
GO
ALTER TABLE [dbo].[Clientes] CHECK CONSTRAINT [CK_Clientes_Identificacion_Digitos]
GO
ALTER TABLE [dbo].[Clientes]  WITH CHECK ADD  CONSTRAINT [CK_Clientes_Nombre] CHECK  (([Nombre] IS NOT NULL AND [Apellidos] IS NOT NULL))
GO
ALTER TABLE [dbo].[Clientes] CHECK CONSTRAINT [CK_Clientes_Nombre]
GO
ALTER TABLE [dbo].[Clientes]  WITH CHECK ADD  CONSTRAINT [CK_Clientes_Nombre_NoVacio] CHECK  ((len(ltrim(rtrim([Nombre])))>(0)))
GO
ALTER TABLE [dbo].[Clientes] CHECK CONSTRAINT [CK_Clientes_Nombre_NoVacio]
GO
ALTER TABLE [dbo].[Clientes]  WITH CHECK ADD  CONSTRAINT [CK_Clientes_Telefono_Digitos] CHECK  ((datalength([Telefono])>(0) AND NOT ([Telefono]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([Telefono])=datalength(rtrim([Telefono]))))
GO
ALTER TABLE [dbo].[Clientes] CHECK CONSTRAINT [CK_Clientes_Telefono_Digitos]
GO
ALTER TABLE [dbo].[DetalleVentasClientes]  WITH CHECK ADD  CONSTRAINT [CK_DetVentaCliente_Identificacion] CHECK  (([IdentificacionFacturacion] IS NULL OR len(ltrim(rtrim([IdentificacionFacturacion])))>(0)))
GO
ALTER TABLE [dbo].[DetalleVentasClientes] CHECK CONSTRAINT [CK_DetVentaCliente_Identificacion]
GO
ALTER TABLE [dbo].[DetalleVentasClientes]  WITH CHECK ADD  CONSTRAINT [CK_DetVentaCliente_IdFact_Digitos] CHECK  (([IdentificacionFacturacion] IS NULL OR datalength([IdentificacionFacturacion])>(0) AND NOT ([IdentificacionFacturacion]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([IdentificacionFacturacion])=datalength(rtrim([IdentificacionFacturacion]))))
GO
ALTER TABLE [dbo].[DetalleVentasClientes] CHECK CONSTRAINT [CK_DetVentaCliente_IdFact_Digitos]
GO
ALTER TABLE [dbo].[DetalleVentasClientes]  WITH CHECK ADD  CONSTRAINT [CK_DetVentaCliente_Nombre] CHECK  ((len(ltrim(rtrim([NombreFacturacion])))>(0)))
GO
ALTER TABLE [dbo].[DetalleVentasClientes] CHECK CONSTRAINT [CK_DetVentaCliente_Nombre]
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal]  WITH CHECK ADD  CONSTRAINT [CK_DisponibilidadMedicaSemanal_Dia] CHECK  (([DiaSemana]>=(1) AND [DiaSemana]<=(7)))
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] CHECK CONSTRAINT [CK_DisponibilidadMedicaSemanal_Dia]
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal]  WITH CHECK ADD  CONSTRAINT [CK_DisponibilidadMedicaSemanal_Horas] CHECK  (([HoraInicio]<[HoraFin]))
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] CHECK CONSTRAINT [CK_DisponibilidadMedicaSemanal_Horas]
GO
ALTER TABLE [dbo].[DocumentosEmergencias]  WITH CHECK ADD  CONSTRAINT [CK_DocumentosEmergencias_Desactivacion] CHECK  (([Activo]=(1) AND [MotivoDesactivacion] IS NULL OR [Activo]=(0) AND [MotivoDesactivacion] IS NOT NULL AND len(ltrim(rtrim([MotivoDesactivacion])))>(0)))
GO
ALTER TABLE [dbo].[DocumentosEmergencias] CHECK CONSTRAINT [CK_DocumentosEmergencias_Desactivacion]
GO
ALTER TABLE [dbo].[DocumentosEmergencias]  WITH CHECK ADD  CONSTRAINT [CK_DocumentosEmergencias_Nombre] CHECK  ((len(ltrim(rtrim([NombreArchivo])))>(0)))
GO
ALTER TABLE [dbo].[DocumentosEmergencias] CHECK CONSTRAINT [CK_DocumentosEmergencias_Nombre]
GO
ALTER TABLE [dbo].[DocumentosEmergencias]  WITH CHECK ADD  CONSTRAINT [CK_DocumentosEmergencias_Tamano] CHECK  ((datalength([Contenido])>=(1) AND datalength([Contenido])<=(5242880)))
GO
ALTER TABLE [dbo].[DocumentosEmergencias] CHECK CONSTRAINT [CK_DocumentosEmergencias_Tamano]
GO
ALTER TABLE [dbo].[DocumentosEmergencias]  WITH CHECK ADD  CONSTRAINT [CK_DocumentosEmergencias_Tipo] CHECK  (([TipoContenido]=N'image/png' OR [TipoContenido]=N'image/jpeg' OR [TipoContenido]=N'application/pdf'))
GO
ALTER TABLE [dbo].[DocumentosEmergencias] CHECK CONSTRAINT [CK_DocumentosEmergencias_Tipo]
GO
ALTER TABLE [dbo].[Empleados]  WITH CHECK ADD  CONSTRAINT [CK_Empleados_Identificacion_Digitos] CHECK  ((datalength([Numero_Identificacion])>(0) AND NOT ([Numero_Identificacion]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([Numero_Identificacion])=datalength(rtrim([Numero_Identificacion]))))
GO
ALTER TABLE [dbo].[Empleados] CHECK CONSTRAINT [CK_Empleados_Identificacion_Digitos]
GO
ALTER TABLE [dbo].[Empleados]  WITH CHECK ADD  CONSTRAINT [CK_Empleados_Jornada] CHECK  (([EsMedico]=(0) OR [DuracionCitaMin] IS NOT NULL AND [DuracionCitaMin]>(0)))
GO
ALTER TABLE [dbo].[Empleados] CHECK CONSTRAINT [CK_Empleados_Jornada]
GO
ALTER TABLE [dbo].[Empleados]  WITH CHECK ADD  CONSTRAINT [CK_Empleados_Telefono_Digitos] CHECK  ((datalength([Telefono])>(0) AND NOT ([Telefono]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([Telefono])=datalength(rtrim([Telefono]))))
GO
ALTER TABLE [dbo].[Empleados] CHECK CONSTRAINT [CK_Empleados_Telefono_Digitos]
GO
ALTER TABLE [dbo].[HistorialEstadosCitas]  WITH CHECK ADD  CONSTRAINT [CK_HistorialEstadosCitas_Diferentes] CHECK  (([EstadoAnterior] IS NULL OR [EstadoAnterior]<>[EstadoNuevo]))
GO
ALTER TABLE [dbo].[HistorialEstadosCitas] CHECK CONSTRAINT [CK_HistorialEstadosCitas_Diferentes]
GO
ALTER TABLE [dbo].[HistorialEstadosCitas]  WITH CHECK ADD  CONSTRAINT [CK_HistorialEstadosCitas_Estados] CHECK  ((([EstadoNuevo]=N'NoAsistio' OR [EstadoNuevo]=N'Cancelada' OR [EstadoNuevo]=N'Atendida' OR [EstadoNuevo]=N'EnAtencion' OR [EstadoNuevo]=N'EnEspera' OR [EstadoNuevo]=N'Programada') AND ([EstadoAnterior] IS NULL OR ([EstadoAnterior]=N'NoAsistio' OR [EstadoAnterior]=N'Cancelada' OR [EstadoAnterior]=N'Atendida' OR [EstadoAnterior]=N'EnAtencion' OR [EstadoAnterior]=N'EnEspera' OR [EstadoAnterior]=N'Programada'))))
GO
ALTER TABLE [dbo].[HistorialEstadosCitas] CHECK CONSTRAINT [CK_HistorialEstadosCitas_Estados]
GO
ALTER TABLE [dbo].[HistorialMedico]  WITH CHECK ADD  CONSTRAINT [CK_Historial_Descripcion] CHECK  ((len(ltrim(rtrim([Descripcion])))>(0)))
GO
ALTER TABLE [dbo].[HistorialMedico] CHECK CONSTRAINT [CK_Historial_Descripcion]
GO
ALTER TABLE [dbo].[HistorialMedico]  WITH CHECK ADD  CONSTRAINT [CK_Historial_Origen] CHECK  (([CitaId] IS NOT NULL AND [NacimientoId] IS NULL OR [CitaId] IS NULL AND [NacimientoId] IS NOT NULL OR [CitaId] IS NULL AND [NacimientoId] IS NULL AND ([TipoRegistro]=N'Alergia' OR [TipoRegistro]=N'Antecedente')))
GO
ALTER TABLE [dbo].[HistorialMedico] CHECK CONSTRAINT [CK_Historial_Origen]
GO
ALTER TABLE [dbo].[HistorialMedico]  WITH CHECK ADD  CONSTRAINT [CK_Historial_Tipo] CHECK  (([TipoRegistro]=N'Cirugia' OR [TipoRegistro]=N'Alergia' OR [TipoRegistro]=N'Evolucion' OR [TipoRegistro]=N'Antecedente'))
GO
ALTER TABLE [dbo].[HistorialMedico] CHECK CONSTRAINT [CK_Historial_Tipo]
GO
ALTER TABLE [dbo].[HorariosMedicos]  WITH CHECK ADD  CONSTRAINT [CK_HorariosMedicos_DiaSemana] CHECK  (([DiaSemana]>=(1) AND [DiaSemana]<=(7)))
GO
ALTER TABLE [dbo].[HorariosMedicos] CHECK CONSTRAINT [CK_HorariosMedicos_DiaSemana]
GO
ALTER TABLE [dbo].[HorariosMedicos]  WITH CHECK ADD  CONSTRAINT [CK_HorariosMedicos_Horas] CHECK  (([HoraFin]>[HoraInicio]))
GO
ALTER TABLE [dbo].[HorariosMedicos] CHECK CONSTRAINT [CK_HorariosMedicos_Horas]
GO
ALTER TABLE [dbo].[Inventario]  WITH CHECK ADD  CONSTRAINT [CK_Inventario_Precio] CHECK  (([PrecioVenta]>=(0)))
GO
ALTER TABLE [dbo].[Inventario] CHECK CONSTRAINT [CK_Inventario_Precio]
GO
ALTER TABLE [dbo].[Inventario]  WITH CHECK ADD  CONSTRAINT [CK_Inventario_StockMin] CHECK  (([StockMinimo]>=(0)))
GO
ALTER TABLE [dbo].[Inventario] CHECK CONSTRAINT [CK_Inventario_StockMin]
GO
ALTER TABLE [dbo].[Medicacion]  WITH CHECK ADD  CONSTRAINT [CK_Medicacion_IntervaloHoras] CHECK  (([IntervaloHoras] IS NULL OR [IntervaloHoras]>(0)))
GO
ALTER TABLE [dbo].[Medicacion] CHECK CONSTRAINT [CK_Medicacion_IntervaloHoras]
GO
ALTER TABLE [dbo].[Medicamentos]  WITH CHECK ADD  CONSTRAINT [CK_Medicamentos_Frecuencia] CHECK  (([FrecuenciaHoras] IS NULL OR [FrecuenciaHoras]>(0)))
GO
ALTER TABLE [dbo].[Medicamentos] CHECK CONSTRAINT [CK_Medicamentos_Frecuencia]
GO
ALTER TABLE [dbo].[MovimientosInventario]  WITH CHECK ADD  CONSTRAINT [CK_Mov_Cantidad] CHECK  (([Cantidad]>(0)))
GO
ALTER TABLE [dbo].[MovimientosInventario] CHECK CONSTRAINT [CK_Mov_Cantidad]
GO
ALTER TABLE [dbo].[MovimientosInventario]  WITH CHECK ADD  CONSTRAINT [CK_Mov_SalidaVenta_ArticuloObligatorio] CHECK  (([TipoMovimiento]<>N'SalidaVenta' OR [ArticulosVentasId] IS NOT NULL))
GO
ALTER TABLE [dbo].[MovimientosInventario] CHECK CONSTRAINT [CK_Mov_SalidaVenta_ArticuloObligatorio]
GO
ALTER TABLE [dbo].[MovimientosInventario]  WITH CHECK ADD  CONSTRAINT [CK_Mov_Tipo] CHECK  (([TipoMovimiento]=N'AjusteSalida' OR [TipoMovimiento]=N'AjusteEntrada' OR [TipoMovimiento]=N'SalidaUsoMedico' OR [TipoMovimiento]=N'SalidaVenta' OR [TipoMovimiento]=N'EntradaCompra'))
GO
ALTER TABLE [dbo].[MovimientosInventario] CHECK CONSTRAINT [CK_Mov_Tipo]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [CK_Nacimientos_Apgar] CHECK  ((([Apgar1Min] IS NULL OR [Apgar1Min]>=(0) AND [Apgar1Min]<=(10)) AND ([Apgar5Min] IS NULL OR [Apgar5Min]>=(0) AND [Apgar5Min]<=(10))))
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [CK_Nacimientos_Apgar]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [CK_Nacimientos_Gestacion] CHECK  (([Semanas_Gestacion] IS NULL OR [Semanas_Gestacion]>(0)))
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [CK_Nacimientos_Gestacion]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [CK_Nacimientos_Parto] CHECK  (([TipoParto]=N'Cesarea' OR [TipoParto]=N'Instrumental' OR [TipoParto]=N'Eutocico'))
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [CK_Nacimientos_Parto]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [CK_Nacimientos_Personas] CHECK  (([MadrePacienteId]<>[BebePacienteId]))
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [CK_Nacimientos_Personas]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [CK_Nacimientos_Peso] CHECK  (([Peso_en_Gramos] IS NULL OR [Peso_en_Gramos]>(0)))
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [CK_Nacimientos_Peso]
GO
ALTER TABLE [dbo].[Nacimientos]  WITH CHECK ADD  CONSTRAINT [CK_Nacimientos_Talla] CHECK  (([Talla_Centimetros] IS NULL OR [Talla_Centimetros]>(0)))
GO
ALTER TABLE [dbo].[Nacimientos] CHECK CONSTRAINT [CK_Nacimientos_Talla]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_ContactoEmergencia] CHECK  ((len(ltrim(rtrim([ContactoEmergencia])))>(0)))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_ContactoEmergencia]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_Correo] CHECK  (([Correo]=N'No determinado' OR [Correo] like N'%_@_%._%' AND NOT [Correo] like N'% %' AND NOT [Correo] like N'%@%@%'))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_Correo]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_Direccion_NoVacia] CHECK  ((len(ltrim(rtrim([Direccion])))>(0)))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_Direccion_NoVacia]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_FechaNacimiento] CHECK  (([Fecha_Nacimiento]<=CONVERT([date],sysdatetime())))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_FechaNacimiento]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_Genero] CHECK  (([Genero]=N'Indeterminado' OR [Genero]=N'Otro' OR [Genero]=N'Femenino' OR [Genero]=N'Masculino'))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_Genero]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_Identificacion_Digitos] CHECK  (([Numero_Identificacion] IS NULL OR datalength([Numero_Identificacion])>(0) AND NOT ([Numero_Identificacion]) collate Latin1_General_100_BIN2 like N'%[^0-9]%'))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_Identificacion_Digitos]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_Telefono_Digitos] CHECK  ((datalength([Numero_Telefono])>(0) AND NOT ([Numero_Telefono]) collate Latin1_General_100_BIN2 like N'%[^0-9]%'))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_Telefono_Digitos]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_TelefonoEmergencia_Digitos] CHECK  ((datalength([TelefonoEmergencia])>(0) AND NOT ([TelefonoEmergencia]) collate Latin1_General_100_BIN2 like N'%[^0-9]%'))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_TelefonoEmergencia_Digitos]
GO
ALTER TABLE [dbo].[Pacientes]  WITH CHECK ADD  CONSTRAINT [CK_Pacientes_TipoSangre] CHECK  (((([TipoSangre]) collate Latin1_General_100_BIN2=N'RHN' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'ND' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'O-' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'O+' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'AB-' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'AB+' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'B-' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'B+' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'A-' OR ([TipoSangre]) collate Latin1_General_100_BIN2=N'A+') AND datalength([TipoSangre])=datalength(rtrim([TipoSangre]))))
GO
ALTER TABLE [dbo].[Pacientes] CHECK CONSTRAINT [CK_Pacientes_TipoSangre]
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios]  WITH CHECK ADD  CONSTRAINT [CK_ProveedoresHospitalarios_Categoria] CHECK  (([Categoria]=N'Comercial' OR [Categoria]=N'Mixto' OR [Categoria]=N'Instrumentos' OR [Categoria]=N'Equipos' OR [Categoria]=N'Medicamentos'))
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios] CHECK CONSTRAINT [CK_ProveedoresHospitalarios_Categoria]
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios]  WITH CHECK ADD  CONSTRAINT [CK_ProveedoresHospitalarios_Nombre] CHECK  ((len(ltrim(rtrim([RazonSocial])))>=(3)))
GO
ALTER TABLE [dbo].[ProveedoresHospitalarios] CHECK CONSTRAINT [CK_ProveedoresHospitalarios_Nombre]
GO
ALTER TABLE [dbo].[ReagendamientosCitas]  WITH CHECK ADD  CONSTRAINT [CK_Reag_Diferentes] CHECK  (([FechaHoraAnterior]<>[FechaHoraNueva]))
GO
ALTER TABLE [dbo].[ReagendamientosCitas] CHECK CONSTRAINT [CK_Reag_Diferentes]
GO
ALTER TABLE [dbo].[ReagendamientosCitas]  WITH CHECK ADD  CONSTRAINT [CK_Reag_Motivo] CHECK  ((len(ltrim(rtrim([Motivo])))>(0)))
GO
ALTER TABLE [dbo].[ReagendamientosCitas] CHECK CONSTRAINT [CK_Reag_Motivo]
GO
ALTER TABLE [dbo].[ReagendamientosCitas]  WITH CHECK ADD  CONSTRAINT [CK_Reag_Prioridad] CHECK  (([CitaPrioritariaId] IS NULL OR [CitaPrioritariaId]<>[CitaId]))
GO
ALTER TABLE [dbo].[ReagendamientosCitas] CHECK CONSTRAINT [CK_Reag_Prioridad]
GO
ALTER TABLE [dbo].[Recetas]  WITH CHECK ADD  CONSTRAINT [CK_Recetas_Dosis] CHECK  ((len(ltrim(rtrim([Dosis])))>(0)))
GO
ALTER TABLE [dbo].[Recetas] CHECK CONSTRAINT [CK_Recetas_Dosis]
GO
ALTER TABLE [dbo].[Recetas]  WITH CHECK ADD  CONSTRAINT [CK_Recetas_DuracionDias] CHECK  (([DuracionDias]>(0)))
GO
ALTER TABLE [dbo].[Recetas] CHECK CONSTRAINT [CK_Recetas_DuracionDias]
GO
ALTER TABLE [dbo].[Recetas]  WITH CHECK ADD  CONSTRAINT [CK_Recetas_FrecuenciaHoras] CHECK  (([FrecuenciaHoras]>(0)))
GO
ALTER TABLE [dbo].[Recetas] CHECK CONSTRAINT [CK_Recetas_FrecuenciaHoras]
GO
ALTER TABLE [dbo].[RecomendacionesReposo]  WITH CHECK ADD  CONSTRAINT [CK_RecomendacionesReposo_Fechas] CHECK  (([FechaFin]>=[FechaInicio]))
GO
ALTER TABLE [dbo].[RecomendacionesReposo] CHECK CONSTRAINT [CK_RecomendacionesReposo_Fechas]
GO
ALTER TABLE [dbo].[RecomendacionesReposo]  WITH CHECK ADD  CONSTRAINT [CK_RecomendacionesReposo_Motivo] CHECK  ((len(ltrim(rtrim([Justificacion])))>=(10)))
GO
ALTER TABLE [dbo].[RecomendacionesReposo] CHECK CONSTRAINT [CK_RecomendacionesReposo_Motivo]
GO
ALTER TABLE [dbo].[RegistroVisitas]  WITH CHECK ADD  CONSTRAINT [CK_RegVis_Salida] CHECK  (([FechaHoraSalida] IS NULL OR [FechaHoraSalida]>=[FechaHoraEntrada]))
GO
ALTER TABLE [dbo].[RegistroVisitas] CHECK CONSTRAINT [CK_RegVis_Salida]
GO
ALTER TABLE [dbo].[SeguimientosCitas]  WITH CHECK ADD  CONSTRAINT [CK_Seg_Diferentes] CHECK  (([CitaOrigenId]<>[CitaSeguimientoId]))
GO
ALTER TABLE [dbo].[SeguimientosCitas] CHECK CONSTRAINT [CK_Seg_Diferentes]
GO
ALTER TABLE [dbo].[Usuarios]  WITH CHECK ADD  CONSTRAINT [CK_Usuarios_TienePasswordHash] CHECK  (([PasswordHashIdentity] IS NOT NULL OR [PasswordHash] IS NOT NULL AND [PasswordSalt] IS NOT NULL))
GO
ALTER TABLE [dbo].[Usuarios] CHECK CONSTRAINT [CK_Usuarios_TienePasswordHash]
GO
ALTER TABLE [dbo].[Ventas]  WITH CHECK ADD  CONSTRAINT [CK_Ventas_Estado] CHECK  (([Estado]=N'Anulada' OR [Estado]=N'Pagada' OR [Estado]=N'Pendiente'))
GO
ALTER TABLE [dbo].[Ventas] CHECK CONSTRAINT [CK_Ventas_Estado]
GO
ALTER TABLE [dbo].[Ventas]  WITH CHECK ADD  CONSTRAINT [CK_Ventas_Metodo] CHECK  (([MetodoPago] IS NULL OR ([MetodoPago]=N'Transferencia' OR [MetodoPago]=N'SINPE' OR [MetodoPago]=N'Tarjeta' OR [MetodoPago]=N'Efectivo')))
GO
ALTER TABLE [dbo].[Ventas] CHECK CONSTRAINT [CK_Ventas_Metodo]
GO
ALTER TABLE [dbo].[Ventas]  WITH CHECK ADD  CONSTRAINT [CK_Ventas_Origen] CHECK  (([Origen]=N'Presencial' AND [EmpleadoId] IS NOT NULL OR [Origen]=N'Portal' AND [EmpleadoId] IS NULL))
GO
ALTER TABLE [dbo].[Ventas] CHECK CONSTRAINT [CK_Ventas_Origen]
GO
ALTER TABLE [dbo].[Ventas]  WITH CHECK ADD  CONSTRAINT [CK_Ventas_Pagada] CHECK  (([Estado]<>N'Pagada' OR [NumeroFactura] IS NOT NULL AND [MetodoPago] IS NOT NULL AND [FechaFactura] IS NOT NULL))
GO
ALTER TABLE [dbo].[Ventas] CHECK CONSTRAINT [CK_Ventas_Pagada]
GO
ALTER TABLE [dbo].[Ventas]  WITH CHECK ADD  CONSTRAINT [CK_Ventas_Pct] CHECK  (([DescuentoPct]>=(0) AND [DescuentoPct]<=(100) AND ([ImpuestoPct]>=(0) AND [ImpuestoPct]<=(100))))
GO
ALTER TABLE [dbo].[Ventas] CHECK CONSTRAINT [CK_Ventas_Pct]
GO
ALTER TABLE [dbo].[Visitantes]  WITH CHECK ADD  CONSTRAINT [CK_Visitantes_Identificacion_Digitos] CHECK  ((datalength([NumeroIdentificacion])>(0) AND NOT ([NumeroIdentificacion]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([NumeroIdentificacion])=datalength(rtrim([NumeroIdentificacion]))))
GO
ALTER TABLE [dbo].[Visitantes] CHECK CONSTRAINT [CK_Visitantes_Identificacion_Digitos]
GO
ALTER TABLE [dbo].[Visitantes]  WITH CHECK ADD  CONSTRAINT [CK_Visitantes_Telefono_Digitos] CHECK  ((datalength([Telefono])>(0) AND NOT ([Telefono]) collate Latin1_General_100_BIN2 like N'%[^0-9]%' AND datalength([Telefono])=datalength(rtrim([Telefono]))))
GO
ALTER TABLE [dbo].[Visitantes] CHECK CONSTRAINT [CK_Visitantes_Telefono_Digitos]
GO
/****** Object:  StoredProcedure [dbo].[usp_ActualizarCitasVencidas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[usp_ActualizarCitasVencidas]
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @Ahora DATETIME2(7);
    DECLARE @Cantidad INT = 0;

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    DECLARE @CitasVencidas TABLE
    (
        CitaId INT PRIMARY KEY,
        FechaHoraProgramada DATETIME2(0)
    );

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION ActualizarCitasVencidas;
            SET @PuntoGuardado = 1;
        END;

        -- 2. OBTENER FECHA Y HORA ACTUAL.

        SET @Ahora = SYSDATETIME();

        -- 3. ACTUALIZAR CITAS VENCIDAS.
        -- Solamente consultas y revisiones programadas
        -- que no tengan registrada la llegada.

        UPDATE dbo.Citas
        SET Estado = N'NoAsistio'

        OUTPUT
            INSERTED.CitaId,
            INSERTED.Fecha_Hora
        INTO @CitasVencidas
        (
            CitaId,
            FechaHoraProgramada
        )

        WHERE Estado = N'Programada'
          AND TipoCita IN (N'Consulta', N'Revision')
          AND HoraLlegada IS NULL
          AND Fecha_Hora < @Ahora;

        SET @Cantidad = @@ROWCOUNT;

        -- 4. REGISTRAR AUDITORIA INDIVIDUAL.
        -- UsuarioId NULL identifica una operacion
        -- automatica del sistema.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        SELECT
            NULL,
            N'MARCAR_NO_ASISTIO_AUTOMATICO',
            N'Citas',
            CONVERT(NVARCHAR(100), CitaId),
            N'Estado=Programada; HoraLlegada=NULL',
            CONCAT(
                N'Estado=NoAsistio;',
                N' Motivo=Vencimiento de cita;',
                N' FechaHoraProgramada=',
                CONVERT(
                    NVARCHAR(30),
                    FechaHoraProgramada,
                    126
                ),
                N'; FechaHoraVerificacion=',
                CONVERT(NVARCHAR(30), @Ahora, 126)
            ),
            N'usp_ActualizarCitasVencidas'
        FROM @CitasVencidas;

        -- 5. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        -- 6. DEVOLVER RESULTADO.

        SELECT
            @Cantidad AS CitasActualizadas,
            @Ahora AS FechaHoraVerificacion;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            LEFT(ERROR_MESSAGE(), 2000);

        -- 7. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION ActualizarCitasVencidas;

        -- 8. REGISTRAR ERROR.

        IF @TransaccionPropia = 1
        BEGIN

            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                NULL,
                N'ACTUALIZAR_CITAS_VENCIDAS',
                N'usp_ActualizarCitasVencidas',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N'Fallido'
            );

        END;

        THROW;

    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_AsignarIdentificacionRecienNacido]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[usp_AsignarIdentificacionRecienNacido]
    @PacienteId INT,
    @NumeroIdentificacion NVARCHAR(25)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NumeroIdentificacion IS NULL
       OR DATALENGTH(@NumeroIdentificacion) = 0
       OR @NumeroIdentificacion COLLATE Latin1_General_100_BIN2 LIKE N'%[^0-9]%'
       OR DATALENGTH(@NumeroIdentificacion) <> DATALENGTH(RTRIM(@NumeroIdentificacion))
        THROW 51110, N'La identificacion oficial debe contener solo digitos.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.Pacientes AS p WITH (UPDLOCK, HOLDLOCK)
            JOIN dbo.Nacimientos AS n ON n.BebePacienteId = p.PacienteId
            WHERE p.PacienteId = @PacienteId
              AND p.Numero_Identificacion IS NULL
        )
            THROW 51111, N'El paciente no es un recien nacido pendiente de identificacion.', 1;

        UPDATE dbo.Pacientes
        SET Numero_Identificacion = @NumeroIdentificacion
        WHERE PacienteId = @PacienteId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
GRANT EXECUTE ON [dbo].[usp_AsignarIdentificacionRecienNacido] TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  StoredProcedure [dbo].[usp_BuscarExpedientesClinicos]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE
        [dbo].[usp_BuscarExpedientesClinicos]

        @TipoBusqueda NVARCHAR(20),
        @Buscar NVARCHAR(250)

    AS
    BEGIN

        SET NOCOUNT ON;

        DECLARE @UsuarioId INT =
            TRY_CONVERT(
                INT,
                SESSION_CONTEXT(N'UsuarioId')
            );

        BEGIN TRY

        -- VALIDAR USUARIO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 54810,
                N'No se ha identificado al usuario autenticado.',
                1;

        -- VALIDAR ROL.

        IF NOT EXISTS
        (
            SELECT 1

            FROM dbo.Usuarios AS u

            INNER JOIN dbo.UsuarioRol AS ur
                ON ur.UsuarioId = u.UsuarioId

            INNER JOIN dbo.Roles AS r
                ON r.RolId = ur.RolId

            LEFT JOIN dbo.Empleados AS e
                ON e.EmpleadoId = u.EmpleadoId

            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND r.Activo = 1

              AND
              (
                  r.Nombre_del_Rol = N'Administrador'

                  OR

                  (
                      r.Nombre_del_Rol = N'Medico'
                      AND e.Activo = 1
                      AND e.EsMedico = 1
                  )
              )
        )
            THROW 53093,
                N'El usuario no esta autorizado para buscar expedientes clinicos.',
                1;

        -- VALIDAR CRITERIO DE BUSQUEDA.

        IF @TipoBusqueda IS NULL
           OR @TipoBusqueda NOT IN
           (
               N'Nombre',
               N'Identificacion',
               N'IdPaciente',
               N'IdCita'
           )
            THROW 54811,
                N'El criterio de busqueda no es valido.',
                1;

        SET @Buscar =
            NULLIF(LTRIM(RTRIM(@Buscar)), N'');

        IF @Buscar IS NULL
            THROW 54812,
                N'Debe ingresar un valor para realizar la busqueda.',
                1;

        DECLARE @Id INT =
            TRY_CONVERT(INT, @Buscar);

        IF @TipoBusqueda IN
        (
            N'IdPaciente',
            N'IdCita'
        )
        AND
        (
            @Id IS NULL
            OR @Id <= 0
        )
            THROW 54813,
                N'Debe ingresar un identificador numerico valido.',
                1;

        -- AUDITORIA DE BUSQUEDA.
        -- No almacenar nombres ni identificaciones buscadas.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'BUSCAR_EXPEDIENTES_CLINICOS',
            N'Pacientes',
            NULL,
            NULL,
            CONCAT(
                N'Criterio de busqueda=',
                @TipoBusqueda
            ),
            N'usp_BuscarExpedientesClinicos'
        );

        -- OBTENER PACIENTES AUTORIZADOS.

        SELECT TOP (100)

            p.PacienteId,

            p.Numero_Identificacion
                AS NumeroIdentificacion,

            CONCAT(
                p.Nombre,
                N' ',
                p.Apellidos
            ) AS NombreCompleto,

            p.TipoSangre,

            cita.CitaId,

            cita.Fecha_Hora
                AS FechaUltimaCita,

            cita.Estado
                AS EstadoCita

        FROM dbo.Pacientes AS p

        INNER JOIN
            dbo.ufn_PacientesExpedienteAutorizados(
                @UsuarioId
            ) AS permiso

            ON permiso.PacienteId = p.PacienteId

        OUTER APPLY
        (
            SELECT TOP (1)
                c.CitaId,
                c.Fecha_Hora,
                c.Estado

            FROM dbo.Citas AS c

            WHERE c.PacienteId = p.PacienteId

              AND
              (
                  @TipoBusqueda <> N'IdCita'
                  OR c.CitaId = @Id
              )

            ORDER BY
                c.Fecha_Hora DESC,
                c.CitaId DESC

        ) AS cita

        WHERE
        (
            @TipoBusqueda = N'Nombre'

            AND CHARINDEX(
                @Buscar,
                CONCAT(
                    p.Nombre,
                    N' ',
                    p.Apellidos
                )
            ) > 0
        )

        OR
        (
            @TipoBusqueda = N'Identificacion'
            AND p.Numero_Identificacion = @Buscar
        )

        OR
        (
            @TipoBusqueda = N'IdPaciente'
            AND p.PacienteId = @Id
        )

        OR
        (
            @TipoBusqueda = N'IdCita'
            AND cita.CitaId = @Id
        )

        ORDER BY
            p.Apellidos,
            p.Nombre,
            p.PacienteId;

        END TRY
        BEGIN CATCH
            DECLARE @NumeroError INT = ERROR_NUMBER(),
                    @Severidad INT = ERROR_SEVERITY(),
                    @Linea INT = ERROR_LINE();
            -- No guardar criterios de búsqueda ni datos clínicos.
            DECLARE @Mensaje NVARCHAR(2000) =
                CASE @NumeroError
                    WHEN 54810 THEN N'Usuario autenticado no identificado.'
                    WHEN 53093 THEN N'Usuario no autorizado para buscar expedientes.'
                    WHEN 54811 THEN N'Criterio de búsqueda no válido.'
                    WHEN 54812 THEN N'Valor de búsqueda requerido.'
                    WHEN 54813 THEN N'Identificador numérico no válido.'
                    ELSE N'Error técnico al buscar expedientes clínicos.'
                END;
            -- No escribir en transacciones ajenas no confirmables.
            -- En llamadas MVC normales (autocommit), el registro persiste.
            IF XACT_STATE() <> -1
            BEGIN
                BEGIN TRY
                    INSERT INTO dbo.BitacoraErrores
                    (UsuarioId, Accion, Objeto, NumeroError, Severidad, Linea, Mensaje, Resultado)
                    VALUES
                    (CASE WHEN EXISTS (SELECT 1 FROM dbo.Usuarios WHERE UsuarioId = @UsuarioId)
                          THEN @UsuarioId ELSE NULL END,
                     N'BUSCAR_EXPEDIENTES_CLINICOS', N'usp_BuscarExpedientesClinicos',
                     @NumeroError, @Severidad, @Linea, @Mensaje, N'Fallido');
                END TRY
                BEGIN CATCH
                    -- No sustituir el error original si falla la bitácora.
                    SET @Mensaje = N'No se pudo registrar el error.';
                END CATCH;
            END;
            THROW;
        END CATCH;
    END;
GO
/****** Object:  StoredProcedure [dbo].[usp_ConsultarDisponibilidadMedica]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_ConsultarDisponibilidadMedica]
    @Fecha DATE,
    @Especialidad NVARCHAR(150) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Fecha IS NULL
        THROW 51420, N'La fecha de consulta es obligatoria.', 1;

    IF NULLIF(LTRIM(RTRIM(@Especialidad)), N'') IS NULL
        SET @Especialidad = NULL;

    DECLARE @DiaSemana TINYINT = CONVERT(TINYINT,
        ((DATEDIFF(DAY, '19000101', @Fecha) % 7 + 7) % 7) + 1);

    ;WITH Franjas AS
    (
        SELECT
            h.HorarioId,
            e.EmpleadoId,
            CONCAT(e.Nombre, N' ', e.Apellidos) AS NombreMedico,
            e.Especialidad,
            CONVERT(DATETIME2(0),
                DATEADD(SECOND,
                    DATEDIFF(SECOND, CAST('00:00:00' AS TIME), h.HoraInicio),
                    CAST(@Fecha AS DATETIME2(0)))) AS Inicio,
            CONVERT(DATETIME2(0),
                DATEADD(SECOND,
                    DATEDIFF(SECOND, CAST('00:00:00' AS TIME), h.HoraFin),
                    CAST(@Fecha AS DATETIME2(0)))) AS FinTurno,
            CONVERT(INT, e.DuracionCitaMin) AS DuracionMin
        FROM dbo.HorariosMedicos AS h
        JOIN dbo.Empleados AS e ON e.EmpleadoId = h.EmpleadoId
        WHERE h.Activo = 1
          AND h.DiaSemana = @DiaSemana
          AND e.Activo = 1
          AND e.EsMedico = 1
          AND e.DuracionCitaMin > 0
          AND (@Especialidad IS NULL OR e.Especialidad = @Especialidad)

        UNION ALL

        SELECT
            f.HorarioId, f.EmpleadoId, f.NombreMedico, f.Especialidad,
            CONVERT(DATETIME2(0), DATEADD(MINUTE, f.DuracionMin, f.Inicio)),
            f.FinTurno, f.DuracionMin
        FROM Franjas AS f
        WHERE DATEADD(MINUTE, f.DuracionMin,
            DATEADD(MINUTE, f.DuracionMin, f.Inicio)) <= f.FinTurno
    )
    SELECT
        f.EmpleadoId,
        f.NombreMedico,
        f.Especialidad,
        @Fecha AS Fecha,
        CAST(f.Inicio AS TIME(0)) AS HoraInicio,
        CAST(DATEADD(MINUTE, f.DuracionMin, f.Inicio) AS TIME(0)) AS HoraFin,
        f.DuracionMin AS DuracionCitaMin,
        CASE
            WHEN f.Inicio <= SYSDATETIME() THEN N'Pasada'
            WHEN EXISTS
            (
                SELECT 1 FROM dbo.Citas AS c
                WHERE c.EmpleadoId = f.EmpleadoId
                  AND c.Estado <> N'Cancelada'
                  AND c.Fecha_Hora < DATEADD(MINUTE, f.DuracionMin, f.Inicio)
                  AND DATEADD(MINUTE, f.DuracionMin, c.Fecha_Hora) > f.Inicio
            ) THEN N'Ocupada'
            ELSE N'Disponible'
        END AS EstadoDisponibilidad
    FROM Franjas AS f
    WHERE DATEADD(MINUTE, f.DuracionMin, f.Inicio) <= f.FinTurno
    ORDER BY f.Especialidad, f.NombreMedico, f.Inicio
    OPTION (MAXRECURSION 32767);
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_ConsultarExpedienteClinico]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_ConsultarExpedienteClinico]
    @CitaId INT = NULL,
              @PacienteIdBusqueda INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId'));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION ConsultarExpediente;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53090,
                N'No se ha identificado al usuario autenticado.',
                1;

        

        -- 3. VALIDAR CRITERIO DEL EXPEDIENTE.

        IF
        (
            @CitaId IS NULL
            AND @PacienteIdBusqueda IS NULL
        )
        OR
        (
            @CitaId IS NOT NULL
            AND @PacienteIdBusqueda IS NOT NULL
        )
        OR
        (
            @CitaId IS NOT NULL
            AND @CitaId <= 0
        )
        OR
        (
            @PacienteIdBusqueda IS NOT NULL
            AND @PacienteIdBusqueda <= 0
        )
            THROW 53091,
                N'Debe indicar una cita o un paciente valido.',
                1;

        -- 4. IDENTIFICAR PACIENTE.

        IF @CitaId IS NOT NULL
        BEGIN

            SELECT
                @PacienteId = PacienteId,
                @EmpleadoId = EmpleadoId,
                @Estado = Estado

            FROM dbo.Citas WITH (HOLDLOCK)

            WHERE CitaId = @CitaId;

        END
        ELSE
        BEGIN

            SET @PacienteId = @PacienteIdBusqueda;

        END;

        -- 5. VALIDAR AUTORIZACION DEL USUARIO.

        IF NOT EXISTS
        (
            SELECT 1

            FROM
                dbo.ufn_PacientesExpedienteAutorizados(
                    @UsuarioId
                ) AS permiso

            WHERE permiso.PacienteId = @PacienteId
        )
            THROW 53093,
                N'El expediente no existe o el usuario no esta autorizado para consultarlo.',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)

            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53094,
                N'El paciente no existe o se encuentra inactivo.',
                1;

        -- 7. CONSULTA INDEPENDIENTE DEL ESTADO DE CITA.
        -- No modifica citas ni informacion clinica.

        -- 8. OBTENER DATOS DEL PACIENTE.

        SELECT
            p.PacienteId,
            p.Nombre,
            p.Apellidos,
            p.TipoSangre,
            p.Activo
        INTO #ExpedientePaciente
        FROM dbo.Pacientes AS p WITH (HOLDLOCK)
        WHERE p.PacienteId = @PacienteId;

        -- 9. OBTENER HISTORIAL MEDICO.

        SELECT
            h.HistorialId,
            h.PacienteId,
            h.CitaId,
            h.NacimientoId,
            h.TipoRegistro,
            h.Descripcion,
            h.FechaRegistro
        INTO #ExpedienteHistorial
        FROM dbo.HistorialMedico AS h WITH (HOLDLOCK)
        WHERE h.PacienteId = @PacienteId;

        -- 10. OBTENER CONSULTAS MEDICAS ANTERIORES.

        SELECT
            c.CitaId,
            c.PacienteId,
            c.EmpleadoId,

            CONCAT(e.Nombre, N' ', e.Apellidos)
                AS Medico,

            c.Fecha_Hora,
            c.TipoCita,
            c.Motivo,
            c.Estado,
            c.HoraLlegada,
            c.HoraInicioAtencion,
            c.HoraFinAtencion,
            c.Diagnostico,
            c.Observaciones,
            c.ResultadosConsulta,
            c.EnfermedadId,

            enf.Nombre AS Enfermedad,

            c.RequiereControl,
            c.FechaControlSugerida,
            c.IndicacionesControl

        INTO #ExpedienteConsultas

        FROM dbo.Citas AS c WITH (HOLDLOCK)

        INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
            ON e.EmpleadoId = c.EmpleadoId

        LEFT JOIN dbo.Enfermedades AS enf WITH (HOLDLOCK)
            ON enf.EnfermedadId = c.EnfermedadId

        WHERE c.PacienteId = @PacienteId
          AND c.Estado = N'Atendida';

        -- 11. OBTENER EPISODIOS DE ENFERMEDADES.

        SELECT
            pe.EpisodioId,
            pe.PacienteId,
            pe.EnfermedadId,

            enf.Nombre AS Enfermedad,
            enf.CodigoCIE10,

            pe.FechaIdentificacion,
            pe.Activa,

            CASE
                WHEN pe.Activa = 1
                THEN N'Activa'
                ELSE N'Inactiva'
            END AS Estado

        INTO #ExpedienteEnfermedades

        FROM dbo.PacientesEnfermedades AS pe
            WITH (HOLDLOCK)

        INNER JOIN dbo.Enfermedades AS enf
            WITH (HOLDLOCK)
            ON enf.EnfermedadId = pe.EnfermedadId

        WHERE pe.PacienteId = @PacienteId;

        

        -- 12. REGISTRAR AUDITORIA DE CONSULTA.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'CONSULTAR_EXPEDIENTE_CLINICO',
            N'Pacientes',
            CONVERT(NVARCHAR(100), @PacienteId),
            NULL,
            CONCAT(
                N'Expediente consultado; CitaId=',
                COALESCE(
                    CONVERT(NVARCHAR(20), @CitaId),
                    N'Sin cita'
                )
            ),
            N'usp_ConsultarExpedienteClinico'
        );

        -- 13. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        -- 14. DEVOLVER DATOS DEL PACIENTE.

        SELECT *
        FROM #ExpedientePaciente;

        -- 15. DEVOLVER HISTORIAL MEDICO.

        SELECT *
        FROM #ExpedienteHistorial
        ORDER BY FechaRegistro DESC, HistorialId DESC;

        -- 16. DEVOLVER CONSULTAS ANTERIORES.

        SELECT *
        FROM #ExpedienteConsultas
        ORDER BY HoraFinAtencion DESC, CitaId DESC;

        -- 17. DEVOLVER EPISODIOS DE ENFERMEDADES.

        SELECT *
        FROM #ExpedienteEnfermedades
        ORDER BY
            Activa DESC,
            FechaIdentificacion DESC,
            EpisodioId DESC;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            CASE
                WHEN ERROR_NUMBER() BETWEEN 53090 AND 53095
                THEN LEFT(ERROR_MESSAGE(), 2000)
                ELSE N'Error interno al consultar el expediente clinico.'
            END;

        -- 18. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION ConsultarExpediente;

        -- 19. REGISTRAR BITACORA DE ERRORES.

        IF @TransaccionPropia = 1
        BEGIN

            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                @UsuarioId,
                N'CONSULTAR_EXPEDIENTE_CLINICO',
                N'usp_ConsultarExpedienteClinico',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N'Fallido'
            );

        END;

        THROW;

    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_ConsultarVisitantes]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_ConsultarVisitantes]
    @Buscar NVARCHAR(200) = NULL,
    @FechaDesde DATE = NULL,
    @FechaHasta DATE = NULL,
    @Estado NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- Validar filtros.
    IF @FechaDesde IS NOT NULL AND @FechaHasta IS NOT NULL AND @FechaDesde > @FechaHasta
        THROW 50008, 'El rango de fechas no es valido.', 1;
    IF @Estado IS NOT NULL AND @Estado NOT IN (N'Activa', N'Finalizada')
        THROW 50007, 'El estado solicitado no es valido.', 1;

    SELECT RV.RegistroVisitaId, V.VisitanteId, V.NumeroIdentificacion,
        V.Nombre, V.Apellidos, V.Telefono, RV.PacienteId,
        CONCAT(P.Nombre, ' ', P.Apellidos) AS Paciente,
        RV.Motivo_Visita, RV.FechaHoraEntrada, RV.FechaHoraSalida,
        RV.UsuarioEntradaId, RV.UsuarioSalidaId,
        CASE WHEN RV.FechaHoraSalida IS NULL THEN 'Activa' ELSE 'Finalizada' END AS Estado,
        DATEDIFF(MINUTE, RV.FechaHoraEntrada,
            ISNULL(RV.FechaHoraSalida, SYSDATETIME())) AS DuracionMinutos
    FROM dbo.RegistroVisitas RV
    INNER JOIN dbo.Visitantes V ON RV.VisitanteId = V.VisitanteId
    LEFT JOIN dbo.Pacientes P ON RV.PacienteId = P.PacienteId
    WHERE (@Buscar IS NULL OR V.NumeroIdentificacion LIKE '%' + @Buscar + '%'
        OR V.Nombre LIKE '%' + @Buscar + '%'
        OR V.Apellidos LIKE '%' + @Buscar + '%'
        OR CONCAT(V.Nombre, ' ', V.Apellidos) LIKE '%' + @Buscar + '%')
        AND (@FechaDesde IS NULL OR RV.FechaHoraEntrada >= @FechaDesde)
        AND (@FechaHasta IS NULL OR CAST(RV.FechaHoraEntrada AS DATE) <= @FechaHasta)
        AND (@Estado IS NULL OR (@Estado = N'Activa' AND RV.FechaHoraSalida IS NULL)
            OR (@Estado = N'Finalizada' AND RV.FechaHoraSalida IS NOT NULL))
    ORDER BY RV.FechaHoraEntrada DESC;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_ConvertirCitaAEmergencia]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[usp_ConvertirCitaAEmergencia]
    @CitaId INT,
    @Motivo NVARCHAR(500),
    @UsuarioId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @TipoAnterior NVARCHAR(30);
    DECLARE @EstadoActual NVARCHAR(30);
    BEGIN TRY
        IF NULLIF(LTRIM(RTRIM(@Motivo)), N'') IS NULL
            THROW 51070, N'El motivo del cambio es obligatorio.', 1;
        BEGIN TRANSACTION;
        SELECT @TipoAnterior = TipoCita, @EstadoActual = Estado
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaId;
        IF @TipoAnterior IS NULL THROW 51071, N'La cita indicada no existe.', 1;
        IF @TipoAnterior = N'Emergencia' THROW 51072, N'La cita ya esta registrada como emergencia.', 1;
        IF @EstadoActual NOT IN (N'Programada', N'EnEspera', N'EnAtencion')
            THROW 51073, N'El estado de la cita no permite este cambio.', 1;
        UPDATE dbo.Citas SET TipoCita = N'Emergencia' WHERE CitaId = @CitaId;
        INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
        VALUES (@UsuarioId, N'CAMBIO_A_EMERGENCIA', N'Citas', CONVERT(NVARCHAR(100), @CitaId),
            CONCAT(N'TipoCita=', @TipoAnterior), CONCAT(N'TipoCita=Emergencia; Motivo=', LTRIM(RTRIM(@Motivo))), N'usp_ConvertirCitaAEmergencia');
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
    
GO
/****** Object:  StoredProcedure [dbo].[usp_CrearVentaBorrador]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- 05. PROCEDIMIENTOS ALMACENADOS


CREATE PROCEDURE [dbo].[usp_CrearVentaBorrador]
    @ClienteId INT,
    @EmpleadoId INT,
    @VentaId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRAN;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.Clientes
            WHERE ClienteId = @ClienteId AND Activo = 1
        )
            THROW 51021, N'Cliente no existe o esta inactivo.', 1;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.Empleados
            WHERE EmpleadoId = @EmpleadoId AND Activo = 1
        )
            THROW 51022, N'Empleado no existe o esta inactivo.', 1;

        INSERT INTO dbo.Ventas (EmpleadoId)
        VALUES (@EmpleadoId);

        SET @VentaId = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.DetalleVentasClientes
            (VentaId, ClienteId, NombreFacturacion, IdentificacionFacturacion)
        SELECT
            @VentaId,
            ClienteId,
            CONCAT(Nombre, N' ', Apellidos),
            NumeroIdentificacion
        FROM dbo.Clientes
        WHERE ClienteId = @ClienteId;

        INSERT INTO dbo.BitacoraAuditoria
            (Accion, Tabla_Modificada, RegistroId, Objeto)
        VALUES
            (N'INSERT', N'Ventas', CONVERT(NVARCHAR(100), @VentaId), N'usp_CrearVentaBorrador');

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_EmitirFactura]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_EmitirFactura]
    @VentaId INT,
    @MetodoPago NVARCHAR(30),
    @UsuarioId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Estado NVARCHAR(30);
    DECLARE @FacturaActual NVARCHAR(100);
    DECLARE @Consecutivo BIGINT;
    DECLARE @NumeroFactura NVARCHAR(40);
    DECLARE @CantidadArticulos INT;
    DECLARE @ProductosBloqueados BIGINT;

    BEGIN TRY

        -- 1. Validar metodo de pago
        IF @MetodoPago IS NULL
           OR @MetodoPago NOT IN (
                N'Efectivo',
                N'Tarjeta',
                N'SINPE',
                N'Transferencia'
           )
        BEGIN
            THROW 51020,
                N'Metodo de pago no valido.', 1;
        END;

        BEGIN TRANSACTION;

        -- 2. Validar venta pendiente
        SELECT
            @Estado = Estado,
            @FacturaActual = NumeroFactura
        FROM dbo.Ventas WITH (UPDLOCK, HOLDLOCK)
        WHERE VentaId = @VentaId;

        IF @Estado IS NULL
            THROW 51021, N'La venta no existe.', 1;

        IF @Estado <> N'Pendiente'
            THROW 51022, N'La venta no esta pendiente.', 1;

        IF @FacturaActual IS NOT NULL
            THROW 51023, N'La venta ya tiene factura.', 1;

        -- 3. Comprobar articulos
        SELECT @CantidadArticulos = COUNT(*)
        FROM dbo.ArticulosVentas WITH (UPDLOCK, HOLDLOCK)
        WHERE VentaId = @VentaId;

        IF @CantidadArticulos = 0
            THROW 51024,
                N'No se puede facturar sin articulos.', 1;

        -- 4. Bloquear productos involucrados
        SELECT @ProductosBloqueados = COUNT_BIG(*)
        FROM dbo.Inventario AS i WITH (UPDLOCK, HOLDLOCK)
        WHERE EXISTS (
            SELECT 1
            FROM dbo.ArticulosVentas AS a
            WHERE a.VentaId = @VentaId
              AND a.InventarioId = i.InventarioId
        );

        -- 5. Validar productos
        IF EXISTS (
            SELECT 1
            FROM dbo.ArticulosVentas AS a
            INNER JOIN dbo.Inventario AS i
                ON a.InventarioId = i.InventarioId
            WHERE a.VentaId = @VentaId
              AND (
                  i.Activo = 0
                  OR i.Vendible = 0
                  OR (
                      i.FechaVencimiento IS NOT NULL
                      AND i.FechaVencimiento
                          < CONVERT(DATE, SYSDATETIME())
                  )
              )
        )
        BEGIN
            THROW 51036,
                N'La venta contiene productos inactivos, no vendibles o vencidos.',
                1;
        END;

        -- 6. Evitar salidas duplicadas
        IF EXISTS (
            SELECT 1
            FROM dbo.ArticulosVentas AS a
            INNER JOIN dbo.MovimientosInventario AS m
                ON a.ArticulosVentasId = m.ArticulosVentasId
            WHERE a.VentaId = @VentaId
              AND m.TipoMovimiento = N'SalidaVenta'
        )
        BEGIN
            THROW 51037,
                N'La venta ya contiene salidas registradas.',
                1;
        END;

        -- 7. Validar stock suficiente
        IF EXISTS (
            SELECT 1
            FROM (
                SELECT
                    InventarioId,
                    SUM(CONVERT(BIGINT, Cantidad))
                        AS CantidadRequerida
                FROM dbo.ArticulosVentas
                WHERE VentaId = @VentaId
                GROUP BY InventarioId
            ) AS r
            LEFT JOIN dbo.vw_StockInventario AS s
                ON r.InventarioId = s.InventarioId
            WHERE ISNULL(s.StockActual, 0)
                < r.CantidadRequerida
        )
        BEGIN
            THROW 51038,
                N'No hay suficientes existencias para facturar.',
                1;
        END;

        -- 8. Generar numero de factura
        SELECT @Consecutivo =
            NEXT VALUE FOR dbo.Seq_FacturaInterna;

        SET @NumeroFactura = N'FAC-' +
            CASE
                WHEN @Consecutivo < 1000000
                THEN RIGHT(
                    N'000000' +
                    CONVERT(NVARCHAR(20), @Consecutivo),
                    6
                )
                ELSE CONVERT(NVARCHAR(20), @Consecutivo)
            END;

        -- 9. NUEVO ORDEN: actualizar estado primero
        UPDATE dbo.Ventas
        SET
            Estado = N'Pagada',
            NumeroFactura = @NumeroFactura,
            MetodoPago = @MetodoPago,
            FechaFactura = SYSDATETIME()
        WHERE VentaId = @VentaId;

        -- 10. Registrar salidas automaticamente
        INSERT INTO dbo.MovimientosInventario
        (
            InventarioId,
            ArticulosVentasId,
            TipoMovimiento,
            Cantidad,
            UsuarioId,
            Observacion
        )
        SELECT
            a.InventarioId,
            a.ArticulosVentasId,
            N'SalidaVenta',
            a.Cantidad,
            @UsuarioId,
            CONCAT(N'Factura interna ', @NumeroFactura)
        FROM dbo.ArticulosVentas AS a
        WHERE a.VentaId = @VentaId;

        -- 11. Registrar auditoria
        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'UPDATE',
            N'Ventas',
            CONVERT(NVARCHAR(100), @VentaId),
            N'Estado=Pendiente; NumeroFactura=NULL',
            CONCAT(
                N'Estado=Pagada; NumeroFactura=',
                @NumeroFactura,
                N'; MetodoPago=',
                @MetodoPago
            ),
            N'usp_EmitirFactura'
        );

        COMMIT TRANSACTION;

        -- 12. Mostrar resultado
        SELECT
            VentaId,
            Estado,
            NumeroFactura,
            MetodoPago,
            FechaFactura
        FROM dbo.Ventas
        WHERE VentaId = @VentaId;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_FinalizarAtencion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_FinalizarAtencion]
    @CitaId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    -- Configuracion requerida por los indices filtrados.
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId'));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);

    DECLARE @Diagnostico NVARCHAR(500);
    DECLARE @EnfermedadId INT;

    DECLARE @HoraLlegada DATETIME2(0);
    DECLARE @HoraInicioAtencion DATETIME2(0);
    DECLARE @HoraFinAnterior DATETIME2(0);
    DECLARE @HoraFinAtencion DATETIME2(0);

    DECLARE @RequiereControl BIT;
    DECLARE @FechaControlSugerida DATE;
    DECLARE @IndicacionesControl NVARCHAR(500);

    DECLARE @HistorialId INT;
    DECLARE @DescripcionEvolucion NVARCHAR(1000);

    DECLARE @EpisodioId INT;
    DECLARE @EpisodioCreado BIT = 0;

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION FinalizarAtencion;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53070,
                N'No se ha identificado al usuario autenticado.',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53071,
                N'El identificador de cita no es valido.',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @Diagnostico = Diagnostico,
            @EnfermedadId = EnfermedadId,
            @HoraLlegada = HoraLlegada,
            @HoraInicioAtencion = HoraInicioAtencion,
            @HoraFinAnterior = HoraFinAtencion,
            @RequiereControl = RequiereControl,
            @FechaControlSugerida = FechaControlSugerida,
            @IndicacionesControl = IndicacionesControl
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53072,
                N'La cita indicada no existe.',
                1;

        -- 5. VALIDAR AUTORIZACION DEL ADMINISTRADOR O MEDICO ASIGNADO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Usuarios AS u WITH (HOLDLOCK)
            INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
                ON e.EmpleadoId = @EmpleadoId
            INNER JOIN dbo.UsuarioRol AS ur WITH (HOLDLOCK)
                ON ur.UsuarioId = u.UsuarioId
            INNER JOIN dbo.Roles AS r WITH (HOLDLOCK)
                ON r.RolId = ur.RolId
            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1
              AND r.Activo = 1
              AND
              (
                  r.Nombre_del_Rol = N'Administrador'
                  OR
                  (
                      r.Nombre_del_Rol = N'Medico'
                      AND u.EmpleadoId = e.EmpleadoId
                  )
              )
        )
            THROW 53073,
                N'El usuario no esta autorizado para gestionar esta cita.',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (UPDLOCK, HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53074,
                N'El paciente no existe o se encuentra inactivo.',
                1;

        -- 7. IMPEDIR FINALIZACIONES DUPLICADAS.

        IF @Estado = N'Atendida'
           OR @HoraFinAnterior IS NOT NULL
            THROW 53075,
                N'La atencion medica ya fue finalizada.',
                1;

        -- 8. VALIDAR ESTADO DE LA CITA.

        IF @Estado <> N'EnAtencion'
            THROW 53076,
                N'Solo se permite finalizar citas en estado EnAtencion.',
                1;

        -- 9. VALIDAR DIAGNOSTICO OBLIGATORIO.

        IF NULLIF(
            LTRIM(RTRIM(
                REPLACE(
                    REPLACE(
                        REPLACE(@Diagnostico, NCHAR(9), N' '),
                        NCHAR(10), N' '
                    ),
                    NCHAR(13), N' '
                )
            )), N''
        ) IS NULL
            THROW 53077,
                N'Debe registrar un diagnostico antes de finalizar.',
                1;

        -- 10. VALIDAR HORAS DE LLEGADA E INICIO.

        IF @HoraLlegada IS NULL
           OR @HoraInicioAtencion IS NULL
            THROW 53078,
                N'La cita no tiene registrada la llegada o el inicio.',
                1;

        -- 11. VALIDAR ORDEN CRONOLOGICO.

        SET @HoraFinAtencion = SYSDATETIME();

        IF @HoraInicioAtencion < @HoraLlegada
           OR @HoraFinAtencion < @HoraInicioAtencion
            THROW 53079,
                N'Las horas de atencion presentan un orden incorrecto.',
                1;

        -- 12. VALIDAR ENFERMEDAD SELECCIONADA.

        IF @EnfermedadId IS NOT NULL
           AND NOT EXISTS
           (
               SELECT 1
               FROM dbo.Enfermedades WITH (HOLDLOCK)
               WHERE EnfermedadId = @EnfermedadId
                 AND Activa = 1
           )
            THROW 53080,
                N'La enfermedad seleccionada no existe o esta inactiva.',
                1;

        -- 13. VALIDAR INFORMACION DE CONTROL.

        IF @RequiereControl = 1
           AND @FechaControlSugerida IS NULL
            THROW 53081,
                N'Debe indicar una fecha de control.',
                1;

        IF @RequiereControl = 1
           AND @FechaControlSugerida <
               CONVERT(DATE, @HoraFinAtencion)
            THROW 53082,
                N'La fecha de control no puede ser anterior a la finalizacion.',
                1;

        IF @RequiereControl = 0
           AND
           (
               @FechaControlSugerida IS NOT NULL
               OR @IndicacionesControl IS NOT NULL
           )
            THROW 53083,
                N'La informacion de control es inconsistente.',
                1;

        -- 14. IMPEDIR EVOLUCIONES DUPLICADAS.

        IF EXISTS
        (
            SELECT 1
            FROM dbo.HistorialMedico WITH (UPDLOCK, HOLDLOCK)
            WHERE CitaId = @CitaId
              AND TipoRegistro = N'Evolucion'
        )
            THROW 53084,
                N'La cita ya tiene un registro de evolucion medica.',
                1;

        -- 15. FINALIZAR ATENCION MEDICA.

        UPDATE dbo.Citas
        SET
            Estado = N'Atendida',
            HoraFinAtencion = @HoraFinAtencion
        WHERE CitaId = @CitaId
          AND Estado = N'EnAtencion';

        IF @@ROWCOUNT <> 1
            THROW 53085,
                N'No se pudo finalizar la atencion medica.',
                1;

        -- 16. REGISTRAR EVOLUCION EN EL HISTORIAL.
        -- La cita debe estar Atendida antes de insertar.

        SET @DescripcionEvolucion =
            CONCAT(
                N'Evolucion de consulta. Diagnostico: ',
                @Diagnostico
            );

        INSERT INTO dbo.HistorialMedico
        (
            PacienteId,
            CitaId,
            TipoRegistro,
            Descripcion
        )
        VALUES
        (
            @PacienteId,
            @CitaId,
            N'Evolucion',
            @DescripcionEvolucion
        );

        SET @HistorialId =
            CONVERT(INT, SCOPE_IDENTITY());

        -- 17. REGISTRAR EPISODIO DE ENFERMEDAD.

        IF @EnfermedadId IS NOT NULL
        BEGIN

            -- Buscar un episodio activo existente.

            SELECT @EpisodioId = EpisodioId
            FROM dbo.PacientesEnfermedades
                WITH (UPDLOCK, HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND EnfermedadId = @EnfermedadId
              AND Activa = 1;

            -- Crear episodio solamente cuando no exista
            -- otro episodio activo de la misma enfermedad.

            IF @EpisodioId IS NULL
            BEGIN

                INSERT INTO dbo.PacientesEnfermedades
                (
                    PacienteId,
                    EnfermedadId,
                    FechaIdentificacion,
                    Activa
                )
                VALUES
                (
                    @PacienteId,
                    @EnfermedadId,
                    CONVERT(DATE, @HoraFinAtencion),
                    1
                );

                SET @EpisodioId =
                    CONVERT(INT, SCOPE_IDENTITY());

                SET @EpisodioCreado = 1;

            END;

        END;

        -- 18. AUDITORIA DE FINALIZACION.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'FINALIZAR_ATENCION',
            N'Citas',
            CONVERT(NVARCHAR(100), @CitaId),
            N'Estado=EnAtencion; HoraFinAtencion=NULL',
            CONCAT(
                N'Estado=Atendida; HoraFinAtencion=',
                CONVERT(NVARCHAR(30), @HoraFinAtencion, 126)
            ),
            N'usp_FinalizarAtencion'
        );

        -- 19. AUDITORIA DEL HISTORIAL MEDICO.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'REGISTRAR_EVOLUCION_MEDICA',
            N'HistorialMedico',
            CONVERT(NVARCHAR(100), @HistorialId),
            NULL,
            CONCAT(
                N'TipoRegistro=Evolucion; CitaId=',
                @CitaId
            ),
            N'usp_FinalizarAtencion'
        );

        -- 20. AUDITORIA DEL NUEVO EPISODIO.
        -- No generar auditoria si se reutiliza uno existente.

        IF @EpisodioCreado = 1
        BEGIN

            INSERT INTO dbo.BitacoraAuditoria
            (
                UsuarioId,
                Accion,
                Tabla_Modificada,
                RegistroId,
                VAnteriores,
                VNuevos,
                Objeto
            )
            VALUES
            (
                @UsuarioId,
                N'REGISTRAR_EPISODIO_ENFERMEDAD',
                N'PacientesEnfermedades',
                CONVERT(NVARCHAR(100), @EpisodioId),
                NULL,
                N'Episodio registrado; Activa=1',
                N'usp_FinalizarAtencion'
            );

        END;

        -- 21. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        -- 22. DEVOLVER RESULTADO.

        SELECT
            @CitaId AS CitaId,
            @PacienteId AS PacienteId,
            @HoraLlegada AS HoraLlegada,
            @HoraInicioAtencion AS HoraInicioAtencion,
            @HoraFinAtencion AS HoraFinAtencion,
            N'Atendida' AS Estado,
            @HistorialId AS HistorialId,
            @EpisodioId AS EpisodioId,
            @EpisodioCreado AS EpisodioCreado,
            @RequiereControl AS RequiereControl,
            @FechaControlSugerida AS FechaControlSugerida,
            N'Atencion medica finalizada correctamente'
                AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            CASE
                WHEN ERROR_NUMBER() BETWEEN 53070 AND 53085
                THEN LEFT(ERROR_MESSAGE(), 2000)
                ELSE N'Error interno al finalizar la atencion medica.'
            END;

        -- 23. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION FinalizarAtencion;

        -- 24. REGISTRAR BITACORA DE ERRORES.

        IF @TransaccionPropia = 1
        BEGIN

            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                @UsuarioId,
                N'FINALIZAR_ATENCION',
                N'usp_FinalizarAtencion',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N'Fallido'
            );

        END;

        THROW;

    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_IniciarAtencion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_IniciarAtencion]
    @CitaId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId'));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);
    DECLARE @HoraLlegada DATETIME2(0);
    DECLARE @HoraInicioAnterior DATETIME2(0);
    DECLARE @HoraFinAnterior DATETIME2(0);
    DECLARE @HoraInicio DATETIME2(0);

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION IniciarAtencion;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53020,
                N'No se ha identificado al usuario autenticado.',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53021,
                N'El identificador de cita no es valido.',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @HoraLlegada = HoraLlegada,
            @HoraInicioAnterior = HoraInicioAtencion,
            @HoraFinAnterior = HoraFinAtencion
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53022,
                N'La cita indicada no existe.',
                1;

        -- 5. VALIDAR AUTORIZACION DEL ADMINISTRADOR O MEDICO ASIGNADO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Usuarios AS u WITH (HOLDLOCK)
            INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
                ON e.EmpleadoId = @EmpleadoId
            INNER JOIN dbo.UsuarioRol AS ur WITH (HOLDLOCK)
                ON ur.UsuarioId = u.UsuarioId
            INNER JOIN dbo.Roles AS r WITH (HOLDLOCK)
                ON r.RolId = ur.RolId
            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1
              AND r.Activo = 1
              AND
              (
                  r.Nombre_del_Rol = N'Administrador'
                  OR
                  (
                      r.Nombre_del_Rol = N'Medico'
                      AND u.EmpleadoId = e.EmpleadoId
                  )
              )
        )
            THROW 53023,
                N'El usuario no esta autorizado para gestionar esta cita.',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53024,
                N'El paciente no existe o se encuentra inactivo.',
                1;

        -- 7. IMPEDIR INICIOS DUPLICADOS.

        IF @HoraInicioAnterior IS NOT NULL
            THROW 53025,
                N'La atencion medica ya fue iniciada.',
                1;

        -- 8. VALIDAR ESTADO DE LA CITA.

        IF @Estado <> N'EnEspera'
            THROW 53026,
                N'Solo se permite iniciar citas en estado EnEspera.',
                1;

        -- 9. VALIDAR REGISTRO DE LLEGADA.

        IF @HoraLlegada IS NULL
            THROW 53027,
                N'Primero debe registrarse la llegada del paciente.',
                1;

        -- 10. VALIDAR QUE NO EXISTA UNA FINALIZACION.

        IF @HoraFinAnterior IS NOT NULL
            THROW 53028,
                N'La cita ya tiene una hora de finalizacion registrada.',
                1;

        -- 11. OBTENER HORA DE INICIO.

        SET @HoraInicio = SYSDATETIME();

        IF @HoraInicio < @HoraLlegada
            THROW 53029,
                N'La hora de inicio no puede ser anterior a la llegada.',
                1;



        -- IMPEDIR ATENCIONES SIMULTANEAS DEL MEDICO.

        IF EXISTS
        (
            SELECT 1
            FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
            WHERE EmpleadoId = @EmpleadoId
              AND CitaId <> @CitaId
              AND Estado = N'EnAtencion'
        )
            THROW 53030,
                N'El medico ya se encuentra atendiendo a otro paciente. Debe finalizar la atencion actual.',
                1;

        -- 12. INICIAR ATENCION MEDICA.

        UPDATE dbo.Citas
        SET
            HoraInicioAtencion = @HoraInicio,
            Estado = N'EnAtencion'
        WHERE CitaId = @CitaId;

        -- 13. REGISTRAR AUDITORIA.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'INICIAR_ATENCION',
            N'Citas',
            CONVERT(NVARCHAR(100), @CitaId),
            N'Estado=EnEspera; HoraInicioAtencion=NULL',
            CONCAT(
                N'Estado=EnAtencion; HoraInicioAtencion=',
                CONVERT(NVARCHAR(30), @HoraInicio, 126)
            ),
            N'usp_IniciarAtencion'
        );

        -- 14. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            @HoraLlegada AS HoraLlegada,
            @HoraInicio AS HoraInicioAtencion,
            N'EnAtencion' AS Estado,
            N'Atencion iniciada correctamente' AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();
        DECLARE @Mensaje NVARCHAR(2000) =
            LEFT(ERROR_MESSAGE(), 2000);

        -- 15. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION IniciarAtencion;

        -- 16. REGISTRAR BITACORA DE ERRORES.

        IF @TransaccionPropia = 1
        BEGIN
            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                @UsuarioId,
                N'INICIAR_ATENCION',
                N'usp_IniciarAtencion',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N'Fallido'
            );
        END;

        THROW;

    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_ReagendarCita]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[usp_ReagendarCita]
    @CitaId INT,
    @FechaHoraNueva DATETIME2,
    @Motivo NVARCHAR(MAX),
    @UsuarioId INT = NULL,
    @CitaPrioritariaId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF @CitaId IS NULL THROW 51030, N'El identificador de cita es obligatorio.', 1;
        IF @FechaHoraNueva IS NULL THROW 51031, N'La fecha nueva es obligatoria.', 1;
        IF @Motivo IS NULL OR LEN(LTRIM(RTRIM(@Motivo))) = 0 THROW 51032, N'El motivo es obligatorio.', 1;
        IF @FechaHoraNueva <= SYSDATETIME() THROW 51081, N'No se permite reagendar al pasado.', 1;
        IF @CitaPrioritariaId IS NOT NULL
        BEGIN
            IF @CitaPrioritariaId = @CitaId THROW 51501, N'Una cita no puede ser su propia cita prioritaria.', 1;
            IF NOT EXISTS (SELECT 1 FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaPrioritariaId)
                THROW 51502, N'La cita prioritaria no existe.', 1;
            IF NOT EXISTS (SELECT 1 FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaPrioritariaId AND TipoCita = N'Emergencia')
                THROW 51503, N'La cita prioritaria debe ser de tipo Emergencia.', 1;
        END;
        DECLARE @FechaAnterior DATETIME2(0);
        DECLARE @PacienteId INT;
        DECLARE @EmpleadoId INT;
        DECLARE @Estado NVARCHAR(30);
        SELECT @FechaAnterior = Fecha_Hora, @PacienteId = PacienteId, @EmpleadoId = EmpleadoId, @Estado = Estado
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaId;
        IF @FechaAnterior IS NULL THROW 51033, N'La cita no existe.', 1;
        IF @FechaAnterior = @FechaHoraNueva THROW 51034, N'La fecha debe ser diferente.', 1;
        IF @Estado <> N'Programada' THROW 51035, N'Solo se reagendan citas programadas.', 1;
        DECLARE @Duracion SMALLINT;
        DECLARE @Activo BIT;
        DECLARE @EsMedico BIT;
        SELECT @Duracion = DuracionCitaMin, @Activo = Activo, @EsMedico = EsMedico FROM dbo.Empleados WHERE EmpleadoId = @EmpleadoId;
        IF @Activo IS NULL OR @Activo <> 1 OR @EsMedico IS NULL OR @EsMedico <> 1 OR @Duracion IS NULL OR @Duracion <= 0
            THROW 51036, N'Medico o duracion de cita invalida.', 1;
        DECLARE @Dia DATE = CAST(@FechaHoraNueva AS DATE);
        DECLARE @DiaSemana TINYINT = CONVERT(TINYINT, ((DATEDIFF(DAY, '19000101', @Dia) % 7 + 7) % 7) + 1);
        DECLARE @HoraSolicitada TIME(0) = CAST(@FechaHoraNueva AS TIME(0));
        IF @FechaHoraNueva <> CONVERT(DATETIME2(0), @FechaHoraNueva) THROW 51037, N'La cita debe iniciar en una franja valida.', 1;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.DisponibilidadMedicaSemanal AS h WITH (UPDLOCK, HOLDLOCK)
            WHERE h.EmpleadoId = @EmpleadoId AND h.DiaSemana = @DiaSemana AND h.Activo = 1
              AND DATEDIFF(SECOND, h.HoraInicio, @HoraSolicitada) >= 0
              AND DATEDIFF(SECOND, h.HoraInicio, @HoraSolicitada) + (@Duracion * 60) <= DATEDIFF(SECOND, h.HoraInicio, h.HoraFin)
              AND DATEDIFF(SECOND, h.HoraInicio, @HoraSolicitada) % (@Duracion * 60) = 0
        ) THROW 51037, N'La cita esta fuera de los turnos disponibles del medico.', 1;
        DECLARE @FechaFinNueva DATETIME2 = DATEADD(MINUTE, @Duracion, @FechaHoraNueva);
        IF EXISTS (
            SELECT 1 FROM dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN dbo.Empleados AS e ON e.EmpleadoId = c.EmpleadoId
            WHERE c.PacienteId = @PacienteId AND c.CitaId <> @CitaId
              AND c.Estado IN (N'Programada', N'EnEspera', N'EnAtencion') AND c.Fecha_Hora < @FechaFinNueva
              AND (e.DuracionCitaMin IS NULL OR e.DuracionCitaMin <= 0 OR DATEADD(MINUTE, e.DuracionCitaMin, c.Fecha_Hora) > @FechaHoraNueva)
        ) THROW 51080, N'El paciente tiene una cita con horario traslapado.', 1;
        IF EXISTS (
            SELECT 1 FROM dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK)
            WHERE c.EmpleadoId = @EmpleadoId AND c.CitaId <> @CitaId AND c.Estado <> N'Cancelada'
              AND c.Fecha_Hora < @FechaFinNueva AND DATEADD(MINUTE, @Duracion, c.Fecha_Hora) > @FechaHoraNueva
        ) THROW 51038, N'El medico tiene una cita con horario traslapado.', 1;
        UPDATE dbo.Citas SET Fecha_Hora = @FechaHoraNueva WHERE CitaId = @CitaId;
        INSERT INTO dbo.ReagendamientosCitas (CitaId, CitaPrioritariaId, FechaHoraAnterior, FechaHoraNueva, Motivo, UsuarioId)
        VALUES (@CitaId, @CitaPrioritariaId, @FechaAnterior, @FechaHoraNueva, @Motivo, @UsuarioId);
        INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
        VALUES (@UsuarioId, N'UPDATE', N'Citas', CONVERT(NVARCHAR(100), @CitaId),
            CONCAT(N'Fecha_Hora=', CONVERT(NVARCHAR(30), @FechaAnterior, 126)),
            CONCAT(N'Fecha_Hora=', CONVERT(NVARCHAR(30), @FechaHoraNueva, 126)), N'usp_ReagendarCita');
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
    
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarCita]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_RegistrarCita]
    @PacienteId INT,
    @EmpleadoId INT,
    @Fecha_Hora DATETIME2(0),
    @TipoCita NVARCHAR(20) = N'Consulta',
    @Motivo NVARCHAR(300),
    @CitaPreviaId INT = NULL,
    @UsuarioId INT = NULL,
    @CitaId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Validar fecha futura
        IF @Fecha_Hora IS NULL
           OR @Fecha_Hora <= SYSDATETIME()
            THROW 50008,
                N'No se permite registrar citas en fechas u horas pasadas.', 1;

        -- 2. NUEVO: Validar motivo
        IF @Motivo IS NULL
           OR LEN(LTRIM(RTRIM(@Motivo))) = 0
            THROW 50009,
                N'El motivo de la cita es obligatorio y no puede estar vacio.', 1;

        -- 3. Validar paciente
        IF NOT EXISTS (
            SELECT 1 FROM dbo.Pacientes
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 50001,
                N'El paciente no existe o esta inactivo.', 1;

        -- 4. Validar medico
        IF NOT EXISTS (
            SELECT 1 FROM dbo.Empleados
            WHERE EmpleadoId = @EmpleadoId
              AND Activo = 1
              AND EsMedico = 1
        )
            THROW 50002,
                N'El medico no existe o esta inactivo.', 1;

        -- 5. Duracion de cita
        DECLARE @Duracion SMALLINT;

        SELECT @Duracion = DuracionCitaMin
        FROM dbo.Empleados
        WHERE EmpleadoId = @EmpleadoId;

        IF @Duracion IS NULL OR @Duracion <= 0
            THROW 50007,
                N'El medico no tiene una duracion de cita valida.', 1;

        DECLARE @FinNueva DATETIME2(0) =
            DATEADD(MINUTE, @Duracion, @Fecha_Hora);

        -- 6. Evitar traslapes del paciente
        IF EXISTS (
            SELECT 1
            FROM dbo.Citas c WITH (UPDLOCK, HOLDLOCK)
            INNER JOIN dbo.Empleados e
                ON e.EmpleadoId = c.EmpleadoId
            WHERE c.PacienteId = @PacienteId
              AND c.Estado IN (
                  N'Programada', N'EnEspera', N'EnAtencion'
              )
              AND c.Fecha_Hora < @FinNueva
              AND DATEADD(
                  MINUTE,
                  ISNULL(NULLIF(e.DuracionCitaMin, 0), 1440),
                  c.Fecha_Hora
              ) > @Fecha_Hora
        )
            THROW 50006,
                N'El paciente tiene otra cita con horario traslapado.', 1;

        -- 7. Generar franjas desde los turnos activos del dia.
        DECLARE @Dia DATE = CAST(@Fecha_Hora AS DATE);
        DECLARE @DiaSemana TINYINT = CONVERT(TINYINT,
            ((DATEDIFF(DAY, '19000101', @Dia) % 7 + 7) % 7) + 1);

        DECLARE @Franjas TABLE (Inicio DATETIME2(0) PRIMARY KEY);

        ;WITH Slots AS
        (
            SELECT
                DATEADD(SECOND,
                    DATEDIFF(SECOND, CAST('00:00:00' AS TIME), h.HoraInicio),
                    CAST(@Dia AS DATETIME2(0))) AS Inicio,
                DATEADD(SECOND,
                    DATEDIFF(SECOND, CAST('00:00:00' AS TIME), h.HoraFin),
                    CAST(@Dia AS DATETIME2(0))) AS Fin,
                CONVERT(INT, @Duracion) AS Dur
            FROM dbo.HorariosMedicos AS h WITH (UPDLOCK, HOLDLOCK)
            WHERE h.EmpleadoId = @EmpleadoId
              AND h.DiaSemana = @DiaSemana
              AND h.Activo = 1

            UNION ALL

            SELECT DATEADD(MINUTE, Dur, Inicio), Fin, Dur
            FROM Slots
            WHERE DATEADD(MINUTE, Dur,
                DATEADD(MINUTE, Dur, Inicio)) <= Fin
        )
        INSERT INTO @Franjas (Inicio)
        SELECT DISTINCT Inicio
        FROM Slots
        WHERE DATEADD(MINUTE, Dur, Inicio) <= Fin
        OPTION (MAXRECURSION 32767);

        -- 8. Validar jornada laboral
        IF NOT EXISTS (
            SELECT 1
            FROM @Franjas
            WHERE Inicio = @Fecha_Hora
        )
            THROW 50003,
                N'La hora esta fuera del horario del medico.', 1;

        -- 9. Evitar traslapes del medico
        IF EXISTS (
            SELECT 1
            FROM dbo.Citas c WITH (UPDLOCK, HOLDLOCK)
            WHERE c.EmpleadoId = @EmpleadoId
              AND c.Estado <> N'Cancelada'
              AND c.Fecha_Hora < @FinNueva
              AND DATEADD(
                  MINUTE, @Duracion, c.Fecha_Hora
              ) > @Fecha_Hora
        )
        BEGIN
            DECLARE @Proxima DATETIME2(0);

            SELECT @Proxima = MIN(f.Inicio)
            FROM @Franjas f
            WHERE f.Inicio > @Fecha_Hora
              AND NOT EXISTS (
                  SELECT 1
                  FROM dbo.Citas c
                  WHERE c.EmpleadoId = @EmpleadoId
                    AND c.Estado <> N'Cancelada'
                    AND c.Fecha_Hora <
                        DATEADD(MINUTE, @Duracion, f.Inicio)
                    AND DATEADD(
                        MINUTE, @Duracion, c.Fecha_Hora
                    ) > f.Inicio
              )
              AND NOT EXISTS (
                  SELECT 1
                  FROM dbo.Citas c
                  JOIN dbo.Empleados e
                    ON e.EmpleadoId = c.EmpleadoId
                  WHERE c.PacienteId = @PacienteId
                    AND c.Estado IN (
                        N'Programada', N'EnEspera', N'EnAtencion'
                    )
                    AND c.Fecha_Hora <
                        DATEADD(MINUTE, @Duracion, f.Inicio)
                    AND DATEADD(
                        MINUTE,
                        ISNULL(NULLIF(e.DuracionCitaMin, 0), 1440),
                        c.Fecha_Hora
                    ) > f.Inicio
              );

            DECLARE @Msg NVARCHAR(400) =
                CASE
                    WHEN @Proxima IS NULL THEN
                        N'Horario ocupado. No hay mas espacios disponibles ese dia.'
                    ELSE CONCAT(
                        N'Horario ocupado. Proxima hora disponible: ',
                        CONVERT(
                            NVARCHAR(5),
                            CAST(@Proxima AS TIME), 108
                        )
                    )
                END;

            THROW 50004, @Msg, 1;
        END;

        -- 10. Validar seguimiento
        IF @CitaPreviaId IS NOT NULL
           AND NOT EXISTS (
               SELECT 1
               FROM dbo.Citas
               WHERE CitaId = @CitaPreviaId
                 AND PacienteId = @PacienteId
           )
            THROW 50005,
                N'La cita previa no pertenece al paciente.', 1;

        -- 11. Registrar cita
        INSERT INTO dbo.Citas
        (
            PacienteId, EmpleadoId,
            UsuarioRegistroId, Fecha_Hora,
            TipoCita, Motivo
        )
        VALUES
        (
            @PacienteId, @EmpleadoId,
            @UsuarioId, @Fecha_Hora,
            @TipoCita, @Motivo
        );

        SET @CitaId = CONVERT(INT, SCOPE_IDENTITY());

        -- 12. Registrar seguimiento
        IF @CitaPreviaId IS NOT NULL
            INSERT INTO dbo.SeguimientosCitas
            (CitaOrigenId, CitaSeguimientoId)
            VALUES (@CitaPreviaId, @CitaId);

        -- 13. Auditoria
        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId, Accion, Tabla_Modificada,
            RegistroId, VNuevos, Objeto
        )
        VALUES
        (
            @UsuarioId,
            N'INSERT',
            N'Citas',
            CAST(@CitaId AS NVARCHAR(100)),
            CONCAT(
                N'PacienteId=', @PacienteId,
                N'; EmpleadoId=', @EmpleadoId,
                N'; Fecha=',
                CONVERT(NVARCHAR(19), @Fecha_Hora, 120)
            ),
            N'usp_RegistrarCita'
        );

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrSev INT = ERROR_SEVERITY();
        DECLARE @ErrLinea INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(2000) = ERROR_MESSAGE();

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        -- Registrar error en bitacora
        BEGIN TRY
            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId, Accion, Objeto,
                NumeroError, Severidad, Linea, Mensaje
            )
            VALUES
            (
                @UsuarioId,
                N'PROCEDIMIENTO',
                N'usp_RegistrarCita',
                @ErrNum, @ErrSev,
                @ErrLinea, @ErrMsg
            );
        END TRY
        BEGIN CATCH
            SET NOCOUNT ON;
        END CATCH;

        THROW;
    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarEntradaVisitante]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_RegistrarEntradaVisitante]
    @NumeroIdentificacion NVARCHAR(25),
    @Nombre NVARCHAR(100),
    @Apellidos NVARCHAR(200),
    @Telefono NVARCHAR(20),
    @Motivo_Visita NVARCHAR(300),
    @PacienteId INT = NULL,
    @UsuarioEntradaId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @VisitanteId INT;
    DECLARE @NombreRegistrado NVARCHAR(100), @ApellidosRegistrados NVARCHAR(200);
    DECLARE @TelefonoRegistrado NVARCHAR(20), @TelefonoIngresado NVARCHAR(20);
    BEGIN TRY
        BEGIN TRANSACTION;
        -- Validar campos obligatorios.
        IF NULLIF(TRIM(@NumeroIdentificacion), '') IS NULL
            OR NULLIF(TRIM(@Nombre), '') IS NULL
            OR NULLIF(TRIM(@Apellidos), '') IS NULL
            OR NULLIF(TRIM(@Telefono), '') IS NULL
            OR NULLIF(TRIM(@Motivo_Visita), '') IS NULL
            THROW 50001, 'Complete los campos obligatorios.', 1;

        -- Validar existencia del paciente.
        IF @PacienteId IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM dbo.Pacientes WHERE PacienteId = @PacienteId)
            THROW 50002, 'El paciente no existe.', 1;

        -- Recuperar y proteger los datos originales.
        SELECT @VisitanteId = VisitanteId, @NombreRegistrado = Nombre,
            @ApellidosRegistrados = Apellidos, @TelefonoRegistrado = Telefono
        FROM dbo.Visitantes WITH (UPDLOCK, HOLDLOCK)
        WHERE NumeroIdentificacion = @NumeroIdentificacion;

        IF @VisitanteId IS NOT NULL
        BEGIN
            SET @TelefonoIngresado = TRIM(@Telefono);
            SET @TelefonoRegistrado = TRIM(@TelefonoRegistrado);
            IF LEN(@TelefonoRegistrado) = 8
                SET @TelefonoRegistrado = '506' + @TelefonoRegistrado;
            IF LEN(@TelefonoIngresado) = 8
                SET @TelefonoIngresado = '506' + @TelefonoIngresado;
            IF TRIM(@NombreRegistrado) COLLATE Latin1_General_100_CI_AS
                <> TRIM(@Nombre) COLLATE Latin1_General_100_CI_AS
                OR TRIM(@ApellidosRegistrados) COLLATE Latin1_General_100_CI_AS
                <> TRIM(@Apellidos) COLLATE Latin1_General_100_CI_AS
                OR @TelefonoRegistrado <> @TelefonoIngresado
                THROW 50006, 'Esta identificacion ya esta registrada con otros datos personales.', 1;
        END;

        IF @VisitanteId IS NULL
        BEGIN
            INSERT INTO dbo.Visitantes (NumeroIdentificacion, Nombre, Apellidos, Telefono)
            VALUES (@NumeroIdentificacion, @Nombre, @Apellidos, @Telefono);
            SET @VisitanteId = CONVERT(INT, SCOPE_IDENTITY());
        END;

        -- Impedir entradas simultaneas.
        IF EXISTS (SELECT 1 FROM dbo.RegistroVisitas WITH (UPDLOCK, HOLDLOCK)
            WHERE VisitanteId = @VisitanteId AND FechaHoraSalida IS NULL)
            THROW 50003, 'El visitante ya tiene una entrada activa.', 1;

        INSERT INTO dbo.RegistroVisitas (VisitanteId, PacienteId, Motivo_Visita,
            FechaHoraEntrada, UsuarioEntradaId)
        VALUES (@VisitanteId, @PacienteId, @Motivo_Visita, SYSDATETIME(), @UsuarioEntradaId);
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarInformacionClinica]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_RegistrarInformacionClinica]
    @CitaId INT,
    @Diagnostico NVARCHAR(MAX),
    @Observaciones NVARCHAR(MAX) = NULL,
    @ResultadosConsulta NVARCHAR(MAX) = NULL,
    @EnfermedadId INT = NULL,
    @RequiereControl BIT = 0,
    @FechaControlSugerida DATE = NULL,
    @IndicacionesControl NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId'));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);
    DECLARE @DiagnosticoAnterior NVARCHAR(500);

    DECLARE @Accion NVARCHAR(100) =
        N'REGISTRAR_INFORMACION_CLINICA';

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION InformacionClinica;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53040,
                N'No se ha identificado al usuario autenticado.',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53041,
                N'El identificador de cita no es valido.',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @DiagnosticoAnterior = Diagnostico
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53042,
                N'La cita indicada no existe.',
                1;

        -- 5. VALIDAR AUTORIZACION DEL ADMINISTRADOR O MEDICO ASIGNADO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Usuarios AS u WITH (HOLDLOCK)
            INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
                ON e.EmpleadoId = @EmpleadoId
            INNER JOIN dbo.UsuarioRol AS ur WITH (HOLDLOCK)
                ON ur.UsuarioId = u.UsuarioId
            INNER JOIN dbo.Roles AS r WITH (HOLDLOCK)
                ON r.RolId = ur.RolId
            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1
              AND r.Activo = 1
              AND
              (
                  r.Nombre_del_Rol = N'Administrador'
                  OR
                  (
                      r.Nombre_del_Rol = N'Medico'
                      AND u.EmpleadoId = e.EmpleadoId
                  )
              )
        )
            THROW 53043,
                N'El usuario no esta autorizado para gestionar esta cita.',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53044,
                N'El paciente no existe o se encuentra inactivo.',
                1;

        -- 7. VALIDAR ESTADO DE LA CITA.

        IF @Estado <> N'EnAtencion'
            THROW 53045,
                N'Solo se permite registrar informacion clinica durante la atencion.',
                1;

        -- 8. LIMPIAR LOS CAMPOS DE TEXTO.

        SET @Diagnostico =
            NULLIF(LTRIM(RTRIM(@Diagnostico)), N'');

        SET @Observaciones =
            NULLIF(LTRIM(RTRIM(@Observaciones)), N'');

        SET @ResultadosConsulta =
            NULLIF(LTRIM(RTRIM(@ResultadosConsulta)), N'');

        SET @IndicacionesControl =
            NULLIF(LTRIM(RTRIM(@IndicacionesControl)), N'');

        -- 9. VALIDAR DIAGNOSTICO OBLIGATORIO.

        IF NULLIF(
            LTRIM(RTRIM(
                REPLACE(
                    REPLACE(
                        REPLACE(@Diagnostico, NCHAR(9), N' '),
                        NCHAR(10), N' '
                    ),
                    NCHAR(13), N' '
                )
            )), N''
        ) IS NULL
            THROW 53046,
                N'El diagnostico es obligatorio.',
                1;

        -- 10. VALIDAR LONGITUDES SIN TRUNCAR DATOS.

        IF DATALENGTH(@Diagnostico) > 1000
            THROW 53047,
                N'El diagnostico supera la longitud permitida.',
                1;

        IF DATALENGTH(@Observaciones) > 2000
            THROW 53048,
                N'Las observaciones superan la longitud permitida.',
                1;

        IF DATALENGTH(@ResultadosConsulta) > 2000
            THROW 53049,
                N'Los resultados superan la longitud permitida.',
                1;

        IF DATALENGTH(@IndicacionesControl) > 1000
            THROW 53050,
                N'Las indicaciones superan la longitud permitida.',
                1;

        -- 11. VALIDAR ENFERMEDAD, SI FUE SELECCIONADA.

        IF @EnfermedadId IS NOT NULL
           AND NOT EXISTS
           (
               SELECT 1
               FROM dbo.Enfermedades WITH (HOLDLOCK)
               WHERE EnfermedadId = @EnfermedadId
                 AND Activa = 1
           )
            THROW 53051,
                N'La enfermedad seleccionada no existe o esta inactiva.',
                1;

        -- 12. VALIDAR INDICACIONES DE CONTROL.

        IF @RequiereControl IS NULL
            THROW 53052,
                N'Debe indicar si el paciente requiere control.',
                1;

        IF @RequiereControl = 1
           AND @FechaControlSugerida IS NULL
            THROW 53053,
                N'Debe indicar una fecha de control.',
                1;

        IF @RequiereControl = 1
           AND @FechaControlSugerida <
               CAST(SYSDATETIME() AS DATE)
            THROW 53054,
                N'La fecha de control no puede ser anterior al dia actual.',
                1;

        IF @RequiereControl = 0
           AND
           (
               @FechaControlSugerida IS NOT NULL
               OR @IndicacionesControl IS NOT NULL
           )
            THROW 53055,
                N'No corresponde registrar indicaciones de control.',
                1;

        -- 13. EVITAR ACTUALIZACIONES SIN CAMBIOS.

        IF NOT EXISTS
        (
            SELECT
                CONVERT(VARBINARY(MAX), Diagnostico),
                CONVERT(VARBINARY(MAX), Observaciones),
                CONVERT(VARBINARY(MAX), ResultadosConsulta),
                EnfermedadId,
                RequiereControl,
                FechaControlSugerida,
                CONVERT(VARBINARY(MAX), IndicacionesControl)
            FROM dbo.Citas
            WHERE CitaId = @CitaId

            EXCEPT

            SELECT
                CONVERT(VARBINARY(MAX), @Diagnostico),
                CONVERT(VARBINARY(MAX), @Observaciones),
                CONVERT(VARBINARY(MAX), @ResultadosConsulta),
                @EnfermedadId,
                @RequiereControl,
                @FechaControlSugerida,
                CONVERT(VARBINARY(MAX), @IndicacionesControl)
        )
        BEGIN

            IF @TransaccionPropia = 1
                COMMIT TRANSACTION;

            SELECT
                @CitaId AS CitaId,
                N'EnAtencion' AS Estado,
                N'Sin cambios en la informacion clinica'
                    AS Resultado;

            RETURN;

        END;

        -- 14. IDENTIFICAR REGISTRO O ACTUALIZACION.

        IF @DiagnosticoAnterior IS NOT NULL
            SET @Accion =
                N'ACTUALIZAR_INFORMACION_CLINICA';

        -- 15. GUARDAR INFORMACION CLINICA.

        UPDATE dbo.Citas
        SET
            Diagnostico = @Diagnostico,
            Observaciones = @Observaciones,
            ResultadosConsulta = @ResultadosConsulta,
            EnfermedadId = @EnfermedadId,
            RequiereControl = @RequiereControl,
            FechaControlSugerida = @FechaControlSugerida,
            IndicacionesControl = @IndicacionesControl
        WHERE CitaId = @CitaId;

        -- 16. REGISTRAR AUDITORIA.
        -- No copiar informacion clinica sensible.

        INSERT INTO dbo.BitacoraAuditoria
        (
            UsuarioId,
            Accion,
            Tabla_Modificada,
            RegistroId,
            VAnteriores,
            VNuevos,
            Objeto
        )
        VALUES
        (
            @UsuarioId,
            @Accion,
            N'Citas',
            CONVERT(NVARCHAR(100), @CitaId),
            N'Estado=EnAtencion',
            N'Informacion clinica guardada; Estado=EnAtencion',
            N'usp_RegistrarInformacionClinica'
        );

        -- 17. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            N'EnAtencion' AS Estado,
            N'Informacion clinica guardada correctamente'
                AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            CASE
                WHEN ERROR_NUMBER() BETWEEN 53040 AND 53055
                THEN LEFT(ERROR_MESSAGE(), 2000)
                ELSE N'Error interno al guardar informacion clinica.'
            END;

        -- 18. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION InformacionClinica;

        -- 19. REGISTRAR BITACORA DE ERRORES.

        IF @TransaccionPropia = 1
        BEGIN

            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                @UsuarioId,
                @Accion,
                N'usp_RegistrarInformacionClinica',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N'Fallido'
            );

        END;

        THROW;

    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarLlegadaPaciente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[usp_RegistrarLlegadaPaciente]
    @CitaId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @UsuarioId INT =
        TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId'));

    DECLARE @PacienteId INT;
    DECLARE @EmpleadoId INT;
    DECLARE @Estado NVARCHAR(30);
    DECLARE @TipoCita NVARCHAR(20);
    DECLARE @FechaHoraCita DATETIME2(0);
    DECLARE @HoraLlegadaAnterior DATETIME2(0);
    DECLARE @HoraLlegada DATETIME2(0);
    DECLARE @Ahora DATETIME2(7);

    DECLARE @EstadoResultado NVARCHAR(30);
    DECLARE @MensajeResultado NVARCHAR(300);

    DECLARE @TransaccionPropia BIT =
        CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    DECLARE @PuntoGuardado BIT = 0;

    BEGIN TRY

        -- 1. CONTROL DE TRANSACCIONES.

        IF @TransaccionPropia = 1
            BEGIN TRANSACTION;
        ELSE
        BEGIN
            SAVE TRANSACTION RegistrarLlegada;
            SET @PuntoGuardado = 1;
        END;

        -- 2. VALIDAR USUARIO AUTENTICADO.

        IF @UsuarioId IS NULL OR @UsuarioId <= 0
            THROW 53010,
                N'No se ha identificado al usuario autenticado.',
                1;

        -- 3. VALIDAR IDENTIFICADOR DE CITA.

        IF @CitaId IS NULL OR @CitaId <= 0
            THROW 53011,
                N'El identificador de cita no es valido.',
                1;

        -- 4. OBTENER Y BLOQUEAR LA CITA.

        SELECT
            @PacienteId = PacienteId,
            @EmpleadoId = EmpleadoId,
            @Estado = Estado,
            @TipoCita = TipoCita,
            @FechaHoraCita = Fecha_Hora,
            @HoraLlegadaAnterior = HoraLlegada
        FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK)
        WHERE CitaId = @CitaId;

        IF @Estado IS NULL
            THROW 53012,
                N'La cita indicada no existe.',
                1;

        -- 5. VALIDAR ADMINISTRADOR O MEDICO ASIGNADO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Usuarios AS u WITH (HOLDLOCK)
            INNER JOIN dbo.Empleados AS e WITH (HOLDLOCK)
                ON e.EmpleadoId = @EmpleadoId
            INNER JOIN dbo.UsuarioRol AS ur WITH (HOLDLOCK)
                ON ur.UsuarioId = u.UsuarioId
            INNER JOIN dbo.Roles AS r WITH (HOLDLOCK)
                ON r.RolId = ur.RolId
            WHERE u.UsuarioId = @UsuarioId
              AND u.Activo = 1
              AND e.Activo = 1
              AND e.EsMedico = 1
              AND r.Activo = 1
              AND
              (
                  r.Nombre_del_Rol IN (N'Administrador', N'Secretaria', N'Recepcion')
                  OR
                  (
                      r.Nombre_del_Rol = N'Medico'
                      AND u.EmpleadoId = e.EmpleadoId
                  )
              )
        )
            THROW 53013,
                N'El usuario no esta autorizado para gestionar esta cita.',
                1;

        -- 6. VALIDAR PACIENTE ACTIVO.

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Pacientes WITH (HOLDLOCK)
            WHERE PacienteId = @PacienteId
              AND Activo = 1
        )
            THROW 53014,
                N'El paciente no existe o se encuentra inactivo.',
                1;

        -- 7. IMPEDIR LLEGADAS DUPLICADAS.

        IF @HoraLlegadaAnterior IS NOT NULL
            THROW 53015,
                N'La llegada del paciente ya fue registrada.',
                1;

        -- 8. VALIDAR ESTADO DE LA CITA.

        IF @Estado = N'NoAsistio'
            THROW 53019,
                N'El paciente perdio la cita por inasistencia.',
                1;

        IF @Estado <> N'Programada'
            THROW 53016,
                N'Solo se permite registrar llegadas de citas programadas.',
                1;

        -- 9. OBTENER FECHA Y HORA DEL SERVIDOR.

        SET @Ahora = SYSDATETIME();

        -- 10. VALIDAR LLEGADA TARDIA.
        -- EXCLUIR EMERGENCIAS.

        IF @TipoCita IN (N'Consulta', N'Revision')
           AND @Ahora > @FechaHoraCita
        BEGIN

            UPDATE dbo.Citas
            SET Estado = N'NoAsistio'
            WHERE CitaId = @CitaId
              AND Estado = N'Programada'
              AND HoraLlegada IS NULL;

            -- REGISTRAR AUDITORIA DE INASISTENCIA.

            INSERT INTO dbo.BitacoraAuditoria
            (
                UsuarioId,
                Accion,
                Tabla_Modificada,
                RegistroId,
                VAnteriores,
                VNuevos,
                Objeto
            )
            VALUES
            (
                @UsuarioId,
                N'MARCAR_NO_ASISTIO',
                N'Citas',
                CONVERT(NVARCHAR(100), @CitaId),
                N'Estado=Programada; HoraLlegada=NULL',
                CONCAT(
                    N'Estado=NoAsistio;',
                    N' Motivo=Llegada tardia;',
                    N' FechaHoraProgramada=',
                    CONVERT(NVARCHAR(30), @FechaHoraCita, 126),
                    N'; FechaHoraIntento=',
                    CONVERT(NVARCHAR(30), @Ahora, 126)
                ),
                N'usp_RegistrarLlegadaPaciente'
            );

            SET @EstadoResultado = N'NoAsistio';

            SET @MensajeResultado =
                N'El paciente perdio la cita por llegar despues de la hora programada.';

        END
        ELSE
        BEGIN

            -- 11. VALIDAR LLEGADAS ANTICIPADAS.

            IF @TipoCita IN (N'Consulta', N'Revision')
            BEGIN

                IF CONVERT(DATE, @Ahora) <>
                   CONVERT(DATE, @FechaHoraCita)
                    THROW 53017,
                        N'La llegada solo puede registrarse el dia de la cita programada.',
                        1;

            END;

            -- 12. REGISTRAR LLEGADA VALIDA.
            -- CONSERVAR PRECISION DE SEGUNDOS SIN REDONDEAR.

            SET @HoraLlegada = DATEADD
            (
                SECOND,
                DATEDIFF(
                    SECOND,
                    CONVERT(DATE, @Ahora),
                    @Ahora
                ),
                CONVERT(DATETIME2(0), CONVERT(DATE, @Ahora))
            );

            UPDATE dbo.Citas
            SET
                HoraLlegada = @HoraLlegada,
                Estado = N'EnEspera'
            WHERE CitaId = @CitaId;

            -- 13. REGISTRAR AUDITORIA DE LLEGADA.

            INSERT INTO dbo.BitacoraAuditoria
            (
                UsuarioId,
                Accion,
                Tabla_Modificada,
                RegistroId,
                VAnteriores,
                VNuevos,
                Objeto
            )
            VALUES
            (
                @UsuarioId,
                N'REGISTRAR_LLEGADA',
                N'Citas',
                CONVERT(NVARCHAR(100), @CitaId),
                N'Estado=Programada; HoraLlegada=NULL',
                CONCAT(
                    N'Estado=EnEspera; HoraLlegada=',
                    CONVERT(NVARCHAR(30), @HoraLlegada, 126)
                ),
                N'usp_RegistrarLlegadaPaciente'
            );

            -- Notificación de llegada, integrada desde HU36 de Carlos.
            -- Una sola transacción. No se repite por destinatario.
            INSERT INTO dbo.BitacoraNotificaciones
            (
                PacienteId, CitaId, Mensaje, EstadoEnvio, UsuarioDestinoId
            )
            SELECT
                @PacienteId,
                @CitaId,
                CASE WHEN dest.UsuarioId = @UsuarioId
                     THEN CONCAT(N'Llegada registrada: cita #', @CitaId,
                                 N'; paciente en espera.')
                     ELSE CONCAT(N'El paciente de la cita #', @CitaId,
                                 N' llegó y está en espera.')
                END,
                N'Pendiente',
                dest.UsuarioId
            FROM
            (
                SELECT @UsuarioId AS UsuarioId
                UNION
                SELECT u.UsuarioId
                FROM dbo.Usuarios u
                WHERE u.EmpleadoId = @EmpleadoId AND u.Activo = 1
            ) AS dest
            JOIN dbo.Usuarios uActivos
              ON uActivos.UsuarioId = dest.UsuarioId AND uActivos.Activo = 1;

            SET @EstadoResultado = N'EnEspera';

            SET @MensajeResultado =
                N'Llegada registrada correctamente';

        END;

        -- 14. CONFIRMAR OPERACION.

        IF @TransaccionPropia = 1
            COMMIT TRANSACTION;

        SELECT
            @CitaId AS CitaId,
            @HoraLlegada AS HoraLlegada,
            @EstadoResultado AS Estado,
            @MensajeResultado AS Resultado;

    END TRY
    BEGIN CATCH

        DECLARE @NumeroError INT = ERROR_NUMBER();
        DECLARE @Severidad INT = ERROR_SEVERITY();
        DECLARE @Linea INT = ERROR_LINE();

        DECLARE @Mensaje NVARCHAR(2000) =
            LEFT(ERROR_MESSAGE(), 2000);

        -- 15. REVERTIR OPERACION.

        IF @TransaccionPropia = 1
           AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        ELSE IF @TransaccionPropia = 0
            AND @PuntoGuardado = 1
            AND XACT_STATE() = 1
            ROLLBACK TRANSACTION RegistrarLlegada;

        -- 16. REGISTRAR ERROR.

        IF @TransaccionPropia = 1
        BEGIN

            INSERT INTO dbo.BitacoraErrores
            (
                UsuarioId,
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje,
                Resultado
            )
            VALUES
            (
                @UsuarioId,
                N'REGISTRAR_LLEGADA',
                N'usp_RegistrarLlegadaPaciente',
                @NumeroError,
                @Severidad,
                @Linea,
                @Mensaje,
                N'Fallido'
            );

        END;

        THROW;

    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarNotificacion]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   PROCEDURE [dbo].[usp_RegistrarNotificacion]
    @PacienteId INT = NULL,
    @CitaId INT = NULL,
    @Mensaje NVARCHAR(MAX),
    @EstadoEnvio NVARCHAR(20) = N'Pendiente',
    @NotificacionId BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @PacienteDeCita INT;
    BEGIN TRY
        IF @Mensaje IS NULL OR LEN(LTRIM(RTRIM(@Mensaje))) = 0 THROW 51120, N'El mensaje no puede estar vacio.', 1;
        IF @EstadoEnvio IS NULL OR @EstadoEnvio NOT IN (N'Pendiente', N'Enviada', N'Fallida') THROW 51121, N'El estado de envio no es valido.', 1;
        IF LEN(@Mensaje) > 2000 THROW 51125, N'El mensaje supera el maximo de 2000 caracteres.', 1;
        BEGIN TRANSACTION;
        IF @CitaId IS NOT NULL
        BEGIN
            SELECT @PacienteDeCita = PacienteId FROM dbo.Citas WITH (UPDLOCK, HOLDLOCK) WHERE CitaId = @CitaId;
            IF @PacienteDeCita IS NULL THROW 51122, N'La cita indicada no existe.', 1;
            IF @PacienteId IS NULL SET @PacienteId = @PacienteDeCita;
            ELSE IF @PacienteId <> @PacienteDeCita THROW 51123, N'La cita no pertenece al paciente indicado.', 1;
        END;
        IF @PacienteId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Pacientes WITH (UPDLOCK, HOLDLOCK) WHERE PacienteId = @PacienteId)
            THROW 51124, N'El paciente indicado no existe.', 1;
        INSERT INTO dbo.BitacoraNotificaciones (PacienteId, CitaId, Mensaje, EstadoEnvio, FechaHora)
        VALUES (@PacienteId, @CitaId, LTRIM(RTRIM(@Mensaje)), @EstadoEnvio, SYSDATETIME());
        SET @NotificacionId = CONVERT(BIGINT, SCOPE_IDENTITY());
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
    
GO
GRANT EXECUTE ON [dbo].[usp_RegistrarNotificacion] TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarPaciente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO



-- Procedimientos de registro controlado de pacientes.

CREATE   PROCEDURE [dbo].[usp_RegistrarPaciente]
    @NumeroIdentificacion NVARCHAR(25),
    @Nombre NVARCHAR(100),
    @Apellidos NVARCHAR(130),
    @FechaNacimiento DATE,
    @Genero NVARCHAR(15),
    @TipoSangre NVARCHAR(3),
    @NumeroTelefono NVARCHAR(20),
    @Correo NVARCHAR(200),
    @Direccion NVARCHAR(250),
    @ContactoEmergencia NVARCHAR(100),
    @TelefonoEmergencia NVARCHAR(20),
    @PacienteId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @PacienteId = NULL;

    IF @NumeroIdentificacion IS NULL
       OR DATALENGTH(@NumeroIdentificacion) = 0
       OR @NumeroIdentificacion COLLATE Latin1_General_100_BIN2 LIKE N'%[^0-9]%'
       OR DATALENGTH(@NumeroIdentificacion) <> DATALENGTH(RTRIM(@NumeroIdentificacion))
        THROW 51100, N'El paciente normal necesita una identificacion numerica valida.', 1;

    IF NULLIF(LTRIM(RTRIM(@Nombre)), N'') IS NULL
       OR NULLIF(LTRIM(RTRIM(@Apellidos)), N'') IS NULL
        THROW 51101, N'Nombre y apellidos son obligatorios.', 1;

    IF @FechaNacimiento IS NULL OR @FechaNacimiento > CONVERT(DATE, SYSDATETIME())
        THROW 51102, N'La fecha de nacimiento no es valida.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.Pacientes (
            Numero_Identificacion, Nombre, Apellidos, Fecha_Nacimiento,
            Genero, TipoSangre, Numero_Telefono, Correo, Direccion,
            ContactoEmergencia, TelefonoEmergencia
        ) VALUES (
            @NumeroIdentificacion, @Nombre, @Apellidos, @FechaNacimiento,
            @Genero, @TipoSangre, @NumeroTelefono, @Correo, @Direccion,
            @ContactoEmergencia, @TelefonoEmergencia
        );

        SET @PacienteId = CONVERT(INT, SCOPE_IDENTITY());
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @PacienteId = NULL;
        THROW;
    END CATCH;
END;
GO
GRANT EXECUTE ON [dbo].[usp_RegistrarPaciente] TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarRecienNacido]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_RegistrarRecienNacido]
    @MadrePacienteId INT,
    @EmpleadoId INT,
    @Nombre NVARCHAR(100),
    @Apellidos NVARCHAR(130),
    @Genero NVARCHAR(15),
    @NumeroTelefono NVARCHAR(20),
    @Direccion NVARCHAR(250),
    @ContactoEmergencia NVARCHAR(100),
    @TelefonoEmergencia NVARCHAR(20),
    @FechaHoraNacimiento DATETIME2,
    @TipoParto NVARCHAR(30),
    @SemanasGestacion TINYINT = NULL,
    @PesoEnGramos INT = NULL,
    @TallaCentimetros DECIMAL(6,2) = NULL,
    @Apgar1Min TINYINT = NULL,
    @Apgar5Min TINYINT = NULL,
    @Respiracion NVARCHAR(100) = NULL,
    @EstadoSalud NVARCHAR(150) = NULL,
    @Malformaciones NVARCHAR(400) = NULL,
    @ObservacionesMedicas NVARCHAR(500) = NULL,
    @BebePacienteId INT = NULL OUTPUT,
    @NacimientoId INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @BebePacienteId = NULL;
    SET @NacimientoId = NULL;

    IF NULLIF(LTRIM(RTRIM(@Nombre)), N'') IS NULL
       OR NULLIF(LTRIM(RTRIM(@Apellidos)), N'') IS NULL
        THROW 51030, N'El nombre y los apellidos del bebe son obligatorios.', 1;

    IF @FechaHoraNacimiento IS NULL OR @FechaHoraNacimiento > SYSDATETIME()
        THROW 51032, N'La fecha de nacimiento no es valida.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.Pacientes
        WHERE PacienteId = @MadrePacienteId AND Activo = 1
    )
        THROW 51033, N'La madre no existe o esta inactiva.', 1;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.Empleados
        WHERE EmpleadoId = @EmpleadoId AND Activo = 1 AND EsMedico = 1
    )
        THROW 51034, N'El medico no existe, esta inactivo o no es medico.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.Pacientes (
            Numero_Identificacion, Nombre, Apellidos, Fecha_Nacimiento,
            Genero, TipoSangre, Numero_Telefono, Correo, Direccion,
            ContactoEmergencia, TelefonoEmergencia
        ) VALUES (
            NULL, @Nombre, @Apellidos, CONVERT(DATE, @FechaHoraNacimiento),
            @Genero, N'ND', @NumeroTelefono, N'No determinado', @Direccion,
            @ContactoEmergencia, @TelefonoEmergencia
        );

        SET @BebePacienteId = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.Nacimientos (
            MadrePacienteId, BebePacienteId, EmpleadoId,
            Fecha_Hora_Nacimiento, TipoParto, Semanas_Gestacion,
            Peso_en_Gramos, Talla_Centimetros, Apgar1Min, Apgar5Min,
            Respiracion, EstadoSalud, Mal_formaciones_Observadas,
            Observaciones_Medicas
        ) VALUES (
            @MadrePacienteId, @BebePacienteId, @EmpleadoId,
            @FechaHoraNacimiento, @TipoParto, @SemanasGestacion,
            @PesoEnGramos, @TallaCentimetros, @Apgar1Min, @Apgar5Min,
            @Respiracion, @EstadoSalud, @Malformaciones,
            @ObservacionesMedicas
        );

        SET @NacimientoId = CONVERT(INT, SCOPE_IDENTITY());
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @BebePacienteId = NULL;
        SET @NacimientoId = NULL;
        THROW;
    END CATCH;
END;
GO
GRANT EXECUTE ON [dbo].[usp_RegistrarRecienNacido] TO [rol_registro_pacientes] AS [dbo]
GO
/****** Object:  StoredProcedure [dbo].[usp_RegistrarSalidaVisitante]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_RegistrarSalidaVisitante]
    @RegistroVisitaId INT,
    @UsuarioSalidaId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        IF NOT EXISTS (SELECT 1 FROM dbo.RegistroVisitas WITH (UPDLOCK, HOLDLOCK)
            WHERE RegistroVisitaId = @RegistroVisitaId)
            THROW 50004, 'El registro de visita no existe.', 1;
        IF EXISTS (SELECT 1 FROM dbo.RegistroVisitas
            WHERE RegistroVisitaId = @RegistroVisitaId AND FechaHoraSalida IS NOT NULL)
            THROW 50005, 'La salida ya fue registrada.', 1;
        UPDATE dbo.RegistroVisitas
        SET FechaHoraSalida = SYSDATETIME(), UsuarioSalidaId = @UsuarioSalidaId
        WHERE RegistroVisitaId = @RegistroVisitaId;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
/****** Object:  StoredProcedure [dbo].[usp_VincularClientePaciente]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE PROCEDURE [dbo].[usp_VincularClientePaciente]
    @ClienteId INT,
    @PacienteId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRAN;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.Clientes WHERE ClienteId = @ClienteId
        ) OR NOT EXISTS (
            SELECT 1 FROM dbo.Pacientes WHERE PacienteId = @PacienteId
        )
            THROW 51020, N'Cliente o paciente inexistente.', 1;

        INSERT INTO dbo.ClientePaciente (ClienteId, PacienteId)
        VALUES (@ClienteId, @PacienteId);

        INSERT INTO dbo.BitacoraAuditoria
            (Accion, Tabla_Modificada, RegistroId, Objeto)
        VALUES
            (N'VINCULAR', N'ClientePaciente', CONVERT(NVARCHAR(100), @ClienteId), N'usp_VincularClientePaciente');

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH
END;
GO
/****** Object:  Trigger [dbo].[TR_ArticulosVentas_ProtegerPagadas]    Script Date: 07/12/2026 01:01:52 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- 06. TRIGGERS


CREATE TRIGGER [dbo].[TR_ArticulosVentas_ProtegerPagadas]
ON [dbo].[ArticulosVentas]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Impedir agregar o modificar articulos
    -- que pertenezcan a ventas pagadas.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.Ventas AS v
            ON i.VentaId = v.VentaId
        WHERE v.Estado = N'Pagada'
    )
    OR EXISTS (
        -- Impedir modificar, mover o eliminar
        -- articulos de ventas ya pagadas.
        SELECT 1
        FROM deleted AS d
        INNER JOIN dbo.Ventas AS v
            ON d.VentaId = v.VentaId
        WHERE v.Estado = N'Pagada'
    )
    BEGIN
        THROW 51040,
            'No se pueden modificar los articulos de una venta pagada.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[ArticulosVentas] ENABLE TRIGGER [TR_ArticulosVentas_ProtegerPagadas]
GO
/****** Object:  Trigger [dbo].[TR_ArticulosVentas_ProtegerSalida]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [dbo].[TR_ArticulosVentas_ProtegerSalida]
ON [dbo].[ArticulosVentas]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Proteger el producto vendido
    IF UPDATE(InventarioId)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.MovimientosInventario AS m
                ON i.ArticulosVentasId = m.ArticulosVentasId
            WHERE m.TipoMovimiento = N'SalidaVenta'
              AND i.InventarioId <> m.InventarioId
        )
        BEGIN
            THROW 51031,
                'No se puede cambiar el producto porque ya existe una salida de inventario.',
                1;
        END;
    END;

    -- 2. Proteger la cantidad vendida
    IF UPDATE(Cantidad)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.MovimientosInventario AS m
                ON i.ArticulosVentasId = m.ArticulosVentasId
            WHERE m.TipoMovimiento = N'SalidaVenta'
              AND i.Cantidad <> m.Cantidad
        )
        BEGIN
            THROW 51033,
                'No se puede modificar la cantidad porque ya existe una salida de inventario.',
                1;
        END;
    END;
END;
GO
ALTER TABLE [dbo].[ArticulosVentas] ENABLE TRIGGER [TR_ArticulosVentas_ProtegerSalida]
GO
/****** Object:  Trigger [dbo].[TR_Citas_ProtegerHistorialMedico]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_Citas_ProtegerHistorialMedico]
ON [dbo].[Citas]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. PROTEGER HISTORIAL MEDICO.

    IF UPDATE(PacienteId) OR UPDATE(Estado)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.HistorialMedico AS h
                ON h.CitaId = i.CitaId
            WHERE h.PacienteId <> i.PacienteId
               OR i.Estado <> N'Atendida'
        )
        BEGIN
            THROW 51016,
                N'No se puede modificar la cita: existen registros de historial medico asociados que requieren el mismo paciente y estado Atendida.',
                1;
        END;
    END;

    -- 2. PROTEGER PACIENTE Y MEDICO DE INCAPACIDADES.

    IF UPDATE(PacienteId) OR UPDATE(EmpleadoId)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.RecomendacionesReposo AS r
                ON r.CitaId = i.CitaId
            WHERE r.PacienteId <> i.PacienteId
               OR r.EmpleadoId <> i.EmpleadoId
        )
        BEGIN
            THROW 52103,
                N'No se puede modificar la cita: existen incapacidades vinculadas al paciente y medico originales.',
                1;
        END;
    END;

    -- 3. PROTEGER ESTADO DE CITAS CON INCAPACIDADES.

    IF UPDATE(Estado)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.RecomendacionesReposo AS r
                ON r.CitaId = i.CitaId
            WHERE i.Estado <> N'Atendida'
        )
        BEGIN
            THROW 52104,
                N'No se puede cambiar el estado: la cita tiene incapacidades vinculadas y debe permanecer Atendida.',
                1;
        END;
    END;

    -- 4. IMPEDIR CAMBIOS DE ESTADO EN CITAS ATENDIDAS.

    IF UPDATE(Estado)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d
                ON d.CitaId = i.CitaId
            WHERE d.Estado = N'Atendida'
              AND i.Estado <> N'Atendida'
        )
        BEGIN
            THROW 52105,
                N'No se puede cambiar el estado de una cita atendida.',
                1;
        END;
    END;

    -- 5. IMPEDIR LA REACTIVACION DE CITAS PERDIDAS.
    -- Aplicar solamente a consultas y revisiones.

    IF UPDATE(Estado) OR UPDATE(TipoCita)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d
                ON d.CitaId = i.CitaId
            WHERE d.Estado = N'NoAsistio'
              AND d.TipoCita IN (N'Consulta', N'Revision')
              AND
              (
                  i.Estado <> N'NoAsistio'
                  OR i.TipoCita <> d.TipoCita
              )
        )
        BEGIN
            THROW 53420,
                N'No se puede reactivar una cita perdida por inasistencia. Debe registrarse una nueva cita.',
                1;
        END;
    END;

END;
GO
ALTER TABLE [dbo].[Citas] ENABLE TRIGGER [TR_Citas_ProtegerHistorialMedico]
GO
/****** Object:  Trigger [dbo].[TR_Citas_ProtegerOrdenSeguimientos]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Citas_ProtegerOrdenSeguimientos]
ON [dbo].[Citas]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo revisar cambios de fecha
    IF NOT UPDATE(Fecha_Hora)
        RETURN;

    -- Verificar el orden de las citas relacionadas
    IF EXISTS (
        SELECT 1
        FROM dbo.SeguimientosCitas AS sc

        INNER JOIN dbo.Citas AS origen
            ON origen.CitaId = sc.CitaOrigenId

        INNER JOIN dbo.Citas AS seguimiento
            ON seguimiento.CitaId = sc.CitaSeguimientoId

        WHERE seguimiento.Fecha_Hora <= origen.Fecha_Hora

          -- Revisar solo relaciones afectadas
          AND (
              EXISTS (
                  SELECT 1
                  FROM inserted AS i
                  WHERE i.CitaId = sc.CitaOrigenId
              )
              OR EXISTS (
                  SELECT 1
                  FROM inserted AS i
                  WHERE i.CitaId = sc.CitaSeguimientoId
              )
          )
    )
    BEGIN
        THROW 51018,
            N'No se puede modificar la fecha: el seguimiento debe ser posterior a la cita original.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[Citas] ENABLE TRIGGER [TR_Citas_ProtegerOrdenSeguimientos]
GO
/****** Object:  Trigger [dbo].[TR_Citas_ProtegerSeguimientos]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_Citas_ProtegerSeguimientos]
ON [dbo].[Citas] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(PacienteId)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM dbo.SeguimientosCitas AS sc
            INNER JOIN dbo.Citas AS origen ON origen.CitaId = sc.CitaOrigenId
            INNER JOIN dbo.Citas AS seguimiento ON seguimiento.CitaId = sc.CitaSeguimientoId
            WHERE origen.PacienteId <> seguimiento.PacienteId
              AND (sc.CitaOrigenId IN (SELECT CitaId FROM inserted)
                   OR sc.CitaSeguimientoId IN (SELECT CitaId FROM inserted))
        ) THROW 51015, N'No se puede cambiar el paciente: existen seguimientos incompatibles.', 1;
    END;
    IF UPDATE(TipoCita)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted AS i INNER JOIN deleted AS d ON d.CitaId = i.CitaId
            INNER JOIN dbo.ReagendamientosCitas AS r WITH (UPDLOCK, HOLDLOCK) ON r.CitaPrioritariaId = i.CitaId
            WHERE d.TipoCita = N'Emergencia' AND i.TipoCita <> N'Emergencia'
        ) THROW 51504, N'No se puede cambiar el tipo de una emergencia vinculada a un reagendamiento.', 1;
    END;
    IF UPDATE(TipoCita)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i INNER JOIN deleted d ON d.CitaId = i.CitaId
            INNER JOIN dbo.DocumentosEmergencias doc WITH (UPDLOCK, HOLDLOCK) ON doc.CitaId = i.CitaId
            WHERE d.TipoCita = N'Emergencia' AND i.TipoCita <> N'Emergencia'
        ) THROW 51607, N'No se puede cambiar el tipo de una emergencia con documentos asociados.', 1;
    END;
    IF UPDATE(PacienteId)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i INNER JOIN deleted d ON d.CitaId = i.CitaId
            INNER JOIN dbo.DocumentosEmergencias doc WITH (UPDLOCK, HOLDLOCK) ON doc.CitaId = i.CitaId
            WHERE i.PacienteId <> d.PacienteId
        ) THROW 51608, N'No se puede cambiar el paciente de una emergencia con documentos asociados.', 1;
    END;
END;
    
GO
ALTER TABLE [dbo].[Citas] ENABLE TRIGGER [TR_Citas_ProtegerSeguimientos]
GO
/****** Object:  Trigger [dbo].[TR_Citas_ValidarDisponibilidadMedica]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_Citas_ValidarDisponibilidadMedica]
ON [dbo].[Citas]
AFTER INSERT, UPDATE
AS
BEGIN

    SET NOCOUNT ON;

    -- =================================================
    -- 1. VALIDAR DISPONIBILIDAD MEDICA.
    -- CONSERVAR LAS VALIDACIONES EXISTENTES.
    -- =================================================

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i

        LEFT JOIN deleted AS d
            ON d.CitaId = i.CitaId

        LEFT JOIN dbo.Empleados AS e
            ON e.EmpleadoId = i.EmpleadoId

        WHERE i.TipoCita IN
        (
            N'Consulta',
            N'Revision'
        )

        AND i.Estado IN
        (
            N'Programada',
            N'EnEspera',
            N'EnAtencion'
        )

        AND
        (
            d.CitaId IS NULL

            OR i.Fecha_Hora <> d.Fecha_Hora

            OR i.EmpleadoId <> d.EmpleadoId

            OR i.TipoCita <> d.TipoCita

            OR d.Estado NOT IN
            (
                N'Programada',
                N'EnEspera',
                N'EnAtencion'
            )
        )

        AND
        (
            e.EmpleadoId IS NULL

            OR e.Activo = 0

            OR e.EsMedico = 0

            OR e.DuracionCitaMin IS NULL

            OR e.DuracionCitaMin <= 0

            OR NOT EXISTS
            (
                SELECT 1
                FROM dbo.DisponibilidadMedicaSemanal AS h

                WHERE h.EmpleadoId = i.EmpleadoId

                  AND h.Activo = 1

                  -- Lunes = 1, domingo = 7.

                  AND h.DiaSemana =
                  (
                      (
                          (
                              DATEDIFF
                              (
                                  DAY,
                                  '19000101',
                                  CONVERT(DATE, i.Fecha_Hora)
                              ) % 7
                          ) + 7
                      ) % 7
                  ) + 1

                  -- Inicio dentro de la jornada.

                  AND CONVERT(TIME(0), i.Fecha_Hora)
                      >= h.HoraInicio

                  -- Finalizacion dentro de la jornada.

                  AND DATEDIFF
                  (
                      SECOND,
                      h.HoraInicio,
                      CONVERT(TIME(0), i.Fecha_Hora)
                  )
                  + (CONVERT(INT, e.DuracionCitaMin) * 60)

                  <= DATEDIFF
                  (
                      SECOND,
                      h.HoraInicio,
                      h.HoraFin
                  )

                  -- Respetar las franjas autorizadas.

                  AND DATEDIFF
                  (
                      SECOND,
                      h.HoraInicio,
                      CONVERT(TIME(0), i.Fecha_Hora)
                  )
                  %
                  NULLIF
                  (
                      CONVERT(INT, e.DuracionCitaMin) * 60,
                      0
                  ) = 0
            )
        )
    )
    BEGIN

        THROW 53910,
            N'La cita no cumple con la disponibilidad medica, la jornada laboral o las franjas horarias autorizadas.',
            1;

    END;

    -- =================================================
    -- 2. IDENTIFICAR CITAS QUE REQUIEREN VALIDACION
    -- DE TRASLAPES.
    -- =================================================

    DECLARE @CitasAfectadas TABLE
    (
        CitaId INT PRIMARY KEY,
        PacienteId INT,
        EmpleadoId INT,
        FechaInicio DATETIME2(0),
        FechaFin DATETIME2(0)
    );

    INSERT INTO @CitasAfectadas
    (
        CitaId,
        PacienteId,
        EmpleadoId,
        FechaInicio,
        FechaFin
    )
    SELECT
        i.CitaId,
        i.PacienteId,
        i.EmpleadoId,
        i.Fecha_Hora,

        DATEADD
        (
            MINUTE,

            CASE
                WHEN e.DuracionCitaMin > 0
                    THEN e.DuracionCitaMin
                ELSE 1440
            END,

            i.Fecha_Hora
        )

    FROM inserted AS i

    LEFT JOIN deleted AS d
        ON d.CitaId = i.CitaId

    INNER JOIN dbo.Empleados AS e
        ON e.EmpleadoId = i.EmpleadoId

    WHERE i.TipoCita IN
    (
        N'Consulta',
        N'Revision'
    )

    AND i.Estado IN
    (
        N'Programada',
        N'EnEspera',
        N'EnAtencion'
    )

    AND
    (
        d.CitaId IS NULL

        OR i.Fecha_Hora <> d.Fecha_Hora

        OR i.EmpleadoId <> d.EmpleadoId

        OR i.PacienteId <> d.PacienteId

        OR i.TipoCita <> d.TipoCita

        OR d.Estado NOT IN
        (
            N'Programada',
            N'EnEspera',
            N'EnAtencion'
        )
    );

    -- No revisar operaciones que no modifican
    -- la programacion de citas activas.

    IF NOT EXISTS
    (
        SELECT 1
        FROM @CitasAfectadas
    )
        RETURN;

    -- =================================================
    -- 3. IMPEDIR TRASLAPES DEL PACIENTE.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM @CitasAfectadas AS i

        INNER JOIN dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)
            ON c.PacienteId = i.PacienteId
           AND c.CitaId <> i.CitaId

        INNER JOIN dbo.Empleados AS e
            ON e.EmpleadoId = c.EmpleadoId

        WHERE c.Estado IN
        (
            N'Programada',
            N'EnEspera',
            N'EnAtencion'
        )

        AND c.Fecha_Hora < i.FechaFin

        AND DATEADD
        (
            MINUTE,

            CASE
                WHEN e.DuracionCitaMin > 0
                    THEN e.DuracionCitaMin
                ELSE 1440
            END,

            c.Fecha_Hora

        ) > i.FechaInicio
    )
    BEGIN

        THROW 53911,
            N'El paciente ya tiene otra cita activa con horario traslapado.',
            1;

    END;

    -- =================================================
    -- 4. IMPEDIR TRASLAPES DEL MEDICO.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM @CitasAfectadas AS i

        INNER JOIN dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)
            ON c.EmpleadoId = i.EmpleadoId
           AND c.CitaId <> i.CitaId

        INNER JOIN dbo.Empleados AS e
            ON e.EmpleadoId = c.EmpleadoId

        WHERE c.Estado IN
        (
            N'Programada',
            N'EnEspera',
            N'EnAtencion'
        )

        AND c.Fecha_Hora < i.FechaFin

        AND DATEADD
        (
            MINUTE,

            CASE
                WHEN e.DuracionCitaMin > 0
                    THEN e.DuracionCitaMin
                ELSE 1440
            END,

            c.Fecha_Hora

        ) > i.FechaInicio
    )
    BEGIN

        THROW 53912,
            N'El medico ya tiene otra cita activa con horario traslapado.',
            1;

    END;

END;
GO
ALTER TABLE [dbo].[Citas] ENABLE TRIGGER [TR_Citas_ValidarDisponibilidadMedica]
GO
/****** Object:  Trigger [dbo].[TR_DisponibilidadMedicaSemanal_ValidarBloques]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_DisponibilidadMedicaSemanal_ValidarBloques]
ON [dbo].[DisponibilidadMedicaSemanal]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Ahora DATETIME2(7) = SYSDATETIME();

    -- =================================================
    -- 1. VALIDAR MEDICO ACTIVO Y DURACION.
    -- =================================================

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i

        LEFT JOIN dbo.Empleados AS e
            WITH (UPDLOCK, HOLDLOCK)
            ON e.EmpleadoId = i.EmpleadoId

        WHERE i.Activo = 1

          AND
          (
              e.EmpleadoId IS NULL
              OR e.Activo = 0
              OR e.EsMedico = 0
              OR e.DuracionCitaMin IS NULL
              OR e.DuracionCitaMin <= 0
          )
    )
    BEGIN

        THROW 54410,
            N'Solo se permite registrar disponibilidad para medicos activos con una duracion de cita valida.',
            1;

    END;

    -- =================================================
    -- 2. IMPEDIR TRASLAPES DE BLOQUES ACTIVOS.
    -- =================================================

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i

        INNER JOIN dbo.DisponibilidadMedicaSemanal AS h
            WITH (UPDLOCK, HOLDLOCK)
            ON h.EmpleadoId = i.EmpleadoId
           AND h.DiaSemana = i.DiaSemana
           AND h.BloqueId <> i.BloqueId

        WHERE i.Activo = 1
          AND h.Activo = 1

          AND i.HoraInicio < h.HoraFin
          AND i.HoraFin > h.HoraInicio
    )
    BEGIN

        THROW 54411,
            N'El medico ya tiene un bloque de disponibilidad activo con horario traslapado.',
            1;

    END;

    -- =================================================
    -- 3. IDENTIFICAR BLOQUES MODIFICADOS O ELIMINADOS.
    -- =================================================

    DECLARE @BloquesAfectados TABLE
    (
        EmpleadoId INT,
        DiaSemana INT,

        PRIMARY KEY (EmpleadoId, DiaSemana)
    );

    INSERT INTO @BloquesAfectados
    (
        EmpleadoId,
        DiaSemana
    )
    SELECT DISTINCT
        d.EmpleadoId,
        d.DiaSemana

    FROM deleted AS d

    LEFT JOIN inserted AS i
        ON i.BloqueId = d.BloqueId

    WHERE d.Activo = 1

      AND
      (
          i.BloqueId IS NULL
          OR i.Activo = 0
          OR i.EmpleadoId <> d.EmpleadoId
          OR i.DiaSemana <> d.DiaSemana
          OR i.HoraInicio <> d.HoraInicio
          OR i.HoraFin <> d.HoraFin
      );

    -- =================================================
    -- 4. PROTEGER CITAS FUTURAS PENDIENTES.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)

        INNER JOIN dbo.Empleados AS e
            ON e.EmpleadoId = c.EmpleadoId

        INNER JOIN @BloquesAfectados AS b
            ON b.EmpleadoId = c.EmpleadoId

           AND b.DiaSemana =
           (
               (
                   (
                       DATEDIFF
                       (
                           DAY,
                           '19000101',
                           CONVERT(DATE, c.Fecha_Hora)
                       ) % 7
                   ) + 7
               ) % 7
           ) + 1

        WHERE c.Fecha_Hora >= @Ahora

          AND c.TipoCita IN
          (
              N'Consulta',
              N'Revision'
          )

          AND c.Estado IN
          (
              N'Programada',
              N'EnEspera',
              N'EnAtencion'
          )

          -- Comprobar que la cita conserve al menos
          -- un bloque de disponibilidad valido.

          AND NOT EXISTS
          (
              SELECT 1

              FROM dbo.DisponibilidadMedicaSemanal AS h
                  WITH (UPDLOCK, HOLDLOCK)

              WHERE h.EmpleadoId = c.EmpleadoId
                AND h.DiaSemana = b.DiaSemana
                AND h.Activo = 1

                AND CONVERT(TIME(0), c.Fecha_Hora)
                    >= h.HoraInicio

                AND DATEDIFF
                (
                    SECOND,
                    h.HoraInicio,
                    CONVERT(TIME(0), c.Fecha_Hora)
                )
                + (CONVERT(INT, e.DuracionCitaMin) * 60)

                <= DATEDIFF
                (
                    SECOND,
                    h.HoraInicio,
                    h.HoraFin
                )

                AND DATEDIFF
                (
                    SECOND,
                    h.HoraInicio,
                    CONVERT(TIME(0), c.Fecha_Hora)
                )
                %
                NULLIF
                (
                    CONVERT(INT, e.DuracionCitaMin) * 60,
                    0
                ) = 0
          )
    )
    BEGIN

        THROW 54412,
            N'No se puede modificar o eliminar la disponibilidad porque existen citas futuras pendientes que quedarian fuera del horario medico.',
            1;

    END;

END;
GO
ALTER TABLE [dbo].[DisponibilidadMedicaSemanal] ENABLE TRIGGER [TR_DisponibilidadMedicaSemanal_ValidarBloques]
GO
/****** Object:  Trigger [dbo].[TR_DocumentosEmergencias_Validar]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_DocumentosEmergencias_Validar]
ON [dbo].[DocumentosEmergencias] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @UsuarioId INT = TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId'));
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.DocumentoId = d.DocumentoId WHERE i.DocumentoId IS NULL)
        THROW 51601, N'No se permite eliminar documentos de emergencias.', 1;
    IF EXISTS (SELECT 1 FROM inserted i INNER JOIN dbo.Citas c WITH (UPDLOCK, HOLDLOCK) ON c.CitaId = i.CitaId WHERE c.TipoCita <> N'Emergencia')
        THROW 51602, N'Solo se permiten documentos asociados a emergencias.', 1;
    IF EXISTS (SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.DocumentoId IS NULL AND i.Activo = 0)
        THROW 51603, N'Los documentos deben registrarse como activos.', 1;
    IF EXISTS (SELECT 1 FROM inserted i INNER JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.Activo = 0)
        THROW 51604, N'No se permite modificar ni reactivar documentos desactivados.', 1;
    IF EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF UPDATE(CitaId) OR UPDATE(UsuarioRegistroId) OR UPDATE(NombreArchivo)
           OR UPDATE(TipoContenido) OR UPDATE(Contenido) OR UPDATE(FechaRegistro)
            THROW 51605, N'No se permite modificar el documento original.', 1;
    END;
    IF EXISTS (SELECT 1 FROM inserted WHERE Activo = 0 AND NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(MotivoDesactivacion, NCHAR(9), N' '), NCHAR(10), N' '), NCHAR(13), N' '))), N'') IS NULL)
        THROW 51606, N'Debe indicar un motivo de desactivacion valido.', 1;

    INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto, FechaHora)
    SELECT COALESCE(@UsuarioId, i.UsuarioRegistroId), N'INSERT', N'DocumentosEmergencias', CONVERT(NVARCHAR(100), i.DocumentoId), NULL,
        (SELECT i.DocumentoId, i.CitaId, i.NombreArchivo, i.TipoContenido, DATALENGTH(i.Contenido) AS TamanoBytes,
                i.UsuarioRegistroId, i.FechaRegistro, i.Activo FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
        N'TR_DocumentosEmergencias_Validar', SYSDATETIME()
    FROM inserted i LEFT JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.DocumentoId IS NULL;

    INSERT INTO dbo.BitacoraAuditoria (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto, FechaHora)
    SELECT @UsuarioId, N'DESACTIVAR', N'DocumentosEmergencias', CONVERT(NVARCHAR(100), i.DocumentoId),
        (SELECT d.DocumentoId, d.CitaId, d.Activo, d.MotivoDesactivacion FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER),
        (SELECT i.DocumentoId, i.CitaId, i.Activo, i.MotivoDesactivacion FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER),
        N'TR_DocumentosEmergencias_Validar', SYSDATETIME()
    FROM inserted i INNER JOIN deleted d ON d.DocumentoId = i.DocumentoId WHERE d.Activo = 1 AND i.Activo = 0;
END;
    
GO
ALTER TABLE [dbo].[DocumentosEmergencias] ENABLE TRIGGER [TR_DocumentosEmergencias_Validar]
GO
/****** Object:  Trigger [dbo].[TR_Empleados_ProtegerHorariosMedicos]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_Empleados_ProtegerHorariosMedicos]
ON [dbo].[Empleados]
AFTER UPDATE
AS
BEGIN

    SET NOCOUNT ON;

    -- Solo revisar columnas relacionadas
    -- con horarios y citas.

    IF NOT
    (
        UPDATE(EsMedico)
        OR UPDATE(Activo)
        OR UPDATE(DuracionCitaMin)
    )
        RETURN;

    -- =================================================
    -- 1. IMPEDIR QUITAR LA CONDICION DE MEDICO.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM inserted AS i

        INNER JOIN deleted AS d
            ON d.EmpleadoId = i.EmpleadoId

        WHERE d.EsMedico = 1
          AND i.EsMedico = 0

          AND
          (
              EXISTS
              (
                  SELECT 1
                  FROM dbo.HorariosMedicos AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )

              OR EXISTS
              (
                  SELECT 1
                  FROM dbo.DisponibilidadMedicaSemanal AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )
          )
    )
    BEGIN

        THROW 51403,
            N'No se puede quitar la condicion de medico mientras tenga horarios activos.',
            1;

    END;

    -- =================================================
    -- 2. IMPEDIR DESACTIVAR MEDICO.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM inserted AS i

        INNER JOIN deleted AS d
            ON d.EmpleadoId = i.EmpleadoId

        WHERE d.Activo = 1
          AND i.Activo = 0

          AND
          (
              EXISTS
              (
                  SELECT 1
                  FROM dbo.HorariosMedicos AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )

              OR EXISTS
              (
                  SELECT 1
                  FROM dbo.DisponibilidadMedicaSemanal AS h
                      WITH (UPDLOCK, HOLDLOCK)
                  WHERE h.EmpleadoId = i.EmpleadoId
                    AND h.Activo = 1
              )
          )
    )
    BEGIN

        THROW 51404,
            N'No se puede desactivar un medico mientras tenga horarios medicos activos.',
            1;

    END;

    -- =================================================
    -- 3. PROTEGER DURACION DE CITAS.
    -- CONSERVAR VALIDACION ORIGINAL APROBADA.
    -- =================================================

    IF EXISTS
    (
        SELECT 1

        FROM inserted AS i

        INNER JOIN deleted AS d
            ON d.EmpleadoId = i.EmpleadoId

        INNER JOIN dbo.Citas AS c
            WITH (UPDLOCK, HOLDLOCK)
            ON c.EmpleadoId = i.EmpleadoId

        WHERE i.EsMedico = 1

          AND
          (
              i.DuracionCitaMin <> d.DuracionCitaMin

              OR
              (
                  i.DuracionCitaMin IS NULL
                  AND d.DuracionCitaMin IS NOT NULL
              )

              OR
              (
                  i.DuracionCitaMin IS NOT NULL
                  AND d.DuracionCitaMin IS NULL
              )
          )

          AND c.Fecha_Hora > SYSDATETIME()

          AND c.Estado IN
          (
              N'Programada',
              N'EnEspera',
              N'EnAtencion'
          )
    )
    BEGIN

        THROW 51407,
            N'No se puede cambiar la duracion mientras el medico tenga citas futuras pendientes.',
            1;

    END;

END;
GO
ALTER TABLE [dbo].[Empleados] ENABLE TRIGGER [TR_Empleados_ProtegerHorariosMedicos]
GO
/****** Object:  Trigger [dbo].[TR_HistorialMedico_ValidaCita]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [dbo].[TR_HistorialMedico_ValidaCita]
ON [dbo].[HistorialMedico]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY

        -- 1. Validar que la cita este atendida
        -- y corresponda al mismo paciente
        IF EXISTS (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.Citas AS c
                ON c.CitaId = i.CitaId
            WHERE c.Estado <> N'Atendida'
               OR c.PacienteId <> i.PacienteId
        )
        BEGIN
            THROW 50010,
                N'El historial requiere cita atendida del mismo paciente.',
                1;
        END;

        -- 2. Validar que el nacimiento
        -- corresponda al bebe paciente
        IF EXISTS (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.Nacimientos AS n
                ON n.NacimientoId = i.NacimientoId
            WHERE n.BebePacienteId <> i.PacienteId
        )
        BEGIN
            THROW 50011,
                N'El registro de nacimiento debe corresponder al bebe paciente.',
                1;
        END;

    END TRY
    BEGIN CATCH

        DECLARE
            @ErrNum INT = ERROR_NUMBER(),
            @ErrSev INT = ERROR_SEVERITY(),
            @ErrLinea INT = ERROR_LINE(),
            @ErrMsg NVARCHAR(2000) = ERROR_MESSAGE();

        -- 3. Revertir la operacion incorrecta
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        -- 4. Intentar registrar el error
        -- sin crear relaciones con otras tablas
        BEGIN TRY

            INSERT INTO dbo.BitacoraErrores
            (
                Accion,
                Objeto,
                NumeroError,
                Severidad,
                Linea,
                Mensaje
            )
            VALUES
            (
                N'TRIGGER',
                N'TR_HistorialMedico_ValidaCita',
                @ErrNum,
                @ErrSev,
                @ErrLinea,
                @ErrMsg
            );

        END TRY
        BEGIN CATCH
            SET NOCOUNT ON;
        END CATCH;

        -- 5. Devolver el error original
        THROW;

    END CATCH;
END;
GO
ALTER TABLE [dbo].[HistorialMedico] ENABLE TRIGGER [TR_HistorialMedico_ValidaCita]
GO
/****** Object:  Trigger [dbo].[TR_HorariosMedicos_Validar]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_HorariosMedicos_Validar]
ON [dbo].[HorariosMedicos]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Personal no medico no puede tener horarios activos.
    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.Empleados AS e ON e.EmpleadoId = i.EmpleadoId
        WHERE i.Activo = 1 AND e.EsMedico = 0
    )
        THROW 51401, N'No se pueden asignar horarios activos a empleados que no son medicos.', 1;

    -- Medico inactivo no puede tener horarios activos.
    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.Empleados AS e WITH (UPDLOCK, HOLDLOCK)
            ON e.EmpleadoId = i.EmpleadoId
        WHERE i.Activo = 1 AND e.Activo = 0
    )
        THROW 51405, N'No se pueden asignar horarios activos a medicos inactivos.', 1;

    -- Evitar traslapes; compara todas las filas insertadas o actualizadas.
    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.HorariosMedicos AS h WITH (UPDLOCK, HOLDLOCK)
          ON h.EmpleadoId = i.EmpleadoId
         AND h.DiaSemana = i.DiaSemana
        WHERE i.Activo = 1 AND h.Activo = 1
          AND i.HorarioId <> h.HorarioId
          AND i.HoraInicio < h.HoraFin
          AND h.HoraInicio < i.HoraFin
    )
        THROW 51402, N'El medico ya tiene un horario activo que se traslapa.', 1;

    -- No dejar citas futuras sin cobertura si el turno cambia o se elimina.
    DECLARE @MedicosAfectados TABLE (EmpleadoId INT PRIMARY KEY);
    INSERT INTO @MedicosAfectados (EmpleadoId)
        SELECT EmpleadoId FROM inserted
        UNION
        SELECT EmpleadoId FROM deleted;

    IF EXISTS
    (
        SELECT 1
        FROM dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK)
        JOIN @MedicosAfectados AS ma ON ma.EmpleadoId = c.EmpleadoId
        JOIN dbo.Empleados AS e ON e.EmpleadoId = c.EmpleadoId
        WHERE c.Fecha_Hora > SYSDATETIME()
          AND c.Estado IN (N'Programada', N'EnEspera', N'EnAtencion')
          AND NOT EXISTS
          (
              SELECT 1
              FROM dbo.HorariosMedicos AS h WITH (UPDLOCK, HOLDLOCK)
              WHERE h.EmpleadoId = c.EmpleadoId
                AND h.Activo = 1
                AND h.DiaSemana =
                    ((DATEDIFF(DAY, '19000101', CAST(c.Fecha_Hora AS DATE))
                     % 7 + 7) % 7) + 1
                AND e.DuracionCitaMin > 0
                AND CAST(c.Fecha_Hora AS TIME(0)) >= h.HoraInicio
                AND DATEDIFF(SECOND, CAST(c.Fecha_Hora AS TIME(0)), h.HoraFin)
                    >= e.DuracionCitaMin * 60
                AND DATEDIFF(SECOND, h.HoraInicio,
                    CAST(c.Fecha_Hora AS TIME(0)))
                    % (e.DuracionCitaMin * 60) = 0
          )
    )
        THROW 51406,
            N'No se puede modificar el horario porque dejaria citas futuras sin cobertura valida.', 1;
END;
GO
ALTER TABLE [dbo].[HorariosMedicos] ENABLE TRIGGER [TR_HorariosMedicos_Validar]
GO
/****** Object:  Trigger [dbo].[TR_Movimientos_NoStockNegativo]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [dbo].[TR_Movimientos_NoStockNegativo]
ON [dbo].[MovimientosInventario]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ProductosBloqueados BIGINT;

    -- Bloquear los productos afectados durante la validacion
    SELECT @ProductosBloqueados = COUNT_BIG(*)
    FROM dbo.Inventario WITH (UPDLOCK, HOLDLOCK)
    WHERE InventarioId IN (
        SELECT InventarioId FROM inserted
        UNION
        SELECT InventarioId FROM deleted
    );

    -- Verificar el stock calculado despues del movimiento
    IF EXISTS (
        SELECT 1
        FROM dbo.vw_StockInventario AS s
        WHERE s.InventarioId IN (
            SELECT InventarioId FROM inserted
            UNION
            SELECT InventarioId FROM deleted
        )
        AND s.StockActual < 0
    )
    BEGIN
        THROW 51035,
            'El movimiento no se permite porque dejaria el inventario con stock negativo.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[MovimientosInventario] ENABLE TRIGGER [TR_Movimientos_NoStockNegativo]
GO
/****** Object:  Trigger [dbo].[TR_Movimientos_ProductoCorrecto]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Movimientos_ProductoCorrecto]
ON [dbo].[MovimientosInventario]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Validar producto vendido
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.ArticulosVentas AS a
            ON i.ArticulosVentasId = a.ArticulosVentasId
        WHERE i.TipoMovimiento = N'SalidaVenta'
          AND i.InventarioId <> a.InventarioId
    )
    BEGIN
        THROW 51030,
            N'El producto de la salida no coincide con el articulo vendido.',
            1;
    END;

    -- 2. Validar cantidad vendida
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.ArticulosVentas AS a
            ON i.ArticulosVentasId = a.ArticulosVentasId
        WHERE i.TipoMovimiento = N'SalidaVenta'
          AND i.Cantidad <> a.Cantidad
    )
    BEGIN
        THROW 51032,
            N'La cantidad descontada no coincide con la cantidad vendida.',
            1;
    END;

    -- 3. NUEVO: proteger ventas pendientes
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.ArticulosVentas AS a
            ON i.ArticulosVentasId = a.ArticulosVentasId
        INNER JOIN dbo.Ventas AS v
            ON a.VentaId = v.VentaId
        WHERE i.TipoMovimiento = N'SalidaVenta'
          AND (
              v.Estado <> N'Pagada'
              OR v.NumeroFactura IS NULL
              OR v.FechaFactura IS NULL
              OR v.MetodoPago IS NULL
          )
    )
    BEGIN
        THROW 51041,
            N'No se permite descontar inventario de una venta pendiente de facturacion.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[MovimientosInventario] ENABLE TRIGGER [TR_Movimientos_ProductoCorrecto]
GO
/****** Object:  Trigger [dbo].[TR_Movimientos_ProtegerActualizacion]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Movimientos_ProtegerActualizacion]
ON [dbo].[MovimientosInventario]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    THROW 51120,
        N'No se permite modificar movimientos históricos. Registre un nuevo movimiento de ajuste.',
        1;
END;
GO
ALTER TABLE [dbo].[MovimientosInventario] ENABLE TRIGGER [TR_Movimientos_ProtegerActualizacion]
GO
/****** Object:  Trigger [dbo].[TR_Movimientos_ProtegerEliminacion]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Movimientos_ProtegerEliminacion]
ON [dbo].[MovimientosInventario]
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Conservar proteccion de salidas por venta
    IF EXISTS (
        SELECT 1
        FROM deleted
        WHERE TipoMovimiento = N'SalidaVenta'
    )
    BEGIN
        THROW 51034,
            N'No se puede eliminar una salida de venta. Debe conservarse el historial de inventario.',
            1;
    END;

    -- 2. NUEVO: proteger todos los demas movimientos
    IF EXISTS (
        SELECT 1
        FROM deleted
    )
    BEGIN
        THROW 51121,
            N'No se permite eliminar movimientos historicos. Registre un movimiento de ajuste.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[MovimientosInventario] ENABLE TRIGGER [TR_Movimientos_ProtegerEliminacion]
GO
/****** Object:  Trigger [dbo].[TR_Nacimientos_ProtegerHistorialMedico]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TRIGGER [dbo].[TR_Nacimientos_ProtegerHistorialMedico]
ON [dbo].[Nacimientos]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Proteger el tipo de parto registrado
    IF UPDATE(TipoParto)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d
                ON d.NacimientoId = i.NacimientoId
            WHERE i.TipoParto <> d.TipoParto
        )
        BEGIN
            THROW 52020,
                N'No se permite modificar el tipo de parto registrado.',
                1;
        END;
    END;

    -- Conservar la proteccion original del historial medico
    IF UPDATE(BebePacienteId)
    BEGIN
        IF EXISTS
        (
            SELECT 1
            FROM inserted AS i
            INNER JOIN dbo.HistorialMedico AS h
                ON h.NacimientoId = i.NacimientoId
            WHERE h.PacienteId <> i.BebePacienteId
        )
        BEGIN
            THROW 51017,
                N'No se puede cambiar el bebe: existen registros de historial medico asociados a otro paciente.',
                1;
        END;
    END;
END;
GO
ALTER TABLE [dbo].[Nacimientos] ENABLE TRIGGER [TR_Nacimientos_ProtegerHistorialMedico]
GO
/****** Object:  Trigger [dbo].[TR_Pacientes_Auditoria]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Pacientes_Auditoria]
ON [dbo].[Pacientes]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.BitacoraAuditoria
    (
        UsuarioId,
        Accion,
        Tabla_Modificada,
        RegistroId,
        VAnteriores,
        VNuevos,
        Objeto
    )
    SELECT
        TRY_CONVERT(INT, SESSION_CONTEXT(N'UsuarioId')),
        CASE
            WHEN d.PacienteId IS NULL THEN N'INSERT'
            WHEN d.Activo = 1 AND i.Activo = 0 THEN N'DESACTIVAR'
            ELSE N'UPDATE'
        END,
        N'Pacientes',
        CONVERT(NVARCHAR(100), i.PacienteId),
        CASE
            WHEN d.PacienteId IS NULL THEN NULL
            ELSE (
                SELECT
                    d.Nombre,
                    d.Apellidos,
                    d.TipoSangre,
                    d.Activo
                FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES
            )
        END,
        (
            SELECT
                i.Nombre,
                i.Apellidos,
                i.TipoSangre,
                i.Activo,
                CASE
                    WHEN d.PacienteId IS NULL THEN NULL
                    ELSE cambios.CamposModificados
                END AS CamposModificados
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES
        ),
        N'TR_Pacientes_Auditoria'
    FROM inserted AS i
    LEFT JOIN deleted AS d
        ON i.PacienteId = d.PacienteId
    CROSS APPLY (
        SELECT CONCAT_WS(N', ',
            CASE WHEN EXISTS (
                SELECT i.Numero_Identificacion
                EXCEPT SELECT d.Numero_Identificacion
            ) THEN N'Numero_Identificacion' END,
            CASE WHEN EXISTS (
                SELECT i.Nombre
                EXCEPT SELECT d.Nombre
            ) THEN N'Nombre' END,
            CASE WHEN EXISTS (
                SELECT i.Apellidos
                EXCEPT SELECT d.Apellidos
            ) THEN N'Apellidos' END,
            CASE WHEN EXISTS (
                SELECT i.Fecha_Nacimiento
                EXCEPT SELECT d.Fecha_Nacimiento
            ) THEN N'Fecha_Nacimiento' END,
            CASE WHEN EXISTS (
                SELECT i.Genero
                EXCEPT SELECT d.Genero
            ) THEN N'Genero' END,
            CASE WHEN EXISTS (
                SELECT i.TipoSangre
                EXCEPT SELECT d.TipoSangre
            ) THEN N'TipoSangre' END,
            CASE WHEN EXISTS (
                SELECT i.Numero_Telefono
                EXCEPT SELECT d.Numero_Telefono
            ) THEN N'Numero_Telefono' END,
            CASE WHEN EXISTS (
                SELECT i.Correo
                EXCEPT SELECT d.Correo
            ) THEN N'Correo' END,
            CASE WHEN EXISTS (
                SELECT i.Direccion
                EXCEPT SELECT d.Direccion
            ) THEN N'Direccion' END,
            CASE WHEN EXISTS (
                SELECT i.ContactoEmergencia
                EXCEPT SELECT d.ContactoEmergencia
            ) THEN N'ContactoEmergencia' END,
            CASE WHEN EXISTS (
                SELECT i.TelefonoEmergencia
                EXCEPT SELECT d.TelefonoEmergencia
            ) THEN N'TelefonoEmergencia' END,
            CASE WHEN EXISTS (
                SELECT i.Activo
                EXCEPT SELECT d.Activo
            ) THEN N'Activo' END
        ) AS CamposModificados
    ) AS cambios
    WHERE d.PacienteId IS NULL
       OR EXISTS (
           SELECT
               i.Numero_Identificacion,
               i.Nombre,
               i.Apellidos,
               i.Fecha_Nacimiento,
               i.Genero,
               i.TipoSangre,
               i.Numero_Telefono,
               i.Correo,
               i.Direccion,
               i.ContactoEmergencia,
               i.TelefonoEmergencia,
               i.Activo
           EXCEPT
           SELECT
               d.Numero_Identificacion,
               d.Nombre,
               d.Apellidos,
               d.Fecha_Nacimiento,
               d.Genero,
               d.TipoSangre,
               d.Numero_Telefono,
               d.Correo,
               d.Direccion,
               d.ContactoEmergencia,
               d.TelefonoEmergencia,
               d.Activo
       );
END;
GO
ALTER TABLE [dbo].[Pacientes] ENABLE TRIGGER [TR_Pacientes_Auditoria]
GO
/****** Object:  Trigger [dbo].[TR_Pacientes_ValidarCedulaNueva]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Pacientes_ValidarCedulaNueva]
    ON [dbo].[Pacientes] AFTER INSERT, UPDATE AS
    BEGIN
        SET NOCOUNT ON;
        IF EXISTS (
            SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.PacienteId=i.PacienteId
            CROSS APPLY (SELECT CONVERT(NVARCHAR(100), i.Numero_Identificacion) AS Doc) x
            WHERE i.Numero_Identificacion IS NOT NULL
              AND (d.PacienteId IS NULL OR d.Numero_Identificacion IS NULL OR CONVERT(VARBINARY(MAX), i.Numero_Identificacion) <> CONVERT(VARBINARY(MAX), d.Numero_Identificacion))
              AND (x.Doc COLLATE Latin1_General_100_BIN2 LIKE N'%[^0-9]%'
                   OR NOT ((DATALENGTH(x.Doc)=18 AND LEFT(x.Doc,1) COLLATE Latin1_General_100_BIN2 LIKE N'[1-9]')
                       OR (DATALENGTH(x.Doc) IN (22,24) AND LEFT(x.Doc,1)=N'1')))
        ) THROW 52352, N'Identificacion nueva invalida: cedula de 9 digitos o DIMEX de 11/12 digitos.', 1;
    END;
GO
ALTER TABLE [dbo].[Pacientes] ENABLE TRIGGER [TR_Pacientes_ValidarCedulaNueva]
GO
/****** Object:  Trigger [dbo].[TR_ReagendamientosCitas_ValidarPrioridad]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_ReagendamientosCitas_ValidarPrioridad]
ON [dbo].[ReagendamientosCitas] AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        INNER JOIN dbo.Citas AS c WITH (UPDLOCK, HOLDLOCK) ON c.CitaId = i.CitaPrioritariaId
        WHERE i.CitaPrioritariaId IS NOT NULL AND c.TipoCita <> N'Emergencia'
    ) THROW 51503, N'La cita prioritaria debe ser de tipo Emergencia.', 1;
END;
    
GO
ALTER TABLE [dbo].[ReagendamientosCitas] ENABLE TRIGGER [TR_ReagendamientosCitas_ValidarPrioridad]
GO
/****** Object:  Trigger [dbo].[TR_RegistroVisitas_AuditoriaQA]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   TRIGGER [dbo].[TR_RegistroVisitas_AuditoriaQA]
ON [dbo].[RegistroVisitas] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- AUDITORIA_VISITAS_QA_52463
    INSERT dbo.BitacoraAuditoria
        (UsuarioId, Accion, Tabla_Modificada, RegistroId, VAnteriores, VNuevos, Objeto)
    SELECT CASE WHEN d.RegistroVisitaId IS NULL THEN i.UsuarioEntradaId ELSE i.UsuarioSalidaId END,
        CASE WHEN d.RegistroVisitaId IS NULL THEN N'ENTRADA_VISITANTE' ELSE N'SALIDA_VISITANTE' END,
        N'RegistroVisitas', CONVERT(NVARCHAR(100),i.RegistroVisitaId),
        CASE WHEN d.RegistroVisitaId IS NULL THEN NULL ELSE
            (SELECT d.FechaHoraSalida FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES) END,
        (SELECT i.VisitanteId,i.PacienteId,i.FechaHoraEntrada,i.FechaHoraSalida
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES),
        N'TR_RegistroVisitas_AuditoriaQA'
    FROM inserted i LEFT JOIN deleted d ON d.RegistroVisitaId=i.RegistroVisitaId
    WHERE d.RegistroVisitaId IS NULL OR (d.FechaHoraSalida IS NULL AND i.FechaHoraSalida IS NOT NULL);
END;
GO
ALTER TABLE [dbo].[RegistroVisitas] ENABLE TRIGGER [TR_RegistroVisitas_AuditoriaQA]
GO
/****** Object:  Trigger [dbo].[TR_Seguimiento_MismoPaciente]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [dbo].[TR_Seguimiento_MismoPaciente]
ON [dbo].[SeguimientosCitas]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Validar que ambas citas sean
    -- del mismo paciente
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.Citas AS a
            ON a.CitaId = i.CitaOrigenId
        INNER JOIN dbo.Citas AS b
            ON b.CitaId = i.CitaSeguimientoId
        WHERE a.PacienteId <> b.PacienteId
    )
    BEGIN
        THROW 51013,
            N'Seguimiento requiere citas del mismo paciente.',
            1;
    END;

    -- 2. Registrar los caminos de seguimiento
    DECLARE @Rutas TABLE (
        OrigenId INT NOT NULL,
        DestinoId INT NOT NULL,
        PRIMARY KEY (OrigenId, DestinoId)
    );

    INSERT INTO @Rutas (OrigenId, DestinoId)
    SELECT CitaOrigenId, CitaSeguimientoId
    FROM inserted;

    DECLARE @NuevasRutas INT = 1;

    -- 3. Recorrer las relaciones de seguimiento
    WHILE @NuevasRutas > 0
    BEGIN

        -- Si una ruta vuelve a su origen,
        -- existe un seguimiento circular
        IF EXISTS (
            SELECT 1
            FROM @Rutas
            WHERE OrigenId = DestinoId
        )
        BEGIN
            THROW 51014,
                N'No se permiten seguimientos circulares.',
                1;
        END;

        -- Buscar el siguiente nivel de seguimiento
        INSERT INTO @Rutas (OrigenId, DestinoId)
        SELECT DISTINCT
            r.OrigenId,
            s.CitaSeguimientoId
        FROM @Rutas AS r
        INNER JOIN dbo.SeguimientosCitas AS s
            WITH (UPDLOCK, HOLDLOCK)
            ON s.CitaOrigenId = r.DestinoId
        WHERE NOT EXISTS (
            SELECT 1
            FROM @Rutas AS existente
            WHERE existente.OrigenId = r.OrigenId
              AND existente.DestinoId = s.CitaSeguimientoId
        );

        SET @NuevasRutas = @@ROWCOUNT;

    END;

    -- 4. Comprobacion final
    IF EXISTS (
        SELECT 1
        FROM @Rutas
        WHERE OrigenId = DestinoId
    )
    BEGIN
        THROW 51014,
            N'No se permiten seguimientos circulares.',
            1;
    END;

END;
GO
ALTER TABLE [dbo].[SeguimientosCitas] ENABLE TRIGGER [TR_Seguimiento_MismoPaciente]
GO
/****** Object:  Trigger [dbo].[TR_Seguimientos_OrdenFechas]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Seguimientos_OrdenFechas]
ON [dbo].[SeguimientosCitas]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Impedir seguimientos anteriores o iguales
    -- a la fecha de la cita original
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.Citas AS origen
            ON origen.CitaId = i.CitaOrigenId
        INNER JOIN dbo.Citas AS seguimiento
            ON seguimiento.CitaId = i.CitaSeguimientoId
        WHERE seguimiento.Fecha_Hora <= origen.Fecha_Hora
    )
    BEGIN
        THROW 51016,
            N'La cita de seguimiento debe ser posterior a la cita original.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[SeguimientosCitas] ENABLE TRIGGER [TR_Seguimientos_OrdenFechas]
GO
/****** Object:  Trigger [dbo].[TR_UsuarioRol_SepararCliente]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_UsuarioRol_SepararCliente] ON [dbo].[UsuarioRol] AFTER INSERT, UPDATE AS
    BEGIN
      SET NOCOUNT ON;
      IF EXISTS (SELECT ur.UsuarioId FROM dbo.UsuarioRol ur WITH(UPDLOCK,HOLDLOCK)
        JOIN dbo.Roles r ON r.RolId=ur.RolId
        JOIN (SELECT DISTINCT UsuarioId FROM inserted) i ON i.UsuarioId=ur.UsuarioId
        GROUP BY ur.UsuarioId HAVING COUNT(*)>1 AND SUM(CASE WHEN r.Nombre_del_Rol=N'Cliente' THEN 1 ELSE 0 END)>0)
        THROW 52402,N'Cliente no puede combinarse con otros roles en la misma cuenta.',1;
    END;
GO
ALTER TABLE [dbo].[UsuarioRol] ENABLE TRIGGER [TR_UsuarioRol_SepararCliente]
GO
/****** Object:  Trigger [dbo].[TR_Ventas_ProtegerPagadas]    Script Date: 07/12/2026 01:01:53 p. m. ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   TRIGGER [dbo].[TR_Ventas_ProtegerPagadas]
ON [dbo].[Ventas]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Conservar proteccion existente:
    -- impedir modificar o eliminar ventas ya pagadas
    IF EXISTS (
        SELECT 1
        FROM deleted
        WHERE Estado = N'Pagada'
    )
    BEGIN
        THROW 51039,
            N'No se puede modificar o eliminar una venta ya pagada.',
            1;
    END;

    -- 2. NUEVO: impedir insertar directamente
    -- una venta con estado Pagada
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        WHERE i.Estado = N'Pagada'
          AND NOT EXISTS (
              SELECT 1
              FROM deleted AS d
              WHERE d.VentaId = i.VentaId
          )
    )
    BEGIN
        THROW 51042,
            N'No se permite crear directamente una venta pagada. Debe utilizarse el proceso de facturacion.',
            1;
    END;
END;
GO
ALTER TABLE [dbo].[Ventas] ENABLE TRIGGER [TR_Ventas_ProtegerPagadas]
GO
USE [master]
GO
ALTER DATABASE [$(HospinomenalDB)] SET  READ_WRITE 
GO

