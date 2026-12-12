-- =============================================================================
-- sql/03_silver/01_usp_Silver_Moneda.sql
-- Responsable : Fabian
-- Tarea       : F6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Moneda.
-- Depende de  : 00_ddl_silver.sql; Bronze Moneda
-- Reglas      : V01, V04
-- Marca agua  : SILVER_Moneda  (ctl.ControlCarga)
-- Esperado    : 4 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE silver.usp_Silver_Moneda  (plantilla 5.2).
-- TODO: Procesar solo bronze con BronzeId > UltimoValor; validar; no se guarda detalle de rechazados (Rechazados = Extraídos - Cargados).
GO
