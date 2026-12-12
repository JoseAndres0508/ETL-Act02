-- =============================================================================
-- sql/02_bronze/00_ddl_bronze.sql
-- Responsable : Fabian
-- Tarea       : F1  (ver REPARTO_TRABAJO.md)
-- Objetivo    : DDL de las 8 tablas Bronze.
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Marca agua  : —
-- Esperado    : 8 tablas bronze.* y sus índices
-- Nota        : Cada tabla: BronzeId (IDENTITY, PK) + columnas de la fuente sin transformar + HashFila + IdEjecucion + FechaCarga.
-- Nota        : Bronze es append-only: nunca se actualiza ni se borra. Una versión nueva de una fila = una fila nueva con otro BronzeId.
-- Nota        : bronze.Transaccion.FechaTransaccion es texto crudo (NVARCHAR(30)); la conversión a fecha se hace en Silver.
-- Nota        : bronze.TipoCambio es todo texto crudo (el CSV); Silver convierte tipos.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

IF OBJECT_ID(N'bronze.Moneda', N'U') IS NULL
CREATE TABLE bronze.Moneda (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_Moneda PRIMARY KEY,
    IdMoneda            INT NULL,
    CodigoISO           NVARCHAR(5) NULL,
    Nombre              NVARCHAR(50) NULL,
    EsBase              BIT NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_Moneda_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_Moneda_Clave' AND object_id = OBJECT_ID(N'bronze.Moneda'))
CREATE INDEX IX_bronze_Moneda_Clave ON bronze.Moneda (IdMoneda, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.TipoTransaccion', N'U') IS NULL
CREATE TABLE bronze.TipoTransaccion (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_TipoTransaccion PRIMARY KEY,
    IdTipoTransaccion   INT NULL,
    Codigo              NVARCHAR(20) NULL,
    Nombre              NVARCHAR(100) NULL,
    RequiereDestino     BIT NULL,
    NaturalezaOrigen    NVARCHAR(1) NULL,
    NaturalezaDestino   NVARCHAR(1) NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_TipoTransaccion_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_TipoTransaccion_Clave' AND object_id = OBJECT_ID(N'bronze.TipoTransaccion'))
CREATE INDEX IX_bronze_TipoTransaccion_Clave ON bronze.TipoTransaccion (IdTipoTransaccion, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.Cliente', N'U') IS NULL
CREATE TABLE bronze.Cliente (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_Cliente PRIMARY KEY,
    IdCliente           INT NULL,
    Identificacion      NVARCHAR(30) NULL,
    Nombre              NVARCHAR(100) NULL,
    Apellido            NVARCHAR(100) NULL,
    Correo              NVARCHAR(150) NULL,
    Telefono            NVARCHAR(30) NULL,
    FechaNacimiento     DATE NULL,
    FechaRegistro       DATETIME2(0) NULL,
    Estado              NVARCHAR(5) NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_Cliente_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_Cliente_Clave' AND object_id = OBJECT_ID(N'bronze.Cliente'))
CREATE INDEX IX_bronze_Cliente_Clave ON bronze.Cliente (IdCliente, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.Cuenta', N'U') IS NULL
CREATE TABLE bronze.Cuenta (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_Cuenta PRIMARY KEY,
    IdCuenta            BIGINT NULL,
    NumeroCuenta        NVARCHAR(30) NULL,
    IdCliente           INT NULL,
    CodigoSucursal      NVARCHAR(10) NULL,
    IdMoneda            INT NULL,
    TipoCuenta          NVARCHAR(20) NULL,
    FechaApertura       DATE NULL,
    Estado              NVARCHAR(5) NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_Cuenta_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_Cuenta_Clave' AND object_id = OBJECT_ID(N'bronze.Cuenta'))
CREATE INDEX IX_bronze_Cuenta_Clave ON bronze.Cuenta (IdCuenta, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.SaldoInicial', N'U') IS NULL
CREATE TABLE bronze.SaldoInicial (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_SaldoInicial PRIMARY KEY,
    IdSaldoInicial      BIGINT NULL,
    IdCuenta            BIGINT NULL,
    FechaSaldoInicial   DATE NULL,
    SaldoInicial        DECIMAL(18,2) NULL,
    IdMoneda            INT NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_SaldoInicial_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_SaldoInicial_Clave' AND object_id = OBJECT_ID(N'bronze.SaldoInicial'))
CREATE INDEX IX_bronze_SaldoInicial_Clave ON bronze.SaldoInicial (IdSaldoInicial, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.Transaccion', N'U') IS NULL
CREATE TABLE bronze.Transaccion (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_Transaccion PRIMARY KEY,
    IdTransaccion       BIGINT NULL,
    IdCuentaOrigen      BIGINT NULL,
    IdCuentaDestino     BIGINT NULL,
    CodigoSucursal      NVARCHAR(10) NULL,
    IdTipoTransaccion   INT NULL,
    IdMoneda            INT NULL,
    FechaTransaccion    NVARCHAR(30) NULL,
    FechaRegistro       DATETIME2(0) NULL,
    Monto               DECIMAL(18,2) NULL,
    Descripcion         NVARCHAR(200) NULL,
    NumeroReferencia    NVARCHAR(40) NULL,
    Estado              NVARCHAR(5) NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_Transaccion_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_Transaccion_Clave' AND object_id = OBJECT_ID(N'bronze.Transaccion'))
CREATE INDEX IX_bronze_Transaccion_Clave ON bronze.Transaccion (IdTransaccion, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.TipoCambio', N'U') IS NULL
CREATE TABLE bronze.TipoCambio (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_TipoCambio PRIMARY KEY,
    FechaTipoCambio     NVARCHAR(30) NULL,
    CodigoMoneda        NVARCHAR(10) NULL,
    TipoCambioCRC       NVARCHAR(30) NULL,
    Fuente              NVARCHAR(100) NULL,
    Referencia          NVARCHAR(100) NULL,
    ArchivoOrigen       NVARCHAR(260) NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_TipoCambio_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_TipoCambio_Clave' AND object_id = OBJECT_ID(N'bronze.TipoCambio'))
CREATE INDEX IX_bronze_TipoCambio_Clave ON bronze.TipoCambio (FechaTipoCambio, CodigoMoneda, BronzeId DESC) INCLUDE (HashFila);
GO

IF OBJECT_ID(N'bronze.Sucursal', N'U') IS NULL
CREATE TABLE bronze.Sucursal (
    BronzeId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_bronze_Sucursal PRIMARY KEY,
    IdSucursal          INT NULL,
    CodigoSucursal      NVARCHAR(10) NULL,
    Nombre              NVARCHAR(100) NULL,
    Provincia           NVARCHAR(50) NULL,
    Canton              NVARCHAR(50) NULL,
    Estado              NVARCHAR(5) NULL,
    HashFila            BINARY(32)   NOT NULL,
    IdEjecucion         INT          NOT NULL,
    FechaCarga          DATETIME2(0) NOT NULL CONSTRAINT DF_bronze_Sucursal_Carga DEFAULT SYSDATETIME()
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_bronze_Sucursal_Clave' AND object_id = OBJECT_ID(N'bronze.Sucursal'))
CREATE INDEX IX_bronze_Sucursal_Clave ON bronze.Sucursal (CodigoSucursal, BronzeId DESC) INCLUDE (HashFila);
GO

-- Verificación (esperado: 8 tablas bronze)
SELECT s.name AS Esquema, t.name AS Tabla
FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name = N'bronze'
ORDER BY t.name;
GO
