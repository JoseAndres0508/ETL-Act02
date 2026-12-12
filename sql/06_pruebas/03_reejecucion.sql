-- =============================================================================
-- sql/06_pruebas/03_reejecucion.sql
-- Responsable : Josito (reasignado de Sebastián)
-- Tarea       : S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Probar que re-ejecutar no duplica (sección 9.2).
-- Depende de  : haber ejecutado la carga inicial (EXEC etl.usp_EjecutarTodo).
-- Nota        : No modifica la fuente. Ejecuta etl.usp_EjecutarTodo una vez más y
--               compara. Ejecutar el script completo de una vez (F5), en la misma
--               sesión: la tabla #Antes vive entre los lotes (GO).
--               Si la máquina no tiene el proveedor ACE para el Excel, cambiar el
--               paso 2 por: EXEC etl.usp_EjecutarTodo @ModoSucursal = N'VALORES';
-- Esperado    : 1) todos los conteos iguales (Diferencia = 0)
--               2) todas las ejecuciones de la 2ª corrida: EXITOSO, 0 extraídos, 0 cargados
--               3) 0 filas en las consultas de duplicados
--               4) marcas de agua sin cambio
-- =============================================================================
USE BFN_Medallion;
GO

-- -----------------------------------------------------------------------------
-- 1) Foto ANTES: conteos de las 26 tablas y marcas de agua
-- -----------------------------------------------------------------------------
IF OBJECT_ID(N'tempdb..#Antes') IS NOT NULL DROP TABLE #Antes;
IF OBJECT_ID(N'tempdb..#MarcaAntes') IS NOT NULL DROP TABLE #MarcaAntes;
IF OBJECT_ID(N'tempdb..#Corte') IS NOT NULL DROP TABLE #Corte;

SELECT x.Tabla, x.Filas
  INTO #Antes
  FROM (
            SELECT N'bronze.Cliente' AS Tabla, COUNT(*) AS Filas FROM bronze.Cliente
  UNION ALL SELECT N'bronze.Cuenta',            COUNT(*) FROM bronze.Cuenta
  UNION ALL SELECT N'bronze.Moneda',            COUNT(*) FROM bronze.Moneda
  UNION ALL SELECT N'bronze.TipoTransaccion',   COUNT(*) FROM bronze.TipoTransaccion
  UNION ALL SELECT N'bronze.SaldoInicial',      COUNT(*) FROM bronze.SaldoInicial
  UNION ALL SELECT N'bronze.Transaccion',       COUNT(*) FROM bronze.Transaccion
  UNION ALL SELECT N'bronze.TipoCambio',        COUNT(*) FROM bronze.TipoCambio
  UNION ALL SELECT N'bronze.Sucursal',          COUNT(*) FROM bronze.Sucursal
  UNION ALL SELECT N'silver.Moneda',            COUNT(*) FROM silver.Moneda
  UNION ALL SELECT N'silver.TipoTransaccion',   COUNT(*) FROM silver.TipoTransaccion
  UNION ALL SELECT N'silver.Sucursal',          COUNT(*) FROM silver.Sucursal
  UNION ALL SELECT N'silver.TipoCambioDiario',  COUNT(*) FROM silver.TipoCambioDiario
  UNION ALL SELECT N'silver.Cliente',           COUNT(*) FROM silver.Cliente
  UNION ALL SELECT N'silver.Cuenta',            COUNT(*) FROM silver.Cuenta
  UNION ALL SELECT N'silver.SaldoInicial',      COUNT(*) FROM silver.SaldoInicial
  UNION ALL SELECT N'silver.Transaccion',       COUNT(*) FROM silver.Transaccion
  UNION ALL SELECT N'gold.DimFecha',            COUNT(*) FROM gold.DimFecha
  UNION ALL SELECT N'gold.DimMoneda',           COUNT(*) FROM gold.DimMoneda
  UNION ALL SELECT N'gold.DimSucursal',         COUNT(*) FROM gold.DimSucursal
  UNION ALL SELECT N'gold.DimTipoTransaccion',  COUNT(*) FROM gold.DimTipoTransaccion
  UNION ALL SELECT N'gold.DimCliente',          COUNT(*) FROM gold.DimCliente
  UNION ALL SELECT N'gold.DimCuenta',           COUNT(*) FROM gold.DimCuenta
  UNION ALL SELECT N'gold.DimSaldoCuenta',      COUNT(*) FROM gold.DimSaldoCuenta
  UNION ALL SELECT N'gold.FactTipoCambio',      COUNT(*) FROM gold.FactTipoCambio
  UNION ALL SELECT N'gold.FactTransaccion',     COUNT(*) FROM gold.FactTransaccion
  UNION ALL SELECT N'gold.FactSaldoCuenta',     COUNT(*) FROM gold.FactSaldoCuenta
       ) AS x;

SELECT Proceso, UltimoValor INTO #MarcaAntes FROM ctl.ControlCarga;
SELECT ISNULL(MAX(IdEjecucion), 0) AS UltimaEjecucion INTO #Corte FROM aud.EjecucionETL;
GO

-- -----------------------------------------------------------------------------
-- 2) Segunda ejecución sin tocar la fuente
-- -----------------------------------------------------------------------------
EXEC etl.usp_EjecutarTodo;
GO

-- -----------------------------------------------------------------------------
-- 3) Conteos ANTES vs DESPUÉS (esperado: Diferencia = 0 en todas)
-- -----------------------------------------------------------------------------
WITH Despues AS (
            SELECT N'bronze.Cliente' AS Tabla, COUNT(*) AS Filas FROM bronze.Cliente
  UNION ALL SELECT N'bronze.Cuenta',            COUNT(*) FROM bronze.Cuenta
  UNION ALL SELECT N'bronze.Moneda',            COUNT(*) FROM bronze.Moneda
  UNION ALL SELECT N'bronze.TipoTransaccion',   COUNT(*) FROM bronze.TipoTransaccion
  UNION ALL SELECT N'bronze.SaldoInicial',      COUNT(*) FROM bronze.SaldoInicial
  UNION ALL SELECT N'bronze.Transaccion',       COUNT(*) FROM bronze.Transaccion
  UNION ALL SELECT N'bronze.TipoCambio',        COUNT(*) FROM bronze.TipoCambio
  UNION ALL SELECT N'bronze.Sucursal',          COUNT(*) FROM bronze.Sucursal
  UNION ALL SELECT N'silver.Moneda',            COUNT(*) FROM silver.Moneda
  UNION ALL SELECT N'silver.TipoTransaccion',   COUNT(*) FROM silver.TipoTransaccion
  UNION ALL SELECT N'silver.Sucursal',          COUNT(*) FROM silver.Sucursal
  UNION ALL SELECT N'silver.TipoCambioDiario',  COUNT(*) FROM silver.TipoCambioDiario
  UNION ALL SELECT N'silver.Cliente',           COUNT(*) FROM silver.Cliente
  UNION ALL SELECT N'silver.Cuenta',            COUNT(*) FROM silver.Cuenta
  UNION ALL SELECT N'silver.SaldoInicial',      COUNT(*) FROM silver.SaldoInicial
  UNION ALL SELECT N'silver.Transaccion',       COUNT(*) FROM silver.Transaccion
  UNION ALL SELECT N'gold.DimFecha',            COUNT(*) FROM gold.DimFecha
  UNION ALL SELECT N'gold.DimMoneda',           COUNT(*) FROM gold.DimMoneda
  UNION ALL SELECT N'gold.DimSucursal',         COUNT(*) FROM gold.DimSucursal
  UNION ALL SELECT N'gold.DimTipoTransaccion',  COUNT(*) FROM gold.DimTipoTransaccion
  UNION ALL SELECT N'gold.DimCliente',          COUNT(*) FROM gold.DimCliente
  UNION ALL SELECT N'gold.DimCuenta',           COUNT(*) FROM gold.DimCuenta
  UNION ALL SELECT N'gold.DimSaldoCuenta',      COUNT(*) FROM gold.DimSaldoCuenta
  UNION ALL SELECT N'gold.FactTipoCambio',      COUNT(*) FROM gold.FactTipoCambio
  UNION ALL SELECT N'gold.FactTransaccion',     COUNT(*) FROM gold.FactTransaccion
  UNION ALL SELECT N'gold.FactSaldoCuenta',     COUNT(*) FROM gold.FactSaldoCuenta)
SELECT a.Tabla, a.Filas AS Antes, d.Filas AS Despues, d.Filas - a.Filas AS Diferencia,
       CASE WHEN d.Filas = a.Filas THEN N'OK' ELSE N'FALLA' END AS Resultado
  FROM #Antes a JOIN Despues d ON d.Tabla = a.Tabla
 ORDER BY CASE LEFT(a.Tabla, 4) WHEN N'bron' THEN 1 WHEN N'silv' THEN 2 ELSE 3 END, a.Tabla;
GO

-- -----------------------------------------------------------------------------
-- 4) Auditoría de la 2ª corrida (esperado: EXITOSO, 0 extraídos, 0 cargados)
-- -----------------------------------------------------------------------------
SELECT e.IdEjecucion, e.Proceso, e.Paquete, e.RegistrosExtraidos, e.RegistrosCargados,
       e.RegistrosRechazados, e.Estado,
       CASE WHEN e.Estado = N'EXITOSO' AND e.RegistrosExtraidos = 0 AND e.RegistrosCargados = 0
            THEN N'OK' ELSE N'REVISAR' END AS Resultado
  FROM aud.EjecucionETL e
 WHERE e.IdEjecucion > (SELECT UltimaEjecucion FROM #Corte)
 ORDER BY e.IdEjecucion;
GO

-- -----------------------------------------------------------------------------
-- 5) Duplicados por clave de negocio (esperado: 0 filas)
-- -----------------------------------------------------------------------------
SELECT N'bronze.Transaccion (BronzeId)' AS Tabla, CONCAT(BronzeId, N'') AS Clave, COUNT(*) AS Veces
  FROM bronze.Transaccion GROUP BY BronzeId HAVING COUNT(*) > 1
UNION ALL
-- IdTransaccion = 1 viene repetido desde la fuente (2 filas, ver hallazgos): no cuenta como duplicado del ETL
SELECT N'bronze.Transaccion (IdTransaccion)', CONCAT(IdTransaccion, N''), COUNT(*)
  FROM bronze.Transaccion GROUP BY IdTransaccion HAVING COUNT(*) > 1 AND IdTransaccion <> 1
UNION ALL
SELECT N'silver.Transaccion', CONCAT(IdTransaccion, N''), COUNT(*)
  FROM silver.Transaccion GROUP BY IdTransaccion HAVING COUNT(*) > 1
UNION ALL
SELECT N'gold.DimCliente', CONCAT(IdCliente, N''), COUNT(*)
  FROM gold.DimCliente GROUP BY IdCliente HAVING COUNT(*) > 1
UNION ALL
SELECT N'gold.DimCuenta', CONCAT(IdCuenta, N''), COUNT(*)
  FROM gold.DimCuenta GROUP BY IdCuenta HAVING COUNT(*) > 1
UNION ALL
SELECT N'gold.DimSaldoCuenta', CONCAT(IdSaldoInicial, N''), COUNT(*)
  FROM gold.DimSaldoCuenta GROUP BY IdSaldoInicial HAVING COUNT(*) > 1
UNION ALL
SELECT N'gold.FactTipoCambio', CONCAT(FechaKey, N'-', MonedaKey), COUNT(*)
  FROM gold.FactTipoCambio GROUP BY FechaKey, MonedaKey HAVING COUNT(*) > 1
UNION ALL
SELECT N'gold.FactTransaccion', CONCAT(IdTransaccion, N'-', TipoMovimiento), COUNT(*)
  FROM gold.FactTransaccion GROUP BY IdTransaccion, TipoMovimiento HAVING COUNT(*) > 1
UNION ALL
SELECT N'gold.FactSaldoCuenta', CONCAT(CuentaKey, N'-', AnioMes), COUNT(*)
  FROM gold.FactSaldoCuenta GROUP BY CuentaKey, AnioMes HAVING COUNT(*) > 1;
GO

-- -----------------------------------------------------------------------------
-- 6) Marcas de agua (esperado: ninguna cambió)
-- -----------------------------------------------------------------------------
SELECT c.Proceso, a.UltimoValor AS Antes, c.UltimoValor AS Despues,
       CASE WHEN c.UltimoValor = a.UltimoValor THEN N'OK' ELSE N'CAMBIÓ' END AS Resultado
  FROM ctl.ControlCarga c JOIN #MarcaAntes a ON a.Proceso = c.Proceso
 ORDER BY c.Proceso;
GO
