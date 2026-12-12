-- =============================================================================
-- sql/04_gold/08_usp_Gold_FactTipoCambio.sql
-- Responsable : Fabian
-- Tarea       : F9  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.FactTipoCambio de forma incremental desde silver.TipoCambioDiario.
-- Depende de  : 00_ddl_gold.sql; silver.TipoCambioDiario; gold.DimFecha (J4); gold.DimMoneda (F8); 03_ctl_semilla.sql
-- Marca agua  : GOLD_FactTipoCambio = último IdEjecucion de silver.TipoCambioDiario ya procesado (ctl.ControlCarga)
-- Esperado    : 1 188 filas (396 días x 3 monedas)
-- Nota        : Solo se leen filas de Silver con IdEjecucion > marca de agua (Silver estampa su IdEjecucion
--               en las filas que inserta o cambia). MERGE tipo 1: se actualiza solo si algún atributo cambió.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- Nota        : FechaKey = yyyymmdd. gold.FactTipoCambio no tiene columna EsTasaCompletada, así que
--               Fuente/Referencia de Silver no se llevan a Gold.
--               Si alguna fecha no existe en gold.DimFecha o alguna moneda no existe en gold.DimMoneda, el
--               procedimiento falla (y revierte) en vez de saltarse filas: así la marca de agua nunca avanza
--               sobre datos que no se cargaron. Ejecutar antes usp_Gold_DimFecha y usp_Gold_DimMoneda.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_FactTipoCambio
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_FactTipoCambio', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_FactTipoCambio');
        IF @Desde IS NULL
            THROW 50020, N'Falta la marca de agua GOLD_FactTipoCambio en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.TipoCambioDiario WHERE IdEjecucion > @Desde);

        SELECT YEAR(s.FechaTipoCambio) * 10000 + MONTH(s.FechaTipoCambio) * 100 + DAY(s.FechaTipoCambio) AS FechaKey,
               m.MonedaKey,
               s.TipoCambioCRC
          INTO #Origen
          FROM silver.TipoCambioDiario AS s
          LEFT JOIN gold.DimMoneda AS m ON m.CodigoISO = s.CodigoMoneda
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;
        SET @Extraidos = @@ROWCOUNT;

        IF EXISTS (SELECT 1 FROM #Origen WHERE MonedaKey IS NULL)
            THROW 50021, N'Hay monedas de silver.TipoCambioDiario que no están en gold.DimMoneda (ejecutar gold.usp_Gold_DimMoneda).', 1;
        IF EXISTS (SELECT 1 FROM #Origen o WHERE NOT EXISTS (SELECT 1 FROM gold.DimFecha f WHERE f.FechaKey = o.FechaKey))
            THROW 50022, N'Hay fechas de silver.TipoCambioDiario que no están en gold.DimFecha (ejecutar gold.usp_Gold_DimFecha).', 1;

        MERGE gold.FactTipoCambio AS d
        USING #Origen AS o
           ON d.FechaKey = o.FechaKey AND d.MonedaKey = o.MonedaKey
        WHEN MATCHED AND d.TipoCambioCRC <> o.TipoCambioCRC THEN
            UPDATE SET d.TipoCambioCRC = o.TipoCambioCRC, d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (FechaKey, MonedaKey, TipoCambioCRC, IdEjecucion)
            VALUES (o.FechaKey, o.MonedaKey, o.TipoCambioCRC, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_FactTipoCambio';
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

/* Prueba rápida (ejecutar por separado; antes: silver.usp_Silver_TipoCambioDiario, gold.usp_Gold_DimFecha, gold.usp_Gold_DimMoneda):
   EXEC gold.usp_Gold_FactTipoCambio;    -- 1ª vez: 1188 extraídas / 1188 cargadas
   EXEC gold.usp_Gold_FactTipoCambio;    -- 2ª vez: 0 / 0
   SELECT m.CodigoISO, COUNT(*) AS Filas, MIN(f.Fecha) AS Desde, MAX(f.Fecha) AS Hasta
   FROM gold.FactTipoCambio t JOIN gold.DimMoneda m ON m.MonedaKey = t.MonedaKey
   JOIN gold.DimFecha f ON f.FechaKey = t.FechaKey GROUP BY m.CodigoISO;      -- 3 monedas x 396 días
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_FactTipoCambio' ORDER BY IdEjecucion DESC;
*/
