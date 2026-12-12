-- =============================================================================
-- sql/05_orquestacion/03_usp_EjecutarGold.sql
-- Responsable : Josito
-- Tarea       : J7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Orquestador etl.usp_EjecutarGold.
-- Depende de  : procedimientos de las capas correspondientes
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE etl.usp_EjecutarGold.
-- TODO: Gold en orden: DimFecha, DimMoneda, DimSucursal, DimTipoTransaccion, DimCliente, DimCuenta, DimSaldoCuenta, FactTipoCambio, FactTransaccion, FactSaldoCuenta.
GO
