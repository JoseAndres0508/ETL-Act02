-- =============================================================================
-- sql/03_silver/08_usp_Silver_Transaccion.sql
-- Responsable : Josito
-- Tarea       : J5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Transaccion.
-- Depende de  : 00_ddl_silver.sql; Todas las Silver anteriores; Bronze Transaccion
-- Reglas      : V01 a V11 (orden: V01, V02, V03, V04, V05, V06, V07, V08, V09, V10, V11); fecha con COALESCE(TRY_CONVERT(...,120), TRY_CONVERT(...,103)); dedupe por referencia e IdTransaccion dentro del lote y contra lo ya cargado
-- Marca agua  : SILVER_Transaccion (por BronzeId)  (ctl.ControlCarga)
-- Esperado    : 4 922 válidas de 4 999 extraídas (77 descartadas) filas
-- Nota        : Misma lógica que ETL02_FactTransaccion del proyecto SSIS:
--   * Cada fila se descarta por la PRIMERA regla que incumple, en el orden V01..V11.
--   * V01 se evalúa contra TODO el historial de bronze.Transaccion (lote + lo ya
--     procesado, incluso filas rechazadas antes), igual que el SSIS sobre stg:
--       - referencia repetida: queda la de menor IdTransaccion;
--       - IdTransaccion repetido: queda la primera en llegar (BronzeId menor; Bronze
--         carga ordenado por IdTransaccion y referencia).
--   * La fecha 12-30-2025 (formato 110) NO se convierte, a propósito (V03), para
--     reproducir los conteos del SSIS (ver sección 11 de REPARTO_TRABAJO.md).
--   * Las filas rechazadas no se guardan: Rechazados = Extraídos - Cargados.
--   * @Detalle = 1 devuelve el conteo de descartes por regla (para pruebas y defensa).
--     Esperado: V01 1 · V02 2 · V03 1 · V04 1 · V06 67 · V07 1 · V08 1 · V09 1 · V11 2 = 77.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_Transaccion
    @Detalle BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_Transaccion', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'SILVER_Transaccion');
        IF @Desde IS NULL
            THROW 50020, N'Falta la marca de agua SILVER_Transaccion en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(BronzeId), @Desde) FROM bronze.Transaccion);

        -- ---------------------------------------------------------------------
        -- 1) V01 sobre el historial completo de Bronze (hasta @Hasta)
        -- ---------------------------------------------------------------------
        SELECT h.BronzeId,
               CASE WHEN h.Referencia IS NOT NULL
                     AND ROW_NUMBER() OVER (PARTITION BY h.Referencia ORDER BY h.IdTransaccion, h.BronzeId) > 1
                    THEN 1 ELSE 0 END AS RefRepetida,
               CASE WHEN h.IdTransaccion IS NOT NULL
                     AND ROW_NUMBER() OVER (PARTITION BY h.IdTransaccion ORDER BY h.BronzeId) > 1
                    THEN 1 ELSE 0 END AS IdRepetido
        INTO   #Duplicado
        FROM  (SELECT BronzeId, IdTransaccion,
                      NULLIF(LTRIM(RTRIM(NumeroReferencia)), N'') AS Referencia
               FROM   bronze.Transaccion
               WHERE  BronzeId <= @Hasta) h;

        -- ---------------------------------------------------------------------
        -- 2) Lote nuevo, limpio y tipado
        -- ---------------------------------------------------------------------
        SELECT b.BronzeId,
               b.IdTransaccion,
               b.IdCuentaOrigen,
               b.IdCuentaDestino,
               NULLIF(UPPER(LTRIM(RTRIM(b.CodigoSucursal))), N'')        AS CodigoSucursal,
               b.IdTipoTransaccion,
               b.IdMoneda,
               COALESCE(TRY_CONVERT(DATETIME2(0), LTRIM(RTRIM(b.FechaTransaccion)), 120),
                        TRY_CONVERT(DATETIME2(0), LTRIM(RTRIM(b.FechaTransaccion)), 103)) AS FechaTransaccion,
               b.FechaRegistro,
               b.Monto,
               NULLIF(LTRIM(RTRIM(b.Descripcion)), N'')                  AS Descripcion,
               NULLIF(LTRIM(RTRIM(b.NumeroReferencia)), N'')             AS NumeroReferencia,
               NULLIF(UPPER(LTRIM(RTRIM(b.Estado))), N'')                AS Estado,
               d.RefRepetida, d.IdRepetido
        INTO   #Lote
        FROM   bronze.Transaccion b
        JOIN   #Duplicado d ON d.BronzeId = b.BronzeId
        WHERE  b.BronzeId > @Desde AND b.BronzeId <= @Hasta;
        SET @Extraidos = @@ROWCOUNT;

        -- ---------------------------------------------------------------------
        -- 3) Validación: primera regla que incumple (NULL = fila válida)
        -- ---------------------------------------------------------------------
        SELECT l.*,
               CASE
                   WHEN l.RefRepetida = 1 OR l.IdRepetido = 1                         THEN N'V01'
                   WHEN l.Monto IS NULL OR l.Monto <= 0                               THEN N'V02'
                   WHEN l.FechaTransaccion IS NULL                                    THEN N'V03'
                   WHEN l.IdCuentaOrigen IS NULL OR l.IdTipoTransaccion IS NULL
                     OR l.IdMoneda IS NULL OR l.NumeroReferencia IS NULL
                     OR l.Estado IS NULL                                              THEN N'V04'
                   WHEN tt.IdTipoTransaccion IS NULL                                  THEN N'V05'
                   WHEN co.IdCuenta IS NULL                                           THEN N'V06'
                   WHEN tt.RequiereDestino = 1 AND cd.IdCuenta IS NULL                THEN N'V07'
                   WHEN tt.RequiereDestino = 1 AND l.IdCuentaOrigen = l.IdCuentaDestino THEN N'V08'
                   WHEN su.CodigoSucursal IS NULL                                     THEN N'V09'
                   WHEN mo.IdMoneda IS NULL                                           THEN N'V10'
                   WHEN NOT EXISTS (SELECT 1 FROM silver.TipoCambioDiario tc
                                    WHERE tc.CodigoMoneda = mo.CodigoISO
                                      AND tc.FechaTipoCambio = CAST(l.FechaTransaccion AS DATE)) THEN N'V11'
               END AS Regla
        INTO   #Evaluado
        FROM   #Lote l
        LEFT JOIN silver.TipoTransaccion tt ON tt.IdTipoTransaccion = l.IdTipoTransaccion
        LEFT JOIN silver.Cuenta          co ON co.IdCuenta          = l.IdCuentaOrigen
        LEFT JOIN silver.Cuenta          cd ON cd.IdCuenta          = l.IdCuentaDestino
        LEFT JOIN silver.Sucursal        su ON su.CodigoSucursal    = l.CodigoSucursal
        LEFT JOIN silver.Moneda          mo ON mo.IdMoneda          = l.IdMoneda;

        -- ---------------------------------------------------------------------
        -- 4) Carga de las válidas (solo INSERT: una transacción no cambia) + marca de agua
        -- ---------------------------------------------------------------------
        INSERT INTO silver.Transaccion
               (IdTransaccion, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal, IdTipoTransaccion, IdMoneda,
                FechaTransaccion, FechaRegistro, Monto, Descripcion, NumeroReferencia, Estado, IdEjecucion)
        SELECT e.IdTransaccion, e.IdCuentaOrigen, e.IdCuentaDestino, e.CodigoSucursal, e.IdTipoTransaccion, e.IdMoneda,
               e.FechaTransaccion, e.FechaRegistro, e.Monto, e.Descripcion, e.NumeroReferencia, e.Estado, @IdEjecucion
        FROM   #Evaluado e
        WHERE  e.Regla IS NULL
          -- segunda defensa: nunca duplicar lo ya cargado
          AND  NOT EXISTS (SELECT 1 FROM silver.Transaccion s
                           WHERE s.IdTransaccion = e.IdTransaccion OR s.NumeroReferencia = e.NumeroReferencia)
        ORDER BY e.BronzeId;      -- SilverTransaccionId sigue el orden de llegada
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_Transaccion';

        COMMIT;

        IF @Detalle = 1
            SELECT ISNULL(Regla, N'VÁLIDA') AS Regla, COUNT(*) AS Filas
            FROM   #Evaluado
            GROUP BY Regla
            ORDER BY Regla;

        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Extraidos - @Cargados, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, 0, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO

/* Prueba rápida (ejecutar por separado; antes: Bronze completo y Silver Moneda, TipoTransaccion,
   Sucursal, TipoCambioDiario, Cliente y Cuenta):
   EXEC silver.usp_Silver_Transaccion @Detalle = 1;   -- 1ª vez: 4 999 extraídas / 4 922 cargadas / 77 rechazadas
                                                     --   V01 1 · V02 2 · V03 1 · V04 1 · V06 67 · V07 1 · V08 1 · V09 1 · V11 2
   EXEC silver.usp_Silver_Transaccion;                -- 2ª vez: 0 / 0 / 0
   SELECT COUNT(*) AS Filas FROM silver.Transaccion;  -- 4 922
   SELECT * FROM ctl.ControlCarga WHERE Proceso = N'SILVER_Transaccion';
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'silver.usp_Silver_Transaccion' ORDER BY IdEjecucion DESC;
*/
