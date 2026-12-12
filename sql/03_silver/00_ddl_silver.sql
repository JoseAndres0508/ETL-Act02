-- =============================================================================
-- sql/03_silver/00_ddl_silver.sql
-- Responsable : Sebastián
-- Tarea       : S1  (ver REPARTO_TRABAJO.md)
-- Objetivo    : DDL de las 8 tablas Silver.
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Notas       : Re-ejecutable: crea solo las tablas que no existen (si cambia una
--   columna hay que borrar la tabla antes). Las tablas van en el orden de carga
--   por las llaves foráneas. Los tipos siguen los de BFN_Operacional.
--   Los textos tienen al menos el mismo largo que en bronze.* (00_ddl_bronze.sql)
--   para que Silver nunca falle por truncamiento.
-- =============================================================================
USE BFN_Medallion;
GO

IF OBJECT_ID(N'silver.Moneda', N'U') IS NULL
CREATE TABLE silver.Moneda
(
    IdMoneda           INT            NOT NULL,
    CodigoISO          NCHAR(3)       NOT NULL,
    Nombre             NVARCHAR(50)   NOT NULL,
    EsBase             BIT            NOT NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_Moneda_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_Moneda PRIMARY KEY (IdMoneda),
    CONSTRAINT UQ_silver_Moneda_CodigoISO UNIQUE (CodigoISO)
);
GO

IF OBJECT_ID(N'silver.TipoTransaccion', N'U') IS NULL
CREATE TABLE silver.TipoTransaccion
(
    IdTipoTransaccion  INT            NOT NULL,
    Codigo             NVARCHAR(20)   NOT NULL,
    Nombre             NVARCHAR(100)  NOT NULL,
    RequiereDestino    BIT            NOT NULL,
    NaturalezaOrigen   NCHAR(1)       NOT NULL,
    NaturalezaDestino  NCHAR(1)       NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_TipoTransaccion_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_TipoTransaccion PRIMARY KEY (IdTipoTransaccion),
    CONSTRAINT UQ_silver_TipoTransaccion_Codigo UNIQUE (Codigo),
    CONSTRAINT CK_silver_TipoTransaccion_NatOrigen CHECK (NaturalezaOrigen IN (N'C', N'D')),
    CONSTRAINT CK_silver_TipoTransaccion_NatDestino CHECK
        (RequiereDestino = 0 OR (NaturalezaDestino IS NOT NULL AND NaturalezaDestino IN (N'C', N'D')))
);
GO

IF OBJECT_ID(N'silver.Sucursal', N'U') IS NULL
CREATE TABLE silver.Sucursal
(
    CodigoSucursal     NVARCHAR(10)   NOT NULL,
    IdSucursal         INT            NULL,
    Nombre             NVARCHAR(100)  NOT NULL,
    Provincia          NVARCHAR(50)   NULL,
    Canton             NVARCHAR(50)   NULL,
    Estado             NVARCHAR(10)   NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_Sucursal_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_Sucursal PRIMARY KEY (CodigoSucursal)
);
GO

IF OBJECT_ID(N'silver.TipoCambioDiario', N'U') IS NULL
CREATE TABLE silver.TipoCambioDiario
(
    FechaTipoCambio    DATE           NOT NULL,
    CodigoMoneda       NCHAR(3)       NOT NULL,
    TipoCambioCRC      DECIMAL(18,6)  NOT NULL,
    Fuente             NVARCHAR(100)  NULL,
    Referencia         NVARCHAR(100)  NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_TipoCambioDiario_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_TipoCambioDiario PRIMARY KEY (FechaTipoCambio, CodigoMoneda),
    CONSTRAINT FK_silver_TipoCambioDiario_Moneda FOREIGN KEY (CodigoMoneda) REFERENCES silver.Moneda (CodigoISO),
    CONSTRAINT CK_silver_TipoCambioDiario_Tasa CHECK (TipoCambioCRC > 0)
);
GO

IF OBJECT_ID(N'silver.Cliente', N'U') IS NULL
CREATE TABLE silver.Cliente
(
    IdCliente          INT            NOT NULL,
    Identificacion     NVARCHAR(30)   NOT NULL,
    Nombre             NVARCHAR(100)  NOT NULL,
    Apellido           NVARCHAR(100)  NULL,
    Correo             NVARCHAR(150)  NULL,
    Telefono           NVARCHAR(30)   NULL,
    FechaNacimiento    DATE           NULL,
    FechaRegistro      DATETIME2(0)   NULL,
    Estado             NCHAR(1)       NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_Cliente_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_Cliente PRIMARY KEY (IdCliente),
    CONSTRAINT UQ_silver_Cliente_Identificacion UNIQUE (Identificacion)
);
GO

IF OBJECT_ID(N'silver.Cuenta', N'U') IS NULL
CREATE TABLE silver.Cuenta
(
    IdCuenta           BIGINT         NOT NULL,
    NumeroCuenta       NVARCHAR(30)   NOT NULL,
    IdCliente          INT            NOT NULL,
    CodigoSucursal     NVARCHAR(10)   NOT NULL,
    IdMoneda           INT            NOT NULL,
    TipoCuenta         NVARCHAR(20)   NULL,
    FechaApertura      DATE           NULL,
    Estado             NCHAR(1)       NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_Cuenta_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_Cuenta PRIMARY KEY (IdCuenta),
    CONSTRAINT UQ_silver_Cuenta_Numero UNIQUE (NumeroCuenta),
    CONSTRAINT FK_silver_Cuenta_Cliente FOREIGN KEY (IdCliente) REFERENCES silver.Cliente (IdCliente),
    CONSTRAINT FK_silver_Cuenta_Sucursal FOREIGN KEY (CodigoSucursal) REFERENCES silver.Sucursal (CodigoSucursal),
    CONSTRAINT FK_silver_Cuenta_Moneda FOREIGN KEY (IdMoneda) REFERENCES silver.Moneda (IdMoneda)
);
GO

IF OBJECT_ID(N'silver.SaldoInicial', N'U') IS NULL
CREATE TABLE silver.SaldoInicial
(
    IdSaldoInicial     BIGINT         NOT NULL,
    IdCuenta           BIGINT         NOT NULL,
    FechaSaldoInicial  DATE           NOT NULL,
    SaldoInicial       DECIMAL(18,2)  NOT NULL,
    IdMoneda           INT            NOT NULL,
    IdEjecucion        INT            NOT NULL,
    FechaActualizacion DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_SaldoInicial_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_SaldoInicial PRIMARY KEY (IdSaldoInicial),
    CONSTRAINT UQ_silver_SaldoInicial_CuentaFecha UNIQUE (IdCuenta, FechaSaldoInicial),
    CONSTRAINT FK_silver_SaldoInicial_Cuenta FOREIGN KEY (IdCuenta) REFERENCES silver.Cuenta (IdCuenta),
    CONSTRAINT FK_silver_SaldoInicial_Moneda FOREIGN KEY (IdMoneda) REFERENCES silver.Moneda (IdMoneda)
);
GO

-- Sin FK en IdCuentaDestino: V07 solo la exige si el tipo requiere destino.
IF OBJECT_ID(N'silver.Transaccion', N'U') IS NULL
CREATE TABLE silver.Transaccion
(
    SilverTransaccionId BIGINT IDENTITY(1,1) NOT NULL,   -- marca de agua hacia Gold
    IdTransaccion       BIGINT         NOT NULL,
    IdCuentaOrigen      BIGINT         NOT NULL,
    IdCuentaDestino     BIGINT         NULL,
    CodigoSucursal      NVARCHAR(10)   NOT NULL,
    IdTipoTransaccion   INT            NOT NULL,
    IdMoneda            INT            NOT NULL,
    FechaTransaccion    DATETIME2(0)   NOT NULL,          -- ya convertida
    FechaRegistro       DATETIME2(0)   NULL,
    Monto               DECIMAL(18,2)  NOT NULL,
    Descripcion         NVARCHAR(200)  NULL,
    NumeroReferencia    NVARCHAR(40)   NOT NULL,
    Estado              NCHAR(1)       NOT NULL,
    IdEjecucion         INT            NOT NULL,
    FechaActualizacion  DATETIME2(0)   NOT NULL CONSTRAINT DF_silver_Transaccion_Fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_silver_Transaccion PRIMARY KEY (SilverTransaccionId),
    CONSTRAINT UQ_silver_Transaccion_Id UNIQUE (IdTransaccion),
    CONSTRAINT UQ_silver_Transaccion_Referencia UNIQUE (NumeroReferencia),
    CONSTRAINT FK_silver_Transaccion_Cuenta FOREIGN KEY (IdCuentaOrigen) REFERENCES silver.Cuenta (IdCuenta),
    CONSTRAINT FK_silver_Transaccion_Sucursal FOREIGN KEY (CodigoSucursal) REFERENCES silver.Sucursal (CodigoSucursal),
    CONSTRAINT FK_silver_Transaccion_Tipo FOREIGN KEY (IdTipoTransaccion) REFERENCES silver.TipoTransaccion (IdTipoTransaccion),
    CONSTRAINT FK_silver_Transaccion_Moneda FOREIGN KEY (IdMoneda) REFERENCES silver.Moneda (IdMoneda),
    CONSTRAINT CK_silver_Transaccion_Monto CHECK (Monto > 0)
);
GO