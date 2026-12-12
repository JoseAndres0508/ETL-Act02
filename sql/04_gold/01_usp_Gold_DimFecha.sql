-- =============================================================================
-- sql/04_gold/01_usp_Gold_DimFecha.sql
-- Responsable : Josito
-- Tarea       : J4  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimFecha de forma incremental.
-- Depende de  : 00_ddl_gold.sql; Silver no aplica
-- Marca agua  : — (se llena una vez, IF NOT EXISTS)  (ctl.ControlCarga)
-- Esperado    : 1 096 filas (2024-01-01 a 2026-12-31, SET LANGUAGE Spanish) filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_DimFecha  (plantilla 5.2).
-- TODO: Técnica: —.
GO
