-- =============================================================================
-- sql/03_silver/04_usp_Silver_TipoCambioDiario.sql
-- Responsable : Fabian
-- Tarea       : F7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Validar el tipo de cambio crudo del CSV y dejar en silver.TipoCambioDiario un
--               calendario diario completo por moneda.
-- Depende de  : 00_ddl_silver.sql; silver.usp_Silver_Moneda; bronze.usp_Bronze_TipoCambio
-- Reglas      : V01 (fecha+moneda repetida), V02 (tasa nula o <= 0), V03 (fecha nula o inválida),
--               V10 (moneda no existe en silver.Moneda), V15 (fecha fuera de 2024-01-01..2026-12-31, el rango de DimFecha)
--               + completar calendario: moneda base = 1 ('Moneda base'); USD/EUR sin tasa toman la del día
--               anterior más cercano o, si no existe, la siguiente ('Completada').
-- Marca agua  : SILVER_TipoCambioDiario = último BronzeId procesado (ctl.ControlCarga); la tabla es
--               pequeña, por eso el calendario se reconstruye con MERGE en cada corrida.
-- Esperado    : 1 188 filas (396 días x 3 monedas: 2025-01-01 a 2026-01-31) en la primera corrida;
--               730 reales + 396 de moneda base + 62 completadas. Segunda corrida: 0 extraídas / 0 cargadas.
-- Nota        : Gold deriva EsTasaCompletada = (Fuente IN ('Completada','Moneda base')), porque
--               silver.TipoCambioDiario no tiene esa columna. Una moneda sin ninguna tasa real
--               (la cuarta moneda del origen) no se completa: no se inventan tasas.
--               Los rechazados no se guardan: Rechazados = Extraídos - filas válidas.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_TipoCambioDiario
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_TipoCambioDiario', @IdEjecucion OUTPUT;
    BEGIN TRY
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WHERE Proceso = N'SILVER_TipoCambioDiario');
        DECLARE @Hasta BIGINT;
        DECLARE @FechaMin DATE = '2024-01-01', @FechaMax DATE = '2026-12-31';   -- rango de gold.DimFecha (V15)
        IF @Desde IS NULL
            THROW 50013, N'Falta la marca de agua SILVER_TipoCambioDiario en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;

        -- 1) Filas nuevas de Bronze con tipos convertidos; la última versión por fecha y moneda (V01)
        SELECT b.BronzeId,
               TRY_CONVERT(DATE, LTRIM(RTRIM(b.FechaTipoCambio)), 23)       AS Fecha,
               UPPER(LTRIM(RTRIM(b.CodigoMoneda)))                          AS Moneda,
               TRY_CONVERT(DECIMAL(18,6), LTRIM(RTRIM(b.TipoCambioCRC)))    AS Tasa,
               NULLIF(LTRIM(RTRIM(b.Fuente)), N'')                          AS Fuente,
               NULLIF(LTRIM(RTRIM(b.Referencia)), N'')                      AS Referencia
        INTO   #Crudo
        FROM   bronze.TipoCambio b
        WHERE  b.BronzeId > @Desde;

        SELECT @Hasta = MAX(BronzeId) FROM #Crudo;

        SELECT c.*, ROW_NUMBER() OVER (PARTITION BY c.Fecha, c.Moneda ORDER BY c.BronzeId DESC) AS rn
        INTO   #Nuevo
        FROM   #Crudo c;
        SELECT * INTO #Ultimo FROM #Nuevo WHERE rn = 1;
        SET @Extraidos = @@ROWCOUNT;

        -- 2) Validación: V03 fecha; V15 rango; V02 tasa; V10 moneda existente
        SELECT u.Fecha, u.Moneda, u.Tasa, u.Fuente, u.Referencia
        INTO   #Valido
        FROM   #Ultimo u
        WHERE  u.Fecha IS NOT NULL
          AND  u.Fecha BETWEEN @FechaMin AND @FechaMax
          AND  u.Tasa IS NOT NULL AND u.Tasa > 0
          AND  EXISTS (SELECT 1 FROM silver.Moneda m WHERE m.CodigoISO = u.Moneda AND m.EsBase = 0);
        SET @Rechazados = @Extraidos - @@ROWCOUNT;

        -- 3) Tasas reales = las ya guardadas en Silver (no completadas) + las nuevas válidas (las nuevas ganan)
        SELECT r.Fecha, r.Moneda, r.Tasa, r.Fuente, r.Referencia
        INTO   #Real
        FROM  (SELECT s.FechaTipoCambio AS Fecha, s.CodigoMoneda AS Moneda, s.TipoCambioCRC AS Tasa,
                      s.Fuente, s.Referencia
               FROM   silver.TipoCambioDiario s
               WHERE  ISNULL(s.Fuente, N'') NOT IN (N'Completada', N'Moneda base')
                 AND  NOT EXISTS (SELECT 1 FROM #Valido v WHERE v.Fecha = s.FechaTipoCambio AND v.Moneda = s.CodigoMoneda)
               UNION ALL
               SELECT v.Fecha, v.Moneda, v.Tasa, v.Fuente, v.Referencia FROM #Valido v) r;
        CREATE UNIQUE CLUSTERED INDEX IX_Real ON #Real (Moneda, Fecha);

        -- 4) Calendario: del 1 de enero del primer año real al fin del mes de la última tasa real
        DECLARE @Ini DATE, @Fin DATE;
        SELECT @Ini = DATEFROMPARTS(YEAR(MIN(Fecha)), 1, 1), @Fin = EOMONTH(MAX(Fecha)) FROM #Real;

        CREATE TABLE #Final (Fecha DATE NOT NULL, Moneda NCHAR(3) NOT NULL, Tasa DECIMAL(18,6) NOT NULL,
                             Fuente NVARCHAR(100) NULL, Referencia NVARCHAR(100) NULL,
                             PRIMARY KEY (Fecha, Moneda));

        IF @Ini IS NOT NULL
        BEGIN
            ;WITH Dias AS (
                SELECT @Ini AS Fecha
                UNION ALL
                SELECT DATEADD(DAY, 1, Fecha) FROM Dias WHERE Fecha < @Fin)
            SELECT Fecha INTO #Dias FROM Dias OPTION (MAXRECURSION 0);

            -- 4a) Moneda base: tasa 1 todos los días
            INSERT INTO #Final (Fecha, Moneda, Tasa, Fuente, Referencia)
            SELECT d.Fecha, m.CodigoISO, 1, N'Moneda base', NULL
            FROM   #Dias d CROSS JOIN silver.Moneda m
            WHERE  m.EsBase = 1;

            -- 4b) Demás monedas con al menos una tasa real: real si existe, si no la del día anterior más cercano o la siguiente
            INSERT INTO #Final (Fecha, Moneda, Tasa, Fuente, Referencia)
            SELECT d.Fecha, m.CodigoISO,
                   COALESCE(r.Tasa, ant.Tasa, sig.Tasa),
                   CASE WHEN r.Tasa IS NOT NULL THEN r.Fuente ELSE N'Completada' END,
                   CASE WHEN r.Tasa IS NOT NULL THEN r.Referencia END
            FROM   #Dias d
            CROSS JOIN (SELECT DISTINCT Moneda AS CodigoISO FROM #Real) m
            LEFT JOIN #Real r ON r.Moneda = m.CodigoISO AND r.Fecha = d.Fecha
            OUTER APPLY (SELECT TOP (1) x.Tasa FROM #Real x
                         WHERE x.Moneda = m.CodigoISO AND x.Fecha < d.Fecha ORDER BY x.Fecha DESC) ant
            OUTER APPLY (SELECT TOP (1) x.Tasa FROM #Real x
                         WHERE x.Moneda = m.CodigoISO AND x.Fecha > d.Fecha ORDER BY x.Fecha ASC) sig;
        END;

        -- 5) Carga (MERGE) y marca de agua en la misma transacción
        BEGIN TRAN;
        MERGE silver.TipoCambioDiario AS t
        USING #Final AS s ON t.FechaTipoCambio = s.Fecha AND t.CodigoMoneda = s.Moneda
        WHEN MATCHED AND (t.TipoCambioCRC <> s.Tasa
                          OR ISNULL(t.Fuente, N'') <> ISNULL(s.Fuente, N'')
                          OR ISNULL(t.Referencia, N'') <> ISNULL(s.Referencia, N'')) THEN
            UPDATE SET TipoCambioCRC = s.Tasa, Fuente = s.Fuente, Referencia = s.Referencia,
                       IdEjecucion = @IdEjecucion, FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (FechaTipoCambio, CodigoMoneda, TipoCambioCRC, Fuente, Referencia, IdEjecucion)
            VALUES (s.Fecha, s.Moneda, s.Tasa, s.Fuente, s.Referencia, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = ISNULL(@Hasta, UltimoValor), FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_TipoCambioDiario';
        COMMIT;

        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Rechazados, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, @Rechazados, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO

/* Prueba rápida (ejecutar por separado; antes: silver.usp_Silver_Moneda y bronze.usp_Bronze_TipoCambio):
   EXEC silver.usp_Silver_TipoCambioDiario;   -- 1ª vez: 730 extraídas / 1188 cargadas (730 reales + 396 base + 62 completadas) / 0 rechazadas
   EXEC silver.usp_Silver_TipoCambioDiario;   -- 2ª vez: 0 / 0 / 0
   SELECT CodigoMoneda, COUNT(*) AS Filas, MIN(FechaTipoCambio) AS Desde, MAX(FechaTipoCambio) AS Hasta,
          SUM(CASE WHEN Fuente = N'Completada' THEN 1 ELSE 0 END) AS Completadas
   FROM silver.TipoCambioDiario GROUP BY CodigoMoneda;      -- 3 monedas x 396 días
   SELECT * FROM silver.TipoCambioDiario WHERE FechaTipoCambio = '2025-01-01';  -- USD/EUR toman la tasa del 2025-01-02
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'silver.usp_Silver_TipoCambioDiario' ORDER BY IdEjecucion DESC;
*/
