-- =============================================================================
-- sql/04_gold/10_usp_Gold_FactSaldoCuenta.sql
-- Responsable : Sebastián
-- Tarea       : S6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.FactSaldoCuenta recalculando solo lo afectado.
-- Depende de  : 00_ddl_gold.sql; FactTransaccion; DimSaldoCuenta; FactTipoCambio; DimFecha
-- Marca agua  : GOLD_FactSaldoCuenta = último TransaccionKey procesado
-- Esperado    : 3 848 filas en la 1ª corrida; 0 en la 2ª
-- Auditoría   : Extraídos = movimientos nuevos; Cargados = filas de saldo recalculadas.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_FactSaldoCuenta
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_FactSaldoCuenta', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_FactSaldoCuenta');
        IF @Desde IS NULL THROW 50001, N'Falta la marca de agua GOLD_FactSaldoCuenta en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(TransaccionKey), @Desde) FROM gold.FactTransaccion);
        SELECT @Extraidos = COUNT(*) FROM gold.FactTransaccion
         WHERE TransaccionKey > @Desde AND TransaccionKey <= @Hasta AND Estado = N'A';

        -- Saldo de arranque de cada cuenta (el más antiguo).
        SELECT CuentaKey, MonedaKey, SaldoInicial,
               YEAR(FechaSaldoInicial) * 100 + MONTH(FechaSaldoInicial) AS MesInicial
          INTO #Cuenta
          FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY CuentaKey ORDER BY FechaSaldoInicial) AS rn
                  FROM gold.DimSaldoCuenta) AS x
         WHERE rn = 1;

        -- Meses a cubrir: hasta el último mes con tipo de cambio, con su día de cierre.
        DECLARE @UltimaFecha DATE = (SELECT MAX(f.Fecha) FROM gold.FactTipoCambio AS t
                                       JOIN gold.DimFecha AS f ON f.FechaKey = t.FechaKey);
        SELECT YEAR(Fecha) * 100 + MONTH(Fecha) AS AnioMes, FechaKey AS FechaKeyCierre
          INTO #Mes
          FROM gold.DimFecha
         WHERE Fecha = EOMONTH(Fecha) AND Fecha <= @UltimaFecha;

        -- Primer mes afectado de cada cuenta.
        SELECT CuentaKey, MIN(AnioMes) AS DesdeMes
          INTO #Afectada
          FROM (
                -- 1) movimientos nuevos
                SELECT t.CuentaKey, f.Anio * 100 + f.Mes AS AnioMes
                  FROM gold.FactTransaccion AS t
                  JOIN gold.DimFecha AS f ON f.FechaKey = t.FechaKey
                 WHERE t.TransaccionKey > @Desde AND t.TransaccionKey <= @Hasta AND t.Estado = N'A'
                UNION ALL
                -- 2) meses que todavía no existen
                SELECT c.CuentaKey, m.AnioMes
                  FROM #Cuenta AS c
                  JOIN #Mes AS m ON m.AnioMes >= c.MesInicial
                 WHERE NOT EXISTS (SELECT 1 FROM gold.FactSaldoCuenta AS s
                                    WHERE s.CuentaKey = c.CuentaKey AND s.AnioMes = m.AnioMes)
                UNION ALL
                -- 3) cambió la tasa de un cierre ya calculado
                SELECT s.CuentaKey, s.AnioMes
                  FROM gold.FactSaldoCuenta AS s
                  JOIN gold.FactTipoCambio AS t ON t.FechaKey = s.FechaKeyCierre AND t.MonedaKey = s.MonedaKey
                 WHERE t.TipoCambioCRC <> s.TipoCambioCierre
                UNION ALL
                -- 4) cambió el saldo inicial de la cuenta
                SELECT s.CuentaKey, s.AnioMes
                  FROM gold.FactSaldoCuenta AS s
                  JOIN #Cuenta AS c ON c.CuentaKey = s.CuentaKey AND c.MesInicial = s.AnioMes
                 WHERE s.SaldoInicial <> c.SaldoInicial
               ) AS x
         GROUP BY CuentaKey;

        -- Apertura: saldo final del mes anterior; si no hay, el saldo inicial de la cuenta.
        SELECT a.CuentaKey, a.DesdeMes, c.MonedaKey, c.MesInicial,
               ISNULL(p.SaldoFinal, c.SaldoInicial) AS Apertura
          INTO #Base
          FROM #Afectada AS a
          JOIN #Cuenta AS c ON c.CuentaKey = a.CuentaKey
         OUTER APPLY (SELECT TOP (1) s.SaldoFinal
                        FROM gold.FactSaldoCuenta AS s
                       WHERE s.CuentaKey = a.CuentaKey AND s.AnioMes < a.DesdeMes
                       ORDER BY s.AnioMes DESC) AS p;

        DELETE s
          FROM gold.FactSaldoCuenta AS s
          JOIN #Base AS b ON b.CuentaKey = s.CuentaKey AND s.AnioMes >= b.DesdeMes;

        -- Movimientos en la moneda de la cuenta.
        SELECT t.CuentaKey, f.Anio * 100 + f.Mes AS AnioMes,
               SUM(CASE WHEN t.Naturaleza = N'C' THEN v.Monto ELSE 0 END) AS Creditos,
               SUM(CASE WHEN t.Naturaleza = N'D' THEN v.Monto ELSE 0 END) AS Debitos,
               COUNT(*) AS Cantidad
          INTO #Mov
          FROM gold.FactTransaccion AS t
          JOIN #Base AS b ON b.CuentaKey = t.CuentaKey
          JOIN gold.DimFecha AS f ON f.FechaKey = t.FechaKey
          LEFT JOIN gold.FactTipoCambio AS tc ON tc.FechaKey = t.FechaKey AND tc.MonedaKey = b.MonedaKey
         CROSS APPLY (SELECT CASE WHEN t.MonedaKey = b.MonedaKey THEN t.MontoOriginal
                                  ELSE CAST(ROUND(t.MontoCRC / tc.TipoCambioCRC, 2) AS DECIMAL(18,2)) END AS Monto) AS v
         WHERE t.Estado = N'A' AND f.Anio * 100 + f.Mes >= b.DesdeMes
         GROUP BY t.CuentaKey, f.Anio * 100 + f.Mes;

        WITH Serie AS
        (
            SELECT b.CuentaKey, m.AnioMes, m.FechaKeyCierre, b.MonedaKey,
                   ISNULL(v.Creditos, 0) AS Creditos, ISNULL(v.Debitos, 0) AS Debitos,
                   ISNULL(v.Cantidad, 0) AS Cantidad,
                   b.Apertura + SUM(ISNULL(v.Creditos, 0) - ISNULL(v.Debitos, 0))
                       OVER (PARTITION BY b.CuentaKey ORDER BY m.AnioMes ROWS UNBOUNDED PRECEDING) AS SaldoFinal
              FROM #Base AS b
              JOIN #Mes AS m ON m.AnioMes >= b.DesdeMes AND m.AnioMes >= b.MesInicial
              LEFT JOIN #Mov AS v ON v.CuentaKey = b.CuentaKey AND v.AnioMes = m.AnioMes
        )
        INSERT INTO gold.FactSaldoCuenta
              (CuentaKey, AnioMes, FechaKeyCierre, MonedaKey, SaldoInicial, TotalCreditos, TotalDebitos,
               SaldoFinal, TipoCambioCierre, SaldoInicialCRC, TotalCreditosCRC, TotalDebitosCRC,
               SaldoFinalCRC, CantidadMovimientos, IdEjecucion)
        SELECT s.CuentaKey, s.AnioMes, s.FechaKeyCierre, s.MonedaKey,
               s.SaldoFinal - s.Creditos + s.Debitos, s.Creditos, s.Debitos, s.SaldoFinal, t.TipoCambioCRC,
               ROUND((s.SaldoFinal - s.Creditos + s.Debitos) * t.TipoCambioCRC, 2),
               ROUND(s.Creditos * t.TipoCambioCRC, 2),
               ROUND(s.Debitos * t.TipoCambioCRC, 2),
               ROUND(s.SaldoFinal * t.TipoCambioCRC, 2),
               s.Cantidad, @IdEjecucion
          FROM Serie AS s
          JOIN gold.FactTipoCambio AS t ON t.FechaKey = s.FechaKeyCierre AND t.MonedaKey = s.MonedaKey;
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_FactSaldoCuenta';
        COMMIT;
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
