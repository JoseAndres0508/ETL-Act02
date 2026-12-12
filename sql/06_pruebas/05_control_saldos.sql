-- =============================================================================
-- sql/06_pruebas/05_control_saldos.sql
-- Responsable : Sebastián
-- Tarea       : S6/S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Oráculo de control para FactSaldoCuenta incremental.
-- Depende de  : —
-- Nota        : Solo lectura.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: Recalcular saldos completos (consulta de control, nunca en el flujo normal) y compararlos con gold.FactSaldoCuenta.
-- TODO: Esperado: 0 diferencias.
GO
