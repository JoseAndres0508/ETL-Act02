-- =============================================================================
-- sql/01_control/01_ctl_aud_tablas.sql
-- Responsable : Josito
-- Tarea       : J3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Tablas de control (marcas de agua, parámetros) y auditoría.
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Nota        : NO se crea aud.RegistroRechazado (fuera de alcance).
--               Basado en aud.EjecucionETL (01_auditoria.sql) y ctl.ControlCarga
--               (02_stage.sql) del proyecto SSIS. Cambios: UltimoId INT -> UltimoValor
--               BIGINT, Proceso más largo y nueva tabla ctl.Parametro.
--               La siembra de datos está en 03_ctl_semilla.sql.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- -----------------------------------------------------------------------------
-- aud.EjecucionETL: una fila por cada ejecución de un procedimiento de carga
--   Proceso = BRONZE | SILVER | GOLD | ETL ; Paquete = nombre del procedimiento
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'aud.EjecucionETL', N'U') IS NULL
CREATE TABLE aud.EjecucionETL (
    IdEjecucion         INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_EjecucionETL PRIMARY KEY,
    Proceso             NVARCHAR(20)   NOT NULL,
    Paquete             NVARCHAR(128)  NOT NULL,
    FechaInicio         DATETIME2(0)   NOT NULL CONSTRAINT DF_Ejec_Inicio DEFAULT SYSDATETIME(),
    FechaFin            DATETIME2(0)   NULL,
    RegistrosExtraidos  INT            NOT NULL CONSTRAINT DF_Ejec_Ext    DEFAULT 0,
    RegistrosCargados   INT            NOT NULL CONSTRAINT DF_Ejec_Car    DEFAULT 0,
    RegistrosRechazados INT            NOT NULL CONSTRAINT DF_Ejec_Rec    DEFAULT 0,
    Estado              NVARCHAR(15)   NOT NULL CONSTRAINT DF_Ejec_Estado DEFAULT N'EN PROCESO',
    MensajeError        NVARCHAR(4000) NULL,
    CONSTRAINT CK_Ejec_Estado CHECK (Estado IN (N'EN PROCESO', N'EXITOSO', N'FALLIDO'))
);
GO

-- -----------------------------------------------------------------------------
-- ctl.ControlCarga: marca de agua de cada proceso incremental
--   UltimoValor = último Id / BronzeId / SilverId / IdEjecucion procesado
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'ctl.ControlCarga', N'U') IS NULL
CREATE TABLE ctl.ControlCarga (
    Proceso          NVARCHAR(50)  NOT NULL CONSTRAINT PK_ControlCarga PRIMARY KEY,
    TablaDestino     NVARCHAR(128) NOT NULL,
    UltimoValor      BIGINT        NOT NULL CONSTRAINT DF_Control_Ultimo DEFAULT 0,
    FechaUltimaCarga DATETIME2(0)  NULL,
    IdEjecucion      INT           NULL
);
GO

-- -----------------------------------------------------------------------------
-- ctl.Parametro: valores de configuración (ej. RutaFuentes)
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'ctl.Parametro', N'U') IS NULL
CREATE TABLE ctl.Parametro (
    Nombre      NVARCHAR(50)  NOT NULL CONSTRAINT PK_Parametro PRIMARY KEY,
    Valor       NVARCHAR(400) NOT NULL,
    Descripcion NVARCHAR(400) NULL
);
GO

-- Verificación (esperado: aud.EjecucionETL, ctl.ControlCarga, ctl.Parametro)
SELECT s.name AS Esquema, t.name AS Tabla
FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name IN (N'ctl', N'aud')
ORDER BY s.name, t.name;
GO
