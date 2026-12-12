-- =============================================================================
-- sql/04_gold/00_ddl_gold.sql
-- Responsable : Sebastián
-- Tarea       : S1  (ver REPARTO_TRABAJO.md)
-- Objetivo    : DDL del modelo estrella (10 tablas).
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: Adaptar sql/03_dw.sql del repo ETLs: esquema dw -> gold, sin llenar DimFecha aquí.
-- TODO: Dimensiones: DimFecha, DimMoneda, DimSucursal, DimTipoTransaccion, DimCliente, DimCuenta, DimSaldoCuenta.
-- TODO: Hechos: FactTipoCambio, FactTransaccion (UQ IdTransaccion+TipoMovimiento), FactSaldoCuenta (UQ CuentaKey+AnioMes).
-- TODO: Agregar IdEjecucion donde falte.
GO
