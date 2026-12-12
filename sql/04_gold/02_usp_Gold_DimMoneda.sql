-- =============================================================================
-- sql/04_gold/02_usp_Gold_DimMoneda.sql
-- Responsable : Fabian
-- Tarea       : F8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimMoneda de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.Moneda
-- Marca agua  : GOLD_DimMoneda (silver IdEjecucion)  (ctl.ControlCarga)
-- Esperado    : 4 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_DimMoneda  (plantilla 5.2).
-- TODO: Técnica: SCD1 con MERGE.
GO
