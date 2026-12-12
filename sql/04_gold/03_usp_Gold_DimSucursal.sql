-- =============================================================================
-- sql/04_gold/03_usp_Gold_DimSucursal.sql
-- Responsable : Fabian
-- Tarea       : F8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimSucursal de forma incremental (SCD1) desde silver.Sucursal.
-- Depende de  : 00_ddl_gold.sql; silver.Sucursal; 03_ctl_semilla.sql
-- Marca agua  : GOLD_DimSucursal = último IdEjecucion de silver.Sucursal ya procesado (ctl.ControlCarga)
-- Esperado    : 10 filas
-- Nota        : Solo se leen filas de Silver con IdEjecucion > marca de agua (Silver estampa su IdEjecucion
--               en las filas que inserta o cambia). MERGE tipo 1: se actualiza solo si algún atributo cambió.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimSucursal
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimSucursal', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_DimSucursal');
        IF @Desde IS NULL
            THROW 50020, N'Falta la marca de agua GOLD_DimSucursal en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.Sucursal WHERE IdEjecucion > @Desde);

        SELECT s.CodigoSucursal, s.IdSucursal, s.Nombre, s.Provincia, s.Canton, s.Estado
          INTO #Origen
          FROM silver.Sucursal AS s
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;
        SET @Extraidos = @@ROWCOUNT;

        MERGE gold.DimSucursal AS d
        USING #Origen AS o
           ON d.CodigoSucursal = o.CodigoSucursal
        WHEN MATCHED AND EXISTS (SELECT o.IdSucursal, o.Nombre, o.Provincia, o.Canton, o.Estado
                                 EXCEPT
                                 SELECT d.IdSucursal, d.Nombre, d.Provincia, d.Canton, d.Estado) THEN
            UPDATE SET d.IdSucursal = o.IdSucursal, d.Nombre = o.Nombre, d.Provincia = o.Provincia, d.Canton = o.Canton, d.Estado = o.Estado,
                       d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (CodigoSucursal, IdSucursal, Nombre, Provincia, Canton, Estado, IdEjecucion)
            VALUES (o.CodigoSucursal, o.IdSucursal, o.Nombre, o.Provincia, o.Canton, o.Estado, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_DimSucursal';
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

/* Prueba rápida (ejecutar por separado; antes: silver.usp_Silver_Sucursal):
   EXEC gold.usp_Gold_DimSucursal;    -- 1ª vez: 10 extraídas / 10 cargadas
   EXEC gold.usp_Gold_DimSucursal;    -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT COUNT(*) AS Filas FROM gold.DimSucursal;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_DimSucursal' ORDER BY IdEjecucion DESC;
*/
