-- =============================================================================
-- sql/04_gold/08_usp_Gold_FactTipoCambio.sql
-- Responsable : Fabian
-- Tarea       : F9  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.FactTipoCambio de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.TipoCambioDiario; DimFecha; DimMoneda
-- Marca agua  : GOLD_FactTipoCambio  (ctl.ControlCarga)
-- Esperado    : 1 188 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_FactTipoCambio  (plantilla 5.2).
-- TODO: Técnica: INSERT/MERGE desde silver.TipoCambioDiario; FechaKey = AAAAMMDD; EsTasaCompletada.
GO
