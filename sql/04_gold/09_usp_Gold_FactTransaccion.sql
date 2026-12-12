-- =============================================================================
-- sql/04_gold/09_usp_Gold_FactTransaccion.sql
-- Responsable : Josito
-- Tarea       : J6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.FactTransaccion de forma incremental.
-- Depende de  : 00_ddl_gold.sql; silver.Transaccion; todas las Dim; FactTipoCambio
-- Marca agua  : GOLD_FactTransaccion (SilverTransaccionId)  (ctl.ControlCarga)
-- Esperado    : 5 918 (4 922 ORIGEN + 996 DESTINO) filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE gold.usp_Gold_FactTransaccion  (plantilla 5.2).
-- TODO: Técnica: ORIGEN siempre; DESTINO si RequiereDestino; MontoCRC = ROUND(Monto*TC del día,2); MontoConSigno por naturaleza C/D; guardia NOT EXISTS + UQ.
GO
