-- =============================================================================
-- sql/06_pruebas/05_control_saldos.sql
-- Responsable : Sebastián
-- Tarea       : S6/S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Recalcular todos los saldos (solo control) y compararlos con
--               gold.FactSaldoCuenta. Solo lectura.
-- Esperado    : 0 filas de diferencias.
-- =============================================================================
USE BFN_Medallion;
GO

WITH Cuenta AS
(
    SELECT CuentaKey, MonedaKey, SaldoInicial,
           YEAR(FechaSaldoInicial) * 100 + MONTH(FechaSaldoInicial) AS MesInicial,
           ROW_NUMBER() OVER (PARTITION BY CuentaKey ORDER BY FechaSaldoInicial) AS rn
      FROM gold.DimSaldoCuenta
),
Mes AS
(
    SELECT f.Anio * 100 + f.Mes AS AnioMes, f.FechaKey
      FROM gold.DimFecha AS f
     WHERE f.Fecha = EOMONTH(f.Fecha)
       AND f.Fecha <= (SELECT MAX(d.Fecha) FROM gold.FactTipoCambio AS t
                         JOIN gold.DimFecha AS d ON d.FechaKey = t.FechaKey)
),
Mov AS
(
    SELECT t.CuentaKey, f.Anio * 100 + f.Mes AS AnioMes,
           SUM(CASE WHEN t.Naturaleza = N'C' THEN 1 ELSE -1 END *
               CASE WHEN t.MonedaKey = c.MonedaKey THEN t.MontoOriginal
                    ELSE CAST(ROUND(t.MontoCRC / tc.TipoCambioCRC, 2) AS DECIMAL(18,2)) END) AS Neto
      FROM gold.FactTransaccion AS t
      JOIN Cuenta AS c ON c.CuentaKey = t.CuentaKey AND c.rn = 1
      JOIN gold.DimFecha AS f ON f.FechaKey = t.FechaKey
      LEFT JOIN gold.FactTipoCambio AS tc ON tc.FechaKey = t.FechaKey AND tc.MonedaKey = c.MonedaKey
     WHERE t.Estado = N'A'
     GROUP BY t.CuentaKey, f.Anio * 100 + f.Mes
),
Control AS
(
    SELECT c.CuentaKey, m.AnioMes, m.FechaKey, c.MonedaKey,
           c.SaldoInicial + SUM(ISNULL(v.Neto, 0))
               OVER (PARTITION BY c.CuentaKey ORDER BY m.AnioMes ROWS UNBOUNDED PRECEDING) AS SaldoFinal
      FROM Cuenta AS c
      JOIN Mes AS m ON m.AnioMes >= c.MesInicial
      LEFT JOIN Mov AS v ON v.CuentaKey = c.CuentaKey AND v.AnioMes = m.AnioMes
     WHERE c.rn = 1
),
ControlCRC AS
(
    SELECT k.CuentaKey, k.AnioMes, k.SaldoFinal,
           CAST(ROUND(k.SaldoFinal * t.TipoCambioCRC, 2) AS DECIMAL(18,2)) AS SaldoFinalCRC
      FROM Control AS k
      JOIN gold.FactTipoCambio AS t ON t.FechaKey = k.FechaKey AND t.MonedaKey = k.MonedaKey
)
SELECT ISNULL(k.CuentaKey, s.CuentaKey) AS CuentaKey,
       ISNULL(k.AnioMes, s.AnioMes)     AS AnioMes,
       k.SaldoFinal    AS SaldoControl,    s.SaldoFinal    AS SaldoCargado,
       k.SaldoFinalCRC AS SaldoControlCRC, s.SaldoFinalCRC AS SaldoCargadoCRC
  FROM ControlCRC AS k
  FULL OUTER JOIN gold.FactSaldoCuenta AS s ON s.CuentaKey = k.CuentaKey AND s.AnioMes = k.AnioMes
 WHERE k.CuentaKey IS NULL OR s.CuentaKey IS NULL
    OR k.SaldoFinal <> s.SaldoFinal OR k.SaldoFinalCRC <> s.SaldoFinalCRC;
GO
