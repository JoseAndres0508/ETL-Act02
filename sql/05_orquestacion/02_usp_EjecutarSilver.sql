-- =============================================================================
-- sql/05_orquestacion/02_usp_EjecutarSilver.sql
-- Responsable : Josito
-- Tarea       : J7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Orquestador etl.usp_EjecutarSilver.
-- Depende de  : procedimientos de las capas correspondientes
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE etl.usp_EjecutarSilver.
-- TODO: Silver en orden: Moneda, TipoTransaccion, Sucursal, TipoCambioDiario, Cliente, Cuenta, SaldoInicial, Transaccion.
GO
