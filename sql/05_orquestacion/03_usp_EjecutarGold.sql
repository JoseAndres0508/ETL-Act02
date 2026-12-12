-- =============================================================================
-- sql/05_orquestacion/03_usp_EjecutarGold.sql
-- Responsable : Josito
-- Tarea       : J7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Orquestador etl.usp_EjecutarGold.
-- Depende de  : procedimientos de las capas correspondientes
-- Orden       : DimFecha, DimMoneda, DimSucursal, DimTipoTransaccion, DimCliente, DimCuenta,
--               DimSaldoCuenta, FactTipoCambio, FactTransaccion, FactSaldoCuenta.
-- Nota        : Ejecuta los pasos en orden. Cada paso deja su propia fila en
--               aud.EjecucionETL; el orquestador deja otra (Proceso = 'ETL').
--               Si un paso falla, el orquestador se detiene, queda FALLIDO y
--               relanza el error (los pasos ya terminados quedan confirmados).
--               Se puede crear aunque algún procedimiento todavía no exista
--               (SQL Server solo muestra un aviso); fallará al ejecutarse.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE etl.usp_EjecutarGold
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT;
    EXEC aud.usp_IniciarEjecucion N'ETL', N'etl.usp_EjecutarGold', @IdEjecucion OUTPUT;
    BEGIN TRY
        EXEC gold.usp_Gold_DimFecha;
        EXEC gold.usp_Gold_DimMoneda;
        EXEC gold.usp_Gold_DimSucursal;
        EXEC gold.usp_Gold_DimTipoTransaccion;
        EXEC gold.usp_Gold_DimCliente;
        EXEC gold.usp_Gold_DimCuenta;
        EXEC gold.usp_Gold_DimSaldoCuenta;
        EXEC gold.usp_Gold_FactTipoCambio;
        EXEC gold.usp_Gold_FactTransaccion;
        EXEC gold.usp_Gold_FactSaldoCuenta;

        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, 0, 0, 0, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, 0, 0, 0, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO

/* Uso:
   EXEC etl.usp_EjecutarGold;
*/
