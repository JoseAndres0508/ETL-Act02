-- =============================================================================
-- sql/00_setup/99_reiniciar.sql
-- Responsable : Josito
-- Tarea       : J2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Borrar BFN_Medallion para probar desde cero.
-- Depende de  : —
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE master;
GO

-- TODO: ALTER DATABASE BFN_Medallion SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE.
-- TODO: No toca BFN_Operacional.
-- TODO: Después se vuelve a correr desde 01_crear_base_y_esquemas.sql.
GO
