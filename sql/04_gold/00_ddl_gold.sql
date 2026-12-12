-- =============================================================================
-- sql/04_gold/00_ddl_gold.sql
-- Responsable : Sebastián
-- Tarea       : S1  (ver REPARTO_TRABAJO.md)
-- Objetivo    : DDL del modelo estrella (7 dimensiones y 3 hechos).
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Notas       : Re-ejecutable: crea solo las tablas que no existen. No llena DimFecha.
--   FechaKey = yyyymmdd. SaldoInicial/SaldoFinal van en la moneda de la cuenta
--   y las columnas *CRC en colones con la tasa de cierre del mes.
-- =============================================================================
USE BFN_Medallion;
GO

IF OBJECT_ID(N'gold.DimFecha', N'U') IS NULL
CREATE TABLE gold.DimFecha
(
    FechaKey     INT          NOT NULL,
    Fecha        DATE         NOT NULL,
    Anio         SMALLINT     NOT NULL,
    Trimestre    TINYINT      NOT NULL,
    Mes          TINYINT      NOT NULL,
    NombreMes    NVARCHAR(15) NOT NULL,
    Dia          TINYINT      NOT NULL,
    DiaSemana    TINYINT      NOT NULL,
    NombreDia    NVARCHAR(15) NOT NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimFecha PRIMARY KEY (FechaKey),
    CONSTRAINT UQ_gold_DimFecha_Fecha UNIQUE (Fecha)
);
GO

IF OBJECT_ID(N'gold.DimMoneda', N'U') IS NULL
CREATE TABLE gold.DimMoneda
(
    MonedaKey INT IDENTITY(1,1) NOT NULL,
    IdMoneda  INT          NOT NULL,
    CodigoISO NCHAR(3)     NOT NULL,
    Nombre    NVARCHAR(50) NOT NULL,
    EsBase    BIT          NOT NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimMoneda PRIMARY KEY (MonedaKey),
    CONSTRAINT UQ_gold_DimMoneda UNIQUE (IdMoneda)
);
GO

IF OBJECT_ID(N'gold.DimSucursal', N'U') IS NULL
CREATE TABLE gold.DimSucursal
(
    SucursalKey    INT IDENTITY(1,1) NOT NULL,
    CodigoSucursal NVARCHAR(10)  NOT NULL,
    IdSucursal     INT           NULL,
    Nombre         NVARCHAR(100) NOT NULL,
    Provincia      NVARCHAR(50)  NULL,
    Canton         NVARCHAR(50)  NULL,
    Estado         NVARCHAR(10)  NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimSucursal PRIMARY KEY (SucursalKey),
    CONSTRAINT UQ_gold_DimSucursal UNIQUE (CodigoSucursal)
);
GO

IF OBJECT_ID(N'gold.DimTipoTransaccion', N'U') IS NULL
CREATE TABLE gold.DimTipoTransaccion
(
    TipoTransaccionKey INT IDENTITY(1,1) NOT NULL,
    IdTipoTransaccion  INT           NOT NULL,
    Codigo             NVARCHAR(20)  NOT NULL,
    Nombre             NVARCHAR(100) NOT NULL,
    RequiereDestino    BIT           NOT NULL,
    NaturalezaOrigen   NCHAR(1)      NOT NULL,
    NaturalezaDestino  NCHAR(1)      NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimTipoTransaccion PRIMARY KEY (TipoTransaccionKey),
    CONSTRAINT UQ_gold_DimTipoTransaccion UNIQUE (IdTipoTransaccion)
);
GO

IF OBJECT_ID(N'gold.DimCliente', N'U') IS NULL
CREATE TABLE gold.DimCliente
(
    ClienteKey      INT IDENTITY(1,1) NOT NULL,
    IdCliente       INT           NOT NULL,
    Identificacion  NVARCHAR(30)  NOT NULL,
    Nombre          NVARCHAR(100) NOT NULL,
    Apellido        NVARCHAR(100) NULL,
    Correo          NVARCHAR(150) NULL,
    Telefono        NVARCHAR(30)  NULL,
    FechaNacimiento DATE          NULL,
    FechaRegistro   DATETIME2(0)  NULL,
    Estado          NCHAR(1)      NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimCliente PRIMARY KEY (ClienteKey),
    CONSTRAINT UQ_gold_DimCliente UNIQUE (IdCliente)
);
GO

IF OBJECT_ID(N'gold.DimCuenta', N'U') IS NULL
CREATE TABLE gold.DimCuenta
(
    CuentaKey     INT IDENTITY(1,1) NOT NULL,
    IdCuenta      BIGINT       NOT NULL,
    NumeroCuenta  NVARCHAR(30) NOT NULL,
    ClienteKey    INT          NOT NULL,
    SucursalKey   INT          NOT NULL,
    MonedaKey     INT          NOT NULL,
    TipoCuenta    NVARCHAR(20) NULL,
    FechaApertura DATE         NULL,
    Estado        NCHAR(1)     NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimCuenta PRIMARY KEY (CuentaKey),
    CONSTRAINT UQ_gold_DimCuenta UNIQUE (IdCuenta),
    CONSTRAINT FK_gold_DimCuenta_DimCliente FOREIGN KEY (ClienteKey) REFERENCES gold.DimCliente (ClienteKey),
    CONSTRAINT FK_gold_DimCuenta_DimSucursal FOREIGN KEY (SucursalKey) REFERENCES gold.DimSucursal (SucursalKey),
    CONSTRAINT FK_gold_DimCuenta_DimMoneda FOREIGN KEY (MonedaKey) REFERENCES gold.DimMoneda (MonedaKey)
);
GO

IF OBJECT_ID(N'gold.DimSaldoCuenta', N'U') IS NULL
CREATE TABLE gold.DimSaldoCuenta
(
    SaldoCuentaKey    INT IDENTITY(1,1) NOT NULL,
    IdSaldoInicial    BIGINT        NOT NULL,
    CuentaKey         INT           NOT NULL,
    MonedaKey         INT           NOT NULL,
    FechaSaldoInicial DATE          NOT NULL,
    SaldoInicial      DECIMAL(18,2) NOT NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_DimSaldoCuenta PRIMARY KEY (SaldoCuentaKey),
    CONSTRAINT UQ_gold_DimSaldoCuenta UNIQUE (IdSaldoInicial),
    CONSTRAINT FK_gold_DimSaldoCuenta_DimCuenta FOREIGN KEY (CuentaKey) REFERENCES gold.DimCuenta (CuentaKey),
    CONSTRAINT FK_gold_DimSaldoCuenta_DimMoneda FOREIGN KEY (MonedaKey) REFERENCES gold.DimMoneda (MonedaKey)
);
GO

IF OBJECT_ID(N'gold.FactTipoCambio', N'U') IS NULL
CREATE TABLE gold.FactTipoCambio
(
    FechaKey      INT           NOT NULL,
    MonedaKey     INT           NOT NULL,
    TipoCambioCRC DECIMAL(18,6) NOT NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_FactTipoCambio PRIMARY KEY (FechaKey, MonedaKey),
    CONSTRAINT FK_gold_FactTipoCambio_DimFecha FOREIGN KEY (FechaKey) REFERENCES gold.DimFecha (FechaKey),
    CONSTRAINT FK_gold_FactTipoCambio_DimMoneda FOREIGN KEY (MonedaKey) REFERENCES gold.DimMoneda (MonedaKey)
);
GO

IF OBJECT_ID(N'gold.FactTransaccion', N'U') IS NULL
CREATE TABLE gold.FactTransaccion
(
    TransaccionKey     BIGINT IDENTITY(1,1) NOT NULL,
    IdTransaccion      BIGINT        NOT NULL,
    TipoMovimiento     NVARCHAR(7)   NOT NULL,   -- ORIGEN / DESTINO
    FechaKey           INT           NOT NULL,
    CuentaKey          INT           NOT NULL,
    ClienteKey         INT           NOT NULL,
    SucursalKey        INT           NOT NULL,
    MonedaKey          INT           NOT NULL,   -- moneda del movimiento
    TipoTransaccionKey INT           NOT NULL,
    Naturaleza         NCHAR(1)      NOT NULL,
    MontoOriginal      DECIMAL(18,2) NOT NULL,
    TipoCambio         DECIMAL(18,6) NOT NULL,
    MontoCRC           DECIMAL(18,2) NOT NULL,
    MontoConSigno      DECIMAL(18,2) NOT NULL,
    NumeroReferencia   NVARCHAR(40)  NOT NULL,
    Estado             NCHAR(1)      NOT NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_FactTransaccion PRIMARY KEY (TransaccionKey),
    CONSTRAINT UQ_gold_FactTransaccion UNIQUE (IdTransaccion, TipoMovimiento),
    CONSTRAINT CK_gold_FactTransaccion_Mov CHECK (TipoMovimiento IN (N'ORIGEN', N'DESTINO')),
    CONSTRAINT CK_gold_FactTransaccion_Nat CHECK (Naturaleza IN (N'C', N'D')),
    CONSTRAINT FK_gold_FactTransaccion_DimFecha FOREIGN KEY (FechaKey) REFERENCES gold.DimFecha (FechaKey),
    CONSTRAINT FK_gold_FactTransaccion_DimCuenta FOREIGN KEY (CuentaKey) REFERENCES gold.DimCuenta (CuentaKey),
    CONSTRAINT FK_gold_FactTransaccion_DimCliente FOREIGN KEY (ClienteKey) REFERENCES gold.DimCliente (ClienteKey),
    CONSTRAINT FK_gold_FactTransaccion_DimSucursal FOREIGN KEY (SucursalKey) REFERENCES gold.DimSucursal (SucursalKey),
    CONSTRAINT FK_gold_FactTransaccion_DimMoneda FOREIGN KEY (MonedaKey) REFERENCES gold.DimMoneda (MonedaKey),
    CONSTRAINT FK_gold_FactTransaccion_DimTipoTransaccion FOREIGN KEY (TipoTransaccionKey) REFERENCES gold.DimTipoTransaccion (TipoTransaccionKey)
);
GO

IF OBJECT_ID(N'gold.FactSaldoCuenta', N'U') IS NULL
CREATE TABLE gold.FactSaldoCuenta
(
    CuentaKey           INT           NOT NULL,
    AnioMes             INT           NOT NULL,   -- yyyymm
    FechaKeyCierre      INT           NOT NULL,
    MonedaKey           INT           NOT NULL,   -- moneda de la cuenta
    SaldoInicial        DECIMAL(18,2) NOT NULL,
    TotalCreditos       DECIMAL(18,2) NOT NULL,
    TotalDebitos        DECIMAL(18,2) NOT NULL,
    SaldoFinal          DECIMAL(18,2) NOT NULL,
    TipoCambioCierre    DECIMAL(18,6) NOT NULL,
    SaldoInicialCRC     DECIMAL(18,2) NOT NULL,
    TotalCreditosCRC    DECIMAL(18,2) NOT NULL,
    TotalDebitosCRC     DECIMAL(18,2) NOT NULL,
    SaldoFinalCRC       DECIMAL(18,2) NOT NULL,
    CantidadMovimientos INT           NOT NULL,
    IdEjecucion        INT          NOT NULL,
    FechaActualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_gold_FactSaldoCuenta PRIMARY KEY (CuentaKey, AnioMes),
    CONSTRAINT FK_gold_FactSaldoCuenta_DimCuenta FOREIGN KEY (CuentaKey) REFERENCES gold.DimCuenta (CuentaKey),
    CONSTRAINT FK_gold_FactSaldoCuenta_DimMoneda FOREIGN KEY (MonedaKey) REFERENCES gold.DimMoneda (MonedaKey),
    CONSTRAINT FK_gold_FactSaldoCuenta_DimFecha FOREIGN KEY (FechaKeyCierre) REFERENCES gold.DimFecha (FechaKey)
);
GO
