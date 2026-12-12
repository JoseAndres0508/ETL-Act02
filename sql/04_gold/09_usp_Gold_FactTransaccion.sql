-- =============================================================================
-- sql/04_gold/09_usp_Gold_FactTransaccion.sql
-- Responsable : Josito
-- Tarea       : J6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.FactTransaccion de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.Transaccion; todas las Dim; FactTipoCambio
-- Marca agua  : GOLD_FactTransaccion (SilverTransaccionId)  (ctl.ControlCarga)
-- Esperado    : 5 918 (4 922 ORIGEN + 996 DESTINO) filas; 2ª corrida: 0
-- Nota        : Misma lógica que ETL02_FactTransaccion del proyecto SSIS:
--   * ORIGEN siempre (cuenta y cliente de origen, NaturalezaOrigen);
--     DESTINO solo si el tipo RequiereDestino (cuenta y cliente destino, NaturalezaDestino).
--   * TipoCambio = tasa del día de la transacción en su moneda (gold.FactTipoCambio).
--   * MontoCRC = ROUND(MontoOriginal * TipoCambio, 2).
--   * MontoConSigno = +MontoOriginal si Naturaleza = 'C', -MontoOriginal si 'D'
--     (en la moneda original, como el SSIS).
--   * Se cargan todos los estados (A y P); gold.usp_Gold_FactSaldoCuenta filtra Estado = 'A'.
--   * Silver ya validó todo (V01–V11). Si falta una llave en Gold, es un error de orden
--     de carga: el procedimiento falla con un mensaje claro (no descarta en silencio).
--   * TransaccionKey crece en orden (SilverTransaccionId, ORIGEN antes que DESTINO):
--     es la marca de agua de gold.usp_Gold_FactSaldoCuenta.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_FactTransaccion
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_FactTransaccion', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_FactTransaccion');
        IF @Desde IS NULL
            THROW 50040, N'Falta la marca de agua GOLD_FactTransaccion en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(SilverTransaccionId), @Desde) FROM silver.Transaccion);

        -- ---------------------------------------------------------------------
        -- 1) Lote nuevo de Silver con sus llaves de Gold
        -- ---------------------------------------------------------------------
        SELECT s.SilverTransaccionId,
               s.IdTransaccion,
               YEAR(s.FechaTransaccion) * 10000 + MONTH(s.FechaTransaccion) * 100 + DAY(s.FechaTransaccion) AS FechaKey,
               f.FechaKey          AS FechaKeyDim,
               tt.TipoTransaccionKey, tt.RequiereDestino, tt.NaturalezaOrigen, tt.NaturalezaDestino,
               co.CuentaKey        AS CuentaKeyOrigen,  co.ClienteKey AS ClienteKeyOrigen,
               cd.CuentaKey        AS CuentaKeyDestino, cd.ClienteKey AS ClienteKeyDestino,
               su.SucursalKey,
               mo.MonedaKey,
               tc.TipoCambioCRC,
               s.Monto, s.NumeroReferencia, s.Estado
        INTO   #Lote
        FROM   silver.Transaccion s
        LEFT JOIN gold.DimFecha           f  ON f.Fecha              = CAST(s.FechaTransaccion AS DATE)
        LEFT JOIN gold.DimTipoTransaccion tt ON tt.IdTipoTransaccion = s.IdTipoTransaccion
        LEFT JOIN gold.DimCuenta          co ON co.IdCuenta          = s.IdCuentaOrigen
        LEFT JOIN gold.DimCuenta          cd ON cd.IdCuenta          = s.IdCuentaDestino
        LEFT JOIN gold.DimSucursal        su ON su.CodigoSucursal    = s.CodigoSucursal
        LEFT JOIN gold.DimMoneda          mo ON mo.IdMoneda          = s.IdMoneda
        LEFT JOIN gold.FactTipoCambio     tc ON tc.FechaKey = f.FechaKey AND tc.MonedaKey = mo.MonedaKey
        WHERE  s.SilverTransaccionId > @Desde AND s.SilverTransaccionId <= @Hasta;
        SET @Extraidos = @@ROWCOUNT;

        -- ---------------------------------------------------------------------
        -- 2) Integridad: toda llave debe existir (si no, se cargó en desorden)
        -- ---------------------------------------------------------------------
        DECLARE @Falta NVARCHAR(400) =
            (SELECT TOP (1) CONCAT(N'IdTransaccion ', IdTransaccion, N': falta ',
                    CASE WHEN FechaKeyDim        IS NULL THEN N'la fecha en gold.DimFecha'
                         WHEN TipoTransaccionKey IS NULL THEN N'el tipo en gold.DimTipoTransaccion'
                         WHEN CuentaKeyOrigen    IS NULL THEN N'la cuenta origen en gold.DimCuenta'
                         WHEN RequiereDestino = 1 AND CuentaKeyDestino IS NULL THEN N'la cuenta destino en gold.DimCuenta'
                         WHEN SucursalKey        IS NULL THEN N'la sucursal en gold.DimSucursal'
                         WHEN MonedaKey          IS NULL THEN N'la moneda en gold.DimMoneda'
                         ELSE N'el tipo de cambio en gold.FactTipoCambio' END,
                    N'. Ejecutar antes las dimensiones y gold.usp_Gold_FactTipoCambio.')
             FROM  #Lote
             WHERE FechaKeyDim IS NULL OR TipoTransaccionKey IS NULL OR CuentaKeyOrigen IS NULL
                OR (RequiereDestino = 1 AND CuentaKeyDestino IS NULL)
                OR SucursalKey IS NULL OR MonedaKey IS NULL OR TipoCambioCRC IS NULL
             ORDER BY SilverTransaccionId);
        IF @Falta IS NOT NULL
            THROW 50041, @Falta, 1;

        -- ---------------------------------------------------------------------
        -- 3) Movimientos: ORIGEN siempre, DESTINO si el tipo lo requiere
        -- ---------------------------------------------------------------------
        SELECT l.SilverTransaccionId, l.IdTransaccion, m.TipoMovimiento, m.Orden, l.FechaKey,
               m.CuentaKey, m.ClienteKey, l.SucursalKey, l.MonedaKey, l.TipoTransaccionKey,
               m.Naturaleza, l.Monto, l.TipoCambioCRC, l.NumeroReferencia, l.Estado
        INTO   #Mov
        FROM   #Lote l
        CROSS APPLY (SELECT N'ORIGEN' AS TipoMovimiento, 1 AS Orden,
                            l.CuentaKeyOrigen AS CuentaKey, l.ClienteKeyOrigen AS ClienteKey,
                            l.NaturalezaOrigen AS Naturaleza
                     UNION ALL
                     SELECT N'DESTINO', 2, l.CuentaKeyDestino, l.ClienteKeyDestino, l.NaturalezaDestino
                     WHERE  l.RequiereDestino = 1) m;

        -- ---------------------------------------------------------------------
        -- 4) Carga (guardia NOT EXISTS + UQ) y marca de agua
        -- ---------------------------------------------------------------------
        INSERT INTO gold.FactTransaccion
               (IdTransaccion, TipoMovimiento, FechaKey, CuentaKey, ClienteKey, SucursalKey, MonedaKey,
                TipoTransaccionKey, Naturaleza, MontoOriginal, TipoCambio, MontoCRC, MontoConSigno,
                NumeroReferencia, Estado, IdEjecucion)
        SELECT m.IdTransaccion, m.TipoMovimiento, m.FechaKey, m.CuentaKey, m.ClienteKey, m.SucursalKey, m.MonedaKey,
               m.TipoTransaccionKey, m.Naturaleza, m.Monto, m.TipoCambioCRC,
               CAST(ROUND(m.Monto * m.TipoCambioCRC, 2) AS DECIMAL(18,2)),
               CASE WHEN m.Naturaleza = N'C' THEN m.Monto ELSE -m.Monto END,
               m.NumeroReferencia, m.Estado, @IdEjecucion
        FROM   #Mov m
        WHERE  NOT EXISTS (SELECT 1 FROM gold.FactTransaccion g
                           WHERE g.IdTransaccion = m.IdTransaccion AND g.TipoMovimiento = m.TipoMovimiento)
        ORDER BY m.SilverTransaccionId, m.Orden;
        SET @Cargados = @@ROWCOUNT;

        -- Transacciones del lote que no generaron su ORIGEN (ya existían en Gold)
        SELECT @Rechazados = COUNT(*)
        FROM   #Lote l
        WHERE  NOT EXISTS (SELECT 1 FROM gold.FactTransaccion g
                           WHERE g.IdTransaccion = l.IdTransaccion AND g.TipoMovimiento = N'ORIGEN'
                             AND g.IdEjecucion = @IdEjecucion);

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_FactTransaccion';

        COMMIT;
        -- Extraídos = transacciones de Silver; Cargados = movimientos (ORIGEN + DESTINO)
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Rechazados, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, 0, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO

/* Prueba rápida (ejecutar por separado; antes: Silver completo, dimensiones y FactTipoCambio):
   EXEC gold.usp_Gold_FactTransaccion;   -- 1ª vez: 4 922 extraídas / 5 918 cargadas
   EXEC gold.usp_Gold_FactTransaccion;   -- 2ª vez: 0 / 0
   SELECT TipoMovimiento, COUNT(*) AS Filas FROM gold.FactTransaccion GROUP BY TipoMovimiento;  -- 4 922 / 996
   SELECT IdTransaccion, TipoMovimiento, COUNT(*) FROM gold.FactTransaccion
   GROUP BY IdTransaccion, TipoMovimiento HAVING COUNT(*) > 1;                                  -- 0 filas
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_FactTransaccion' ORDER BY IdEjecucion DESC;
*/
