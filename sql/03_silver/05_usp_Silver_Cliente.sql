-- =============================================================================
-- sql/03_silver/05_usp_Silver_Cliente.sql
-- Responsable : Sebastián
-- Tarea       : S2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Cliente.
-- Depende de  : 00_ddl_silver.sql; Bronze Cliente
-- Reglas      : V01, V04, V13
-- Marca agua  : SILVER_Cliente  (ctl.ControlCarga)
-- Esperado    : 198 (los clientes 5 y 15 no entran) filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE silver.usp_Silver_Cliente  (plantilla 5.2).
-- TODO: Procesar solo bronze con BronzeId > UltimoValor; validar; no se guarda detalle de rechazados (Rechazados = Extraídos - Cargados).
GO
