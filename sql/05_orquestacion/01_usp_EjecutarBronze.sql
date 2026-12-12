-- =============================================================================
-- sql/05_orquestacion/01_usp_EjecutarBronze.sql
-- Responsable : Josito
-- Tarea       : J7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Orquestador etl.usp_EjecutarBronze.
-- Depende de  : procedimientos de las capas correspondientes
-- Orden       : Moneda, TipoTransaccion, Cliente, Cuenta, SaldoInicial, Transaccion, TipoCambio, Sucursal.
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

CREATE OR ALTER PROCEDURE etl.usp_EjecutarBronze
    @ModoSucursal NVARCHAR(10) = N'EXCEL'   -- EXCEL | VALORES (plan B de bronze.usp_Bronze_Sucursal)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT;
    EXEC aud.usp_IniciarEjecucion N'ETL', N'etl.usp_EjecutarBronze', @IdEjecucion OUTPUT;
    BEGIN TRY
        EXEC bronze.usp_Bronze_Moneda;
        EXEC bronze.usp_Bronze_TipoTransaccion;
        EXEC bronze.usp_Bronze_Cliente;
        EXEC bronze.usp_Bronze_Cuenta;
        EXEC bronze.usp_Bronze_SaldoInicial;
        EXEC bronze.usp_Bronze_Transaccion;
        EXEC bronze.usp_Bronze_TipoCambio;
        EXEC bronze.usp_Bronze_Sucursal @Modo = @ModoSucursal;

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
   EXEC etl.usp_EjecutarBronze;                            -- Sucursal desde el Excel
   EXEC etl.usp_EjecutarBronze @ModoSucursal = N'VALORES'; -- sin proveedor ACE (plan B)
*/
