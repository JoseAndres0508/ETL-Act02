-- =============================================================================
-- sql/04_gold/03_usp_Gold_DimSucursal.sql
-- Responsable : Fabian
-- Tarea       : F8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimSucursal de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.Sucursal
-- Marca agua  : GOLD_DimSucursal  (ctl.ControlCarga)
-- Esperado    : 10 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_DimSucursal  (plantilla 5.2).
-- TODO: Técnica: SCD1 con MERGE.
GO
