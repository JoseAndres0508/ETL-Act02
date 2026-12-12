-- =============================================================================
-- sql/05_orquestacion/04_usp_EjecutarTodo.sql
-- Responsable : Josito
-- Tarea       : J7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Orquestador etl.usp_EjecutarTodo.
-- Depende de  : procedimientos de las capas correspondientes
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE etl.usp_EjecutarTodo.
-- TODO: EXEC Bronze -> Silver -> Gold; si un paso falla se detiene y queda FALLIDO en aud.EjecucionETL.
GO
