-- =============================================================================
-- sql/04_gold/07_usp_Gold_DimSaldoCuenta.sql
-- Responsable : Josito (reasignado de Sebastián)
-- Tarea       : S5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimSaldoCuenta de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.SaldoInicial; DimCuenta; DimMoneda
-- Marca agua  : GOLD_DimSaldoCuenta = último IdEjecucion de silver.SaldoInicial procesado (ctl.ControlCarga)
-- Esperado    : 296 filas; 2ª corrida: 0
-- Nota        : SCD tipo 1 con MERGE (mismo patrón que gold.usp_Gold_DimCuenta).
--               Si falta la cuenta o la moneda en Gold, se aborta sin mover la marca
--               (no se pierden filas). gold.usp_Gold_FactSaldoCuenta toma de aquí el
--               saldo de arranque de cada cuenta.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimSaldoCuenta
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimSaldoCuenta', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_DimSaldoCuenta');
        IF @Desde IS NULL THROW 50050, N'Falta la marca de agua GOLD_DimSaldoCuenta en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.SaldoInicial WHERE IdEjecucion > @Desde);
        SELECT @Extraidos = COUNT(*) FROM silver.SaldoInicial WHERE IdEjecucion > @Desde AND IdEjecucion <= @Hasta;

        SELECT s.IdSaldoInicial, c.CuentaKey, m.MonedaKey, s.FechaSaldoInicial, s.SaldoInicial
          INTO #Origen
          FROM silver.SaldoInicial AS s
          JOIN gold.DimCuenta AS c ON c.IdCuenta = s.IdCuenta
          JOIN gold.DimMoneda AS m ON m.IdMoneda = s.IdMoneda
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;

        -- Si falta una dimensión no se avanza la marca: se aborta para no perder filas.
        IF @@ROWCOUNT <> @Extraidos
            THROW 50051, N'Faltan dimensiones relacionadas (gold.DimCuenta o gold.DimMoneda): cárguelas antes que gold.usp_Gold_DimSaldoCuenta.', 1;

        MERGE gold.DimSaldoCuenta AS d
        USING #Origen AS o
           ON d.IdSaldoInicial = o.IdSaldoInicial
        WHEN MATCHED AND EXISTS (SELECT o.CuentaKey, o.MonedaKey, o.FechaSaldoInicial, o.SaldoInicial
                                 EXCEPT
                                 SELECT d.CuentaKey, d.MonedaKey, d.FechaSaldoInicial, d.SaldoInicial) THEN
            UPDATE SET d.CuentaKey = o.CuentaKey, d.MonedaKey = o.MonedaKey,
                       d.FechaSaldoInicial = o.FechaSaldoInicial, d.SaldoInicial = o.SaldoInicial,
                       d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (IdSaldoInicial, CuentaKey, MonedaKey, FechaSaldoInicial, SaldoInicial, IdEjecucion)
            VALUES (o.IdSaldoInicial, o.CuentaKey, o.MonedaKey, o.FechaSaldoInicial, o.SaldoInicial, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_DimSaldoCuenta';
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

/* Prueba rápida (ejecutar por separado; antes: silver.usp_Silver_SaldoInicial, gold.usp_Gold_DimCuenta):
   EXEC gold.usp_Gold_DimSaldoCuenta;   -- 1ª vez: 296 extraídas / 296 cargadas
   EXEC gold.usp_Gold_DimSaldoCuenta;   -- 2ª vez: 0 / 0
   SELECT COUNT(*) AS Filas FROM gold.DimSaldoCuenta;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'gold.usp_Gold_DimSaldoCuenta' ORDER BY IdEjecucion DESC;
*/
