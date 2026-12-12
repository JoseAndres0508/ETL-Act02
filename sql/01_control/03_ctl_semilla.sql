-- =============================================================================
-- sql/01_control/03_ctl_semilla.sql
-- Responsable : Josito
-- Tarea       : J3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Sembrar marcas de agua y parámetros.
-- Depende de  : 01_ctl_aud_tablas.sql
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: Una fila por proceso incremental en ctl.ControlCarga con UltimoValor = 0 (IF NOT EXISTS).
-- TODO: BRONZE_Transaccion, SILVER_Cliente, SILVER_Cuenta, SILVER_SaldoInicial, SILVER_Transaccion, GOLD_DimMoneda, GOLD_DimSucursal, GOLD_DimTipoTransaccion, GOLD_DimCliente, GOLD_DimCuenta, GOLD_DimSaldoCuenta, GOLD_FactTipoCambio, GOLD_FactTransaccion, GOLD_FactSaldoCuenta, etc.
-- TODO: Sembrar ctl.Parametro('RutaFuentes').
GO
