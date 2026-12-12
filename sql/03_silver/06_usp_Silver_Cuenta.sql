-- =============================================================================
-- sql/03_silver/06_usp_Silver_Cuenta.sql
-- Responsable : Sebastián
-- Tarea       : S3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Cuenta.
-- Depende de  : 00_ddl_silver.sql; Silver Cliente, Sucursal, Moneda
-- Reglas      : V01, V04, V14, V09, V10
-- Marca agua  : SILVER_Cuenta  (ctl.ControlCarga)
-- Esperado    : 296 filas
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: CREATE OR ALTER PROCEDURE silver.usp_Silver_Cuenta  (plantilla 5.2).
-- TODO: Procesar solo bronze con BronzeId > UltimoValor; validar; no se guarda detalle de rechazados (Rechazados = Extraídos - Cargados).
GO
