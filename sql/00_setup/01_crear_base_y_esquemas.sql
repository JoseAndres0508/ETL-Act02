-- =============================================================================
-- sql/00_setup/01_crear_base_y_esquemas.sql
-- Responsable : Josito
-- Tarea       : J2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Crear BFN_Medallion y sus 6 esquemas.
-- Depende de  : 00_restaurar_operacional.sql
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE master;
GO

-- TODO: CREATE DATABASE BFN_Medallion si no existe.
-- TODO: Crear esquemas: bronze, silver, gold, ctl, aud, etl (IF SCHEMA_ID(...) IS NULL).
GO
