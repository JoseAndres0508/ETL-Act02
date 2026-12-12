-- =============================================================================
-- sql/02_bronze/07_usp_Bronze_TipoCambio.sql
-- Responsable : Fabian
-- Tarea       : F4  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.TipoCambio desde fuentes\02_TipoCambio.csv (ruta desde ctl.Parametro 'RutaFuentes', SQL dinámico).
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql
-- Marca agua  : — (hash, sin marca)  (ctl.ControlCarga)
-- Esperado    : 730 filas en la carga inicial
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE bronze.usp_Bronze_TipoCambio  (plantilla 5.2).
-- TODO: Técnica incremental: BULK INSERT del CSV (FIELDTERMINATOR=';', CODEPAGE='65001', FIRSTROW=2) a tabla temporal; luego hash por (FechaTipoCambio, CodigoMoneda).
-- TODO: Segunda corrida sin cambios en la fuente: 0 filas.
GO
