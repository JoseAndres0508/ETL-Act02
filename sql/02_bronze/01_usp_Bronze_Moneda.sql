-- =============================================================================
-- sql/02_bronze/01_usp_Bronze_Moneda.sql
-- Responsable : Fabian
-- Tarea       : F2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Moneda desde BFN_Operacional.dbo.Moneda.
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql
-- Marca agua  : — (hash, sin marca)  (ctl.ControlCarga)
-- Esperado    : 4 filas en la carga inicial
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Moneda  (plantilla 5.2).
-- TODO: Técnica incremental: hash: inserta versión solo si la clave no existe o HashFila cambió.
-- TODO: Segunda corrida sin cambios en la fuente: 0 filas.
GO
