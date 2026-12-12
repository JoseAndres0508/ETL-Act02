-- =============================================================================
-- sql/06_pruebas/04_incremental.sql
-- Responsable : Sebastián
-- Tarea       : S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Prueba de carga incremental (sección 9.3).
-- Nota        : INSERTA y MODIFICA datos de la fuente. Cada paso está comentado:
--               seleccione el contenido del bloque y ejecútelo por separado.
-- =============================================================================

-- PASO 0: conteos ANTES (anotar / capturar)
USE BFN_Medallion;
SELECT (SELECT COUNT(*) FROM bronze.Transaccion)   AS Bronze,
       (SELECT COUNT(*) FROM silver.Transaccion)   AS Silver,
       (SELECT COUNT(*) FROM gold.FactTransaccion) AS Fact,
       (SELECT ISNULL(MAX(IdEjecucion), 0) FROM aud.EjecucionETL) AS UltimaEjecucion;
SELECT Proceso, UltimoValor FROM ctl.ControlCarga ORDER BY Proceso;
GO

/* PASO 1: insertar 2 transferencias y 1 depósito
USE BFN_Operacional;
DECLARE @o BIGINT, @d BIGINT, @m INT, @s NVARCHAR(10), @transf INT, @dep INT, @id BIGINT;

SELECT TOP (1) @o = a.IdCuenta, @d = b.IdCuenta, @m = a.IdMoneda, @s = a.CodigoSucursal
  FROM BFN_Medallion.silver.Cuenta AS a
  JOIN BFN_Medallion.silver.Cuenta AS b ON b.IdMoneda = a.IdMoneda AND b.IdCuenta > a.IdCuenta
 ORDER BY a.IdCuenta, b.IdCuenta;
SELECT TOP (1) @transf = IdTipoTransaccion FROM BFN_Medallion.silver.TipoTransaccion
 WHERE RequiereDestino = 1 ORDER BY IdTipoTransaccion;
SELECT TOP (1) @dep = IdTipoTransaccion FROM BFN_Medallion.silver.TipoTransaccion
 WHERE RequiereDestino = 0 AND NaturalezaOrigen = N'C' ORDER BY IdTipoTransaccion;
SELECT @id = MAX(IdTransaccion) FROM dbo.Transaccion;

INSERT INTO dbo.Transaccion
      (IdTransaccion, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal, IdTipoTransaccion, IdMoneda,
       FechaTransaccion, FechaRegistro, Monto, Descripcion, NumeroReferencia, Estado)
VALUES (@id + 1, @o, @d,   @s, @transf, @m, '2025-12-10 09:00:00', SYSDATETIME(), 1000.00, 'Prueba incremental', 'PRUEBA-INC-001', 'A'),
       (@id + 2, @d, @o,   @s, @transf, @m, '2025-12-11 10:00:00', SYSDATETIME(),  500.00, 'Prueba incremental', 'PRUEBA-INC-002', 'A'),
       (@id + 3, @o, NULL, @s, @dep,    @m, '2025-12-12 11:00:00', SYSDATETIME(), 2500.00, 'Prueba incremental', 'PRUEBA-INC-003', 'A');

SELECT @o AS CuentaA, @d AS CuentaB;
*/

/* PASO 2: ejecutar el ETL y verificar
USE BFN_Medallion;
EXEC etl.usp_EjecutarTodo;

-- Esperado respecto al PASO 0: Bronze +3, Silver +3, Fact +5
SELECT (SELECT COUNT(*) FROM bronze.Transaccion)   AS Bronze,
       (SELECT COUNT(*) FROM silver.Transaccion)   AS Silver,
       (SELECT COUNT(*) FROM gold.FactTransaccion) AS Fact;
-- Solo 2 cuentas recalculadas, desde 202512
SELECT CuentaKey, MIN(AnioMes) AS DesdeMes, COUNT(*) AS Meses
  FROM gold.FactSaldoCuenta
 WHERE IdEjecucion = (SELECT MAX(IdEjecucion) FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_FactSaldoCuenta')
 GROUP BY CuentaKey;
SELECT TOP (30) * FROM aud.EjecucionETL ORDER BY IdEjecucion DESC;
*/
-- Luego ejecutar 05_control_saldos.sql (esperado: 0 diferencias).

/* PASO 3: cambiar el teléfono de un cliente
UPDATE BFN_Operacional.dbo.Cliente SET Telefono = '8888-0000' WHERE IdCliente = 1;
EXEC BFN_Medallion.etl.usp_EjecutarTodo;
SELECT * FROM BFN_Medallion.bronze.Cliente WHERE IdCliente = 1 ORDER BY BronzeId;   -- 2 versiones
SELECT * FROM BFN_Medallion.gold.DimCliente WHERE IdCliente = 1;                   -- teléfono nuevo
*/

/* PASO 4: agregar al final de fuentes\02_TipoCambio.csv la línea
       2026-01-02;USD;505.0000;ProveedorTipoCambio;TC-USD-20260102
   y ejecutar:
EXEC BFN_Medallion.etl.usp_EjecutarTodo;
SELECT TOP (3) * FROM BFN_Medallion.bronze.TipoCambio ORDER BY BronzeId DESC;       -- solo 1 fila nueva
*/
