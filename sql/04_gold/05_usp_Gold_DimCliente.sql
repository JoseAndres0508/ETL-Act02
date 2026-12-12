-- =============================================================================
-- sql/04_gold/05_usp_Gold_DimCliente.sql
-- Responsable : Sebastián
-- Tarea       : S5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimCliente de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.Cliente
-- Marca agua  : GOLD_DimCliente  (ctl.ControlCarga)
-- Esperado    : 198 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_DimCliente  (plantilla 5.2).
-- TODO: Técnica: SCD1 con MERGE.
GO
