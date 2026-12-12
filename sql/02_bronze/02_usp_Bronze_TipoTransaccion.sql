-- =============================================================================
-- sql/02_bronze/02_usp_Bronze_TipoTransaccion.sql
-- Responsable : Fabian
-- Tarea       : F2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.TipoTransaccion desde BFN_Operacional.dbo.TipoTransaccion.
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql
-- Marca agua  : — (hash, sin marca)  (ctl.ControlCarga)
-- Esperado    : 5 filas en la carga inicial
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE bronze.usp_Bronze_TipoTransaccion  (plantilla 5.2).
-- TODO: Técnica incremental: hash.
-- TODO: Segunda corrida sin cambios en la fuente: 0 filas.
GO
