-- =============================================================================
-- sql/06_pruebas/02_aceptacion.sql
-- Responsable : Sebastián
-- Tarea       : S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Pruebas de aceptación de la carga inicial. Solo lectura.
-- Depende de  : haber ejecutado la carga completa.
-- =============================================================================
USE BFN_Medallion;
GO

-- 1) Conteos por capa (sección 9.1)
SELECT Tabla, Esperado, Obtenido,
       CASE WHEN Esperado = Obtenido THEN N'OK' ELSE N'FALLA' END AS Resultado
  FROM (
    SELECT 1 AS Orden, N'bronze.Cliente' AS Tabla, 200 AS Esperado, COUNT(*) AS Obtenido FROM bronze.Cliente
    UNION ALL SELECT 2, N'bronze.Cuenta', 300, COUNT(*) FROM bronze.Cuenta
    UNION ALL SELECT 3, N'bronze.Moneda', 4, COUNT(*) FROM bronze.Moneda
    UNION ALL SELECT 4, N'bronze.TipoTransaccion', 5, COUNT(*) FROM bronze.TipoTransaccion
    UNION ALL SELECT 5, N'bronze.SaldoInicial', 300, COUNT(*) FROM bronze.SaldoInicial
    UNION ALL SELECT 6, N'bronze.Transaccion', 4999, COUNT(*) FROM bronze.Transaccion
    UNION ALL SELECT 7, N'bronze.TipoCambio', 730, COUNT(*) FROM bronze.TipoCambio
    UNION ALL SELECT 8, N'bronze.Sucursal', 10, COUNT(*) FROM bronze.Sucursal
    UNION ALL SELECT 9, N'silver.Cliente', 198, COUNT(*) FROM silver.Cliente
    UNION ALL SELECT 10, N'silver.Cuenta', 296, COUNT(*) FROM silver.Cuenta
    UNION ALL SELECT 11, N'silver.SaldoInicial', 296, COUNT(*) FROM silver.SaldoInicial
    UNION ALL SELECT 12, N'silver.Moneda', 4, COUNT(*) FROM silver.Moneda
    UNION ALL SELECT 13, N'silver.TipoTransaccion', 5, COUNT(*) FROM silver.TipoTransaccion
    UNION ALL SELECT 14, N'silver.Sucursal', 10, COUNT(*) FROM silver.Sucursal
    UNION ALL SELECT 15, N'silver.TipoCambioDiario', 1188, COUNT(*) FROM silver.TipoCambioDiario
    UNION ALL SELECT 16, N'silver.Transaccion', 4922, COUNT(*) FROM silver.Transaccion
    UNION ALL SELECT 17, N'gold.DimFecha', 1096, COUNT(*) FROM gold.DimFecha
    UNION ALL SELECT 18, N'gold.DimMoneda', 4, COUNT(*) FROM gold.DimMoneda
    UNION ALL SELECT 19, N'gold.DimSucursal', 10, COUNT(*) FROM gold.DimSucursal
    UNION ALL SELECT 20, N'gold.DimTipoTransaccion', 5, COUNT(*) FROM gold.DimTipoTransaccion
    UNION ALL SELECT 21, N'gold.DimCliente', 198, COUNT(*) FROM gold.DimCliente
    UNION ALL SELECT 22, N'gold.DimCuenta', 296, COUNT(*) FROM gold.DimCuenta
    UNION ALL SELECT 23, N'gold.DimSaldoCuenta', 296, COUNT(*) FROM gold.DimSaldoCuenta
    UNION ALL SELECT 24, N'gold.FactTipoCambio', 1188, COUNT(*) FROM gold.FactTipoCambio
    UNION ALL SELECT 25, N'gold.FactTransaccion', 5918, COUNT(*) FROM gold.FactTransaccion
    UNION ALL SELECT 26, N'gold.FactSaldoCuenta', 3848, COUNT(*) FROM gold.FactSaldoCuenta
       ) AS x
 ORDER BY Orden;
GO

-- 2) Auditoría de las ejecuciones
SELECT IdEjecucion, Proceso, Paquete, FechaInicio, FechaFin, RegistrosExtraidos,
       RegistrosCargados, RegistrosRechazados, Estado, MensajeError
  FROM aud.EjecucionETL
 ORDER BY IdEjecucion;
GO

-- 3) Duplicados (esperado: 0 filas)
SELECT N'FactTransaccion' AS Tabla, CONCAT(IdTransaccion, N'-', TipoMovimiento) AS Clave, COUNT(*) AS Veces
  FROM gold.FactTransaccion GROUP BY IdTransaccion, TipoMovimiento HAVING COUNT(*) > 1
UNION ALL
SELECT N'DimCliente', CONCAT(IdCliente, N''), COUNT(*) FROM gold.DimCliente GROUP BY IdCliente HAVING COUNT(*) > 1
UNION ALL
SELECT N'DimCuenta', CONCAT(IdCuenta, N''), COUNT(*) FROM gold.DimCuenta GROUP BY IdCuenta HAVING COUNT(*) > 1
UNION ALL
SELECT N'FactSaldoCuenta', CONCAT(CuentaKey, N'-', AnioMes), COUNT(*)
  FROM gold.FactSaldoCuenta GROUP BY CuentaKey, AnioMes HAVING COUNT(*) > 1;
GO

-- 4) Descartes de transacciones por regla, sobre la carga inicial
--    Esperado: V01=1, V02=2, V03=1, V04=1, V06=67, V07=1, V08=1, V09=1, V11=2 (77)
WITH T AS
(
    SELECT b.*,
           NULLIF(LTRIM(RTRIM(b.NumeroReferencia)), N'') AS Ref,
           COALESCE(TRY_CONVERT(DATETIME2(0), b.FechaTransaccion, 120),
                    TRY_CONVERT(DATETIME2(0), b.FechaTransaccion, 103)) AS Fecha
      FROM bronze.Transaccion AS b
),
N AS
(
    SELECT *, ROW_NUMBER() OVER (PARTITION BY Ref ORDER BY BronzeId)           AS rnRef,
              ROW_NUMBER() OVER (PARTITION BY IdTransaccion ORDER BY BronzeId) AS rnId
      FROM T
),
R AS
(
    SELECT CASE
             WHEN (n.Ref IS NOT NULL AND n.rnRef > 1) OR n.rnId > 1 THEN 'V01'
             WHEN n.Monto IS NULL OR n.Monto <= 0 THEN 'V02'
             WHEN n.Fecha IS NULL THEN 'V03'
             WHEN n.IdCuentaOrigen IS NULL OR n.IdTipoTransaccion IS NULL OR n.IdMoneda IS NULL
                  OR n.Ref IS NULL OR NULLIF(LTRIM(RTRIM(n.Estado)), N'') IS NULL THEN 'V04'
             WHEN tt.IdTipoTransaccion IS NULL THEN 'V05'
             WHEN co.IdCuenta IS NULL THEN 'V06'
             WHEN tt.RequiereDestino = 1 AND cd.IdCuenta IS NULL THEN 'V07'
             WHEN n.IdCuentaOrigen = n.IdCuentaDestino THEN 'V08'
             WHEN su.CodigoSucursal IS NULL THEN 'V09'
             WHEN m.IdMoneda IS NULL THEN 'V10'
             WHEN tc.CodigoMoneda IS NULL THEN 'V11'
           END AS Regla
      FROM N AS n
      LEFT JOIN silver.TipoTransaccion AS tt ON tt.IdTipoTransaccion = n.IdTipoTransaccion
      LEFT JOIN silver.Cuenta AS co ON co.IdCuenta = n.IdCuentaOrigen
      LEFT JOIN silver.Cuenta AS cd ON cd.IdCuenta = n.IdCuentaDestino
      LEFT JOIN silver.Sucursal AS su ON su.CodigoSucursal = UPPER(LTRIM(RTRIM(n.CodigoSucursal)))
      LEFT JOIN silver.Moneda AS m ON m.IdMoneda = n.IdMoneda
      LEFT JOIN silver.TipoCambioDiario AS tc
             ON tc.CodigoMoneda = m.CodigoISO AND tc.FechaTipoCambio = CAST(n.Fecha AS DATE)
)
SELECT Regla, COUNT(*) AS Descartadas
  FROM R
 WHERE Regla IS NOT NULL
 GROUP BY ROLLUP (Regla);
GO
