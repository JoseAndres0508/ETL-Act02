-- =============================================================================
-- sql/04_gold/10_usp_Gold_FactSaldoCuenta.sql
-- Responsable : Sebastián
-- Tarea       : S6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.FactSaldoCuenta de forma incremental.
-- Depende de  : 00_ddl_gold.sql; FactTransaccion; DimSaldoCuenta; FactTipoCambio
-- Marca agua  : GOLD_FactSaldoCuenta  (ctl.ControlCarga)
-- Esperado    : 3 848 (296 cuentas x 13 meses) filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_FactSaldoCuenta  (plantilla 5.2).
-- TODO: Técnica: INCREMENTAL: cuentas con movimientos nuevos (Estado='A') o meses nuevos; borrar y recalcular desde el primer mes afectado; apertura = saldo final mes anterior; CRC con TC del último día del mes.
GO
