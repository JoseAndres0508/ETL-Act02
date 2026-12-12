-- =============================================================================
-- sql/00_setup/00_restaurar_operacional.sql
-- Responsable : Josito
-- Tarea       : J2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Restaurar la base operacional fuente.
-- Depende de  : —
-- Nota        : Basado en sql/00a_restaurar_operacional.sql del proyecto SSIS (repo ETLs).
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE master;
GO

-- TODO: Restaurar BFN_Operacional desde fuentes\BFN_Operacional.bak (RESTORE FILELISTONLY + MOVE + REPLACE).
-- TODO: La ruta del .bak se declara en una variable al inicio del script (cada integrante ajusta la suya).
GO
