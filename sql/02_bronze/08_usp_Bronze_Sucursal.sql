-- =============================================================================
-- sql/02_bronze/08_usp_Bronze_Sucursal.sql
-- Responsable : Fabian
-- Tarea       : F5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Sucursal desde fuentes\03_Sucursales.xlsx.
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql
-- Marca agua  : — (hash, sin marca)  (ctl.ControlCarga)
-- Esperado    : 10 filas en la carga inicial
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Sucursal  (plantilla 5.2).
-- TODO: Técnica incremental: OPENROWSET ACE sobre [Sucursales$] a tabla temporal; luego hash por CodigoSucursal. Plan B: INSERT ... VALUES.
-- TODO: Segunda corrida sin cambios en la fuente: 0 filas.
GO
