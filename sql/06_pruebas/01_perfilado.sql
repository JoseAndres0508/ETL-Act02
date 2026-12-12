-- =============================================================================
-- sql/06_pruebas/01_perfilado.sql
-- Responsable : Fabian
-- Tarea       : F10  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Perfilado de calidad de datos de BFN_Operacional.
-- Depende de  : —
-- Nota        : Solo lectura.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Operacional;
GO

-- TODO: Adaptar sql/05_perfilado.sql del repo ETLs (11 consultas de calidad sobre la base operacional).
-- TODO: Resultados esperados en docs: hallazgos_calidad (cuentas inexistentes, montos <= 0, referencias duplicadas, fechas fuera de rango, etc.).
GO
