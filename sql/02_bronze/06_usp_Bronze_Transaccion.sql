-- =============================================================================
-- sql/02_bronze/06_usp_Bronze_Transaccion.sql
-- Responsable : Fabian
-- Tarea       : F3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Transaccion desde BFN_Operacional.dbo.Transaccion.
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql
-- Marca agua  : BRONZE_Transaccion  (ctl.ControlCarga)
-- Esperado    : 4 999 (el registro 111 sin IdTransaccion no se extrae) filas en la carga inicial
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Transaccion  (plantilla 5.2).
-- TODO: Técnica incremental: marca de agua: IdTransaccion > UltimoValor.
-- TODO: Segunda corrida sin cambios en la fuente: 0 filas.
GO
