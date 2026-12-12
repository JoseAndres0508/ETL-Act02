-- =============================================================================
-- sql/03_silver/07_usp_Silver_SaldoInicial.sql
-- Responsable : Sebastián
-- Tarea       : S4  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.SaldoInicial.
-- Depende de  : 00_ddl_silver.sql; Silver Cuenta, Moneda
-- Reglas      : V01, V02, V03, V06, V10
-- Marca agua  : SILVER_SaldoInicial  (ctl.ControlCarga)
-- Esperado    : 296 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE silver.usp_Silver_SaldoInicial  (plantilla 5.2).
-- TODO: Procesar solo bronze con BronzeId > UltimoValor; validar; no se guarda detalle de rechazados (Rechazados = Extraídos - Cargados).
GO
