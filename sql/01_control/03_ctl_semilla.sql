-- =============================================================================
-- sql/01_control/03_ctl_semilla.sql
-- Responsable : Josito
-- Tarea       : J3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Sembrar marcas de agua y parámetros.
-- Depende de  : 01_ctl_aud_tablas.sql
-- Nota        : Solo inserta lo que falta; nunca reinicia una marca existente
--               (re-ejecutar no pierde el avance de las cargas).
--               Las cargas Bronze por hash (catálogos, CSV, Excel) no usan marca.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- -----------------------------------------------------------------------------
-- Marcas de agua (UltimoValor = 0)
-- -----------------------------------------------------------------------------
MERGE ctl.ControlCarga AS d
USING (VALUES
    -- Bronze: por IdTransaccion de la fuente
    (N'BRONZE_Transaccion',       N'bronze.Transaccion'),
    -- Silver: por BronzeId
    (N'SILVER_Moneda',            N'silver.Moneda'),
    (N'SILVER_TipoTransaccion',   N'silver.TipoTransaccion'),
    (N'SILVER_Sucursal',          N'silver.Sucursal'),
    (N'SILVER_TipoCambioDiario',  N'silver.TipoCambioDiario'),
    (N'SILVER_Cliente',           N'silver.Cliente'),
    (N'SILVER_Cuenta',            N'silver.Cuenta'),
    (N'SILVER_SaldoInicial',      N'silver.SaldoInicial'),
    (N'SILVER_Transaccion',       N'silver.Transaccion'),
    -- Gold: dimensiones por IdEjecucion de Silver, hechos por Id de Silver
    (N'GOLD_DimMoneda',           N'gold.DimMoneda'),
    (N'GOLD_DimSucursal',         N'gold.DimSucursal'),
    (N'GOLD_DimTipoTransaccion',  N'gold.DimTipoTransaccion'),
    (N'GOLD_DimCliente',          N'gold.DimCliente'),
    (N'GOLD_DimCuenta',           N'gold.DimCuenta'),
    (N'GOLD_DimSaldoCuenta',      N'gold.DimSaldoCuenta'),
    (N'GOLD_FactTipoCambio',      N'gold.FactTipoCambio'),
    (N'GOLD_FactTransaccion',     N'gold.FactTransaccion'),
    (N'GOLD_FactSaldoCuenta',     N'gold.FactSaldoCuenta')
) AS o (Proceso, TablaDestino)
ON d.Proceso = o.Proceso
WHEN NOT MATCHED BY TARGET THEN
    INSERT (Proceso, TablaDestino, UltimoValor) VALUES (o.Proceso, o.TablaDestino, 0);
GO

-- -----------------------------------------------------------------------------
-- Parámetros
--   RutaFuentes: carpeta de los archivos CSV/Excel, SIN barra final.
--   >>> Cada integrante ajusta el valor a su máquina (UPDATE abajo) <<<
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM ctl.Parametro WHERE Nombre = N'RutaFuentes')
    INSERT INTO ctl.Parametro (Nombre, Valor, Descripcion)
    VALUES (N'RutaFuentes',
            N'C:\dev\base de datos\ETL-Act02\fuentes',
            N'Carpeta de 02_TipoCambio.csv y 03_Sucursales.xlsx (sin barra final)');
GO

-- Para cambiar la ruta en otra máquina:
-- UPDATE ctl.Parametro SET Valor = N'C:\mi\ruta\ETL-Act02\fuentes' WHERE Nombre = N'RutaFuentes';

-- Verificación (esperado: 18 marcas en 0 y 1 parámetro)
SELECT * FROM ctl.ControlCarga ORDER BY Proceso;
SELECT * FROM ctl.Parametro;
GO
