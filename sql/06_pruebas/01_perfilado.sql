-- =============================================================================
-- sql/06_pruebas/01_perfilado.sql
-- Responsable : Fabian
-- Tarea       : F10  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Perfilado de calidad de datos de BFN_Operacional (antes de cargar Bronze).
-- Depende de  : BFN_Operacional restaurada (00_restaurar_operacional.sql)
-- Nota        : Solo lectura; se puede ejecutar varias veces. Adaptado de 05_perfilado.sql del proyecto SSIS.
--               * La tabla de saldos es dbo.SaldoInicialCuenta.
--               * Transaccion.FechaTransaccion es varchar(30): se convierte con los formatos 120 y 103,
--                 igual que silver.usp_Silver_Transaccion.
--               Cada consulta indica la regla de validación V que la cubre en Silver.
--               Resultados esperados (iguales a hallazgos_calidad.md del proyecto SSIS):
--                 Conteos de origen: Cliente 200, Cuenta 300, Moneda 4, TipoTransaccion 5, SaldoInicialCuenta 300, Transaccion 5000.
--                 1  rango 2025-01-02 .. 2027-04-15; estados A = 4956, P = 44; 2 fechas no convertibles con el formato 120
--                 2  referencias duplicadas: 0                                   (V01)
--                 3  montos nulos o <= 0: 3 filas (REF-BFN-00000101 = 0, REF-BFN-00000102 < 0, registro 111 nulo)   (V02)
--                 4  sucursal XX-999 (1 fila) y una fila sin sucursal              (V09)
--                 5  cuenta origen inexistente: REF-BFN-00000100 y registro 111; destino: 0   (V06)
--                 6  REF-BFN-00000107 sin destino y REF-BFN-00000108 con origen = destino   (V07, V08)
--                 7  moneda distinta a la de la cuenta: 1 (ninguna regla la rechaza)
--                 8  fechas fuera del rango del CSV: 1 (2027-04-15)                (V11)
--                 9  identificaciones repetidas: 0; vacía: cliente 15 (el cliente 5 tiene Nombre NULL)   (V13, V04)
--                 10 cuentas sin saldo inicial: 0; con más de uno: 0
--                 11 saldos iniciales: todos el 2025-01-01
--                 Extra: IdTransaccion NULL = 1 fila (registro 111); referencia con fecha dd/mm/aaaa: REF-BFN-00000104.
-- Para guardar la salida en un archivo:
--   sqlcmd -S . -E -f 65001 -W -s "|" -i sql\06_pruebas\01_perfilado.sql -o docs\evidencias\perfilado.txt
-- =============================================================================
USE BFN_Operacional;
SET NOCOUNT ON;

PRINT '== 1. Rango de fechas y estados';
SELECT MIN(f.Fecha) AS Desde, MAX(f.Fecha) AS Hasta,
       SUM(CASE WHEN f.Fecha IS NULL THEN 1 ELSE 0 END) AS FechasNoConvertibles
FROM dbo.Transaccion t
CROSS APPLY (SELECT COALESCE(TRY_CONVERT(DATETIME2(0), t.FechaTransaccion, 120),
                             TRY_CONVERT(DATETIME2(0), t.FechaTransaccion, 103)) AS Fecha) f;
SELECT Estado, COUNT(*) AS Cantidad FROM dbo.Transaccion GROUP BY Estado;

PRINT '== 2. Referencias duplicadas (V01)';
SELECT NumeroReferencia, COUNT(*) AS Veces FROM dbo.Transaccion
GROUP BY NumeroReferencia HAVING COUNT(*) > 1;

PRINT '== 3. Montos nulos o <= 0 (V02)';
SELECT * FROM dbo.Transaccion WHERE Monto IS NULL OR Monto <= 0;

PRINT '== 4. Sucursales usadas (comparar contra las 10 del Excel) (V09)';
SELECT CodigoSucursal, COUNT(*) AS Cantidad FROM dbo.Transaccion GROUP BY CodigoSucursal ORDER BY 1;
SELECT CodigoSucursal, COUNT(*) AS Cantidad FROM dbo.Cuenta GROUP BY CodigoSucursal ORDER BY 1;

PRINT '== 5. Cuentas origen o destino que no existen (V06, V07)';
SELECT t.* FROM dbo.Transaccion t LEFT JOIN dbo.Cuenta c ON c.IdCuenta = t.IdCuentaOrigen
WHERE c.IdCuenta IS NULL;
SELECT t.* FROM dbo.Transaccion t LEFT JOIN dbo.Cuenta c ON c.IdCuenta = t.IdCuentaDestino
WHERE t.IdCuentaDestino IS NOT NULL AND c.IdCuenta IS NULL;

PRINT '== 6. Transferencias sin destino o a la misma cuenta (V07, V08)';
SELECT t.* FROM dbo.Transaccion t
JOIN dbo.TipoTransaccion tt ON tt.IdTipoTransaccion = t.IdTipoTransaccion
WHERE tt.RequiereDestino = 1 AND (t.IdCuentaDestino IS NULL OR t.IdCuentaDestino = t.IdCuentaOrigen);

PRINT '== 7. Moneda de la transacción distinta a la de la cuenta';
SELECT COUNT(*) AS Cantidad FROM dbo.Transaccion t
JOIN dbo.Cuenta c ON c.IdCuenta = t.IdCuentaOrigen WHERE t.IdMoneda <> c.IdMoneda;

PRINT '== 8. Transacciones con fecha sin tipo de cambio en el CSV (2025-01-02 a 2026-01-01) (V11)';
SELECT COUNT(*) AS Cantidad FROM dbo.Transaccion t
CROSS APPLY (SELECT CAST(COALESCE(TRY_CONVERT(DATETIME2(0), t.FechaTransaccion, 120),
                                  TRY_CONVERT(DATETIME2(0), t.FechaTransaccion, 103)) AS DATE) AS Fecha) f
WHERE f.Fecha < '2025-01-02' OR f.Fecha > '2026-01-01';

PRINT '== 9. Clientes con identificación repetida o vacía (V13, V04)';
SELECT Identificacion, COUNT(*) AS Veces FROM dbo.Cliente GROUP BY Identificacion HAVING COUNT(*) > 1;
SELECT * FROM dbo.Cliente WHERE Identificacion IS NULL OR LTRIM(RTRIM(Identificacion)) = '';

PRINT '== 10. Cuentas sin saldo inicial y cuentas con más de un saldo inicial';
SELECT c.IdCuenta, c.NumeroCuenta FROM dbo.Cuenta c
LEFT JOIN dbo.SaldoInicialCuenta s ON s.IdCuenta = c.IdCuenta WHERE s.IdCuenta IS NULL;
SELECT IdCuenta, COUNT(*) AS Saldos FROM dbo.SaldoInicialCuenta GROUP BY IdCuenta HAVING COUNT(*) > 1;

PRINT '== 11. Fecha del saldo inicial vs primera transacción';
SELECT MIN(FechaSaldoInicial) AS PrimerSaldo, MAX(FechaSaldoInicial) AS UltimoSaldo FROM dbo.SaldoInicialCuenta;

PRINT '== Extra. Casos que la guía no cubre';
-- Transacciones con IdTransaccion NULL (la carga incremental no las extrae)
SELECT * FROM dbo.Transaccion WHERE IdTransaccion IS NULL;
-- Fechas que no vienen en formato aaaa-mm-dd hh:mi:ss
SELECT IdTransaccion, NumeroReferencia, FechaTransaccion FROM dbo.Transaccion
WHERE TRY_CONVERT(DATETIME2(0), FechaTransaccion, 120) IS NULL;
-- Conteos de las tablas de origen
SELECT 'Cliente' AS Tabla, COUNT(*) AS Filas FROM dbo.Cliente UNION ALL
SELECT 'Cuenta', COUNT(*) FROM dbo.Cuenta UNION ALL
SELECT 'Moneda', COUNT(*) FROM dbo.Moneda UNION ALL
SELECT 'TipoTransaccion', COUNT(*) FROM dbo.TipoTransaccion UNION ALL
SELECT 'SaldoInicialCuenta', COUNT(*) FROM dbo.SaldoInicialCuenta UNION ALL
SELECT 'Transaccion', COUNT(*) FROM dbo.Transaccion;
GO
