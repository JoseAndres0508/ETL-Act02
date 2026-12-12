-- =============================================================================
-- sql/04_gold/07_usp_Gold_DimSaldoCuenta.sql
-- Responsable : Sebastián
-- Tarea       : S5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimSaldoCuenta de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.SaldoInicial; DimCuenta
-- Marca agua  : GOLD_DimSaldoCuenta  (ctl.ControlCarga)
-- Esperado    : 296 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_DimSaldoCuenta  (plantilla 5.2).
-- TODO: Técnica: SCD1 con MERGE; resuelve CuentaKey, MonedaKey.
GO
