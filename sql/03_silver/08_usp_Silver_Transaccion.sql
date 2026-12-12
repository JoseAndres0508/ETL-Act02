-- =============================================================================
-- sql/03_silver/08_usp_Silver_Transaccion.sql
-- Responsable : Josito
-- Tarea       : J5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Transaccion.
-- Depende de  : 00_ddl_silver.sql; Todas las Silver anteriores; Bronze Transaccion
-- Reglas      : V01 a V11 (orden: V01, V02, V03, V04, V05, V06, V07, V08, V09, V10, V11); fecha con COALESCE(TRY_CONVERT(...,120), TRY_CONVERT(...,103)); dedupe por referencia e IdTransaccion dentro del lote y contra lo ya cargado
-- Marca agua  : SILVER_Transaccion (por BronzeId)  (ctl.ControlCarga)
-- Esperado    : 4 922 válidas de 4 999 extraídas (77 descartadas) filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE silver.usp_Silver_Transaccion  (plantilla 5.2).
-- TODO: Procesar solo bronze con BronzeId > UltimoValor; validar; no se guarda detalle de rechazados (Rechazados = Extraídos - Cargados).
GO
