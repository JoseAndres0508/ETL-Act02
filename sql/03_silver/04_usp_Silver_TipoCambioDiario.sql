-- =============================================================================
-- sql/03_silver/04_usp_Silver_TipoCambioDiario.sql
-- Responsable : Fabian
-- Tarea       : F7  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.TipoCambioDiario.
-- Depende de  : 00_ddl_silver.sql; Silver Moneda; Bronze TipoCambio
-- Reglas      : V01, V02, V03, V10, V15 + completar calendario (CRC=1; USD/EUR sin tasa toman la del día anterior más cercano, o la siguiente)
-- Marca agua  : SILVER_TipoCambioDiario (MERGE sobre tabla pequeña)  (ctl.ControlCarga)
-- Esperado    : 1 188 (396 días x 3 monedas: 2025-01-01 a 2026-01-31) filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE silver.usp_Silver_TipoCambioDiario  (plantilla 5.2).
-- TODO: Procesar solo bronze con BronzeId > UltimoValor; validar; no se guarda detalle de rechazados (Rechazados = Extraídos - Cargados).
GO
