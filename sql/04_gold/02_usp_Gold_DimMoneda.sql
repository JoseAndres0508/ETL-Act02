-- =============================================================================
-- sql/04_gold/02_usp_Gold_DimMoneda.sql
-- Responsable : Fabian
-- Tarea       : F8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimMoneda de forma incremental (SCD1) desde silver.Moneda.
-- Depende de  : 00_ddl_gold.sql; silver.Moneda; 03_ctl_semilla.sql
-- Marca agua  : GOLD_DimMoneda = último IdEjecucion de silver.Moneda ya procesado (ctl.ControlCarga)
-- Esperado    : 4 filas
-- Nota        : Solo se leen filas de Silver con IdEjecucion > marca de agua (Silver estampa su IdEjecucion
--               en las filas que inserta o cambia). MERGE tipo 1: se actualiza solo si algún atributo cambió.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimMoneda
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimMoneda', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_DimMoneda');
        IF @Desde IS NULL
            THROW 50020, N'Falta la marca de agua GOLD_DimMoneda en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.Moneda WHERE IdEjecucion > @Desde);

        SELECT s.IdMoneda, s.CodigoISO, s.Nombre, s.EsBase
          INTO #Origen
          FROM silver.Moneda AS s
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;
        SET @Extraidos = @@ROWCOUNT;

        MERGE gold.DimMoneda AS d
        USING #Origen AS o
           ON d.IdMoneda = o.IdMoneda
        WHEN MATCHED AND EXISTS (SELECT o.CodigoISO, o.Nombre, o.EsBase
                                 EXCEPT
                                 SELECT d.CodigoISO, d.Nombre, d.EsBase) THEN
            UPDATE SET d.CodigoISO = o.CodigoISO, d.Nombre = o.Nombre, d.EsBase = o.EsBase,
                       d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (IdMoneda, CodigoISO, Nombre, EsBase, IdEjecucion)
            VALUES (o.IdMoneda, o.CodigoISO, o.Nombre, o.EsBase, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_DimMoneda';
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

/* Prueba rápida (ejecutar por separado; antes: silver.usp_Silver_Moneda):
   EXEC gold.usp_Gold_DimMoneda;    -- 1ª vez: 4 extraídas / 4 cargadas
   EXEC gold.usp_Gold_DimMoneda;    -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT COUNT(*) AS Filas FROM gold.DimMoneda;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_DimMoneda' ORDER BY IdEjecucion DESC;
*/
