-- =============================================================================
-- sql/04_gold/04_usp_Gold_DimTipoTransaccion.sql
-- Responsable : Fabian
-- Tarea       : F8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimTipoTransaccion de forma incremental (SCD1) desde silver.TipoTransaccion.
-- Depende de  : 00_ddl_gold.sql; silver.TipoTransaccion; 03_ctl_semilla.sql
-- Marca agua  : GOLD_DimTipoTransaccion = último IdEjecucion de silver.TipoTransaccion ya procesado (ctl.ControlCarga)
-- Esperado    : 5 filas
-- Nota        : Solo se leen filas de Silver con IdEjecucion > marca de agua (Silver estampa su IdEjecucion
--               en las filas que inserta o cambia). MERGE tipo 1: se actualiza solo si algún atributo cambió.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimTipoTransaccion
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimTipoTransaccion', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_DimTipoTransaccion');
        IF @Desde IS NULL
            THROW 50020, N'Falta la marca de agua GOLD_DimTipoTransaccion en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.TipoTransaccion WHERE IdEjecucion > @Desde);

        SELECT s.IdTipoTransaccion, s.Codigo, s.Nombre, s.RequiereDestino, s.NaturalezaOrigen, s.NaturalezaDestino
          INTO #Origen
          FROM silver.TipoTransaccion AS s
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;
        SET @Extraidos = @@ROWCOUNT;

        MERGE gold.DimTipoTransaccion AS d
        USING #Origen AS o
           ON d.IdTipoTransaccion = o.IdTipoTransaccion
        WHEN MATCHED AND EXISTS (SELECT o.Codigo, o.Nombre, o.RequiereDestino, o.NaturalezaOrigen, o.NaturalezaDestino
                                 EXCEPT
                                 SELECT d.Codigo, d.Nombre, d.RequiereDestino, d.NaturalezaOrigen, d.NaturalezaDestino) THEN
            UPDATE SET d.Codigo = o.Codigo, d.Nombre = o.Nombre, d.RequiereDestino = o.RequiereDestino, d.NaturalezaOrigen = o.NaturalezaOrigen, d.NaturalezaDestino = o.NaturalezaDestino,
                       d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (IdTipoTransaccion, Codigo, Nombre, RequiereDestino, NaturalezaOrigen, NaturalezaDestino, IdEjecucion)
            VALUES (o.IdTipoTransaccion, o.Codigo, o.Nombre, o.RequiereDestino, o.NaturalezaOrigen, o.NaturalezaDestino, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_DimTipoTransaccion';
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

/* Prueba rápida (ejecutar por separado; antes: silver.usp_Silver_TipoTransaccion):
   EXEC gold.usp_Gold_DimTipoTransaccion;    -- 1ª vez: 5 extraídas / 5 cargadas
   EXEC gold.usp_Gold_DimTipoTransaccion;    -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT COUNT(*) AS Filas FROM gold.DimTipoTransaccion;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_DimTipoTransaccion' ORDER BY IdEjecucion DESC;
*/
