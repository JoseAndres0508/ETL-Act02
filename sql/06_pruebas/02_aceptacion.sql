-- =============================================================================
-- sql/06_pruebas/02_aceptacion.sql
-- Responsable : Sebastián
-- Tarea       : S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Pruebas de aceptación de la carga inicial.
-- Depende de  : —
-- Nota        : Solo lectura.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: Conteos por capa (sección 9.1 de REPARTO_TRABAJO.md): bronze, silver, gold.
-- TODO: Auditoría: SELECT de aud.EjecucionETL.
-- TODO: Descartes esperados en transacciones: V01=1, V02=2, V03=1, V04=1, V06=67, V07=1, V08=1, V09=1, V11=2 (77).
GO
