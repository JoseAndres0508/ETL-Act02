-- =============================================================================
-- sql/03_silver/00_ddl_silver.sql
-- Responsable : Sebastián
-- Tarea       : S1  (ver REPARTO_TRABAJO.md)
-- Objetivo    : DDL de las 8 tablas Silver.
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: 8 tablas: Moneda, TipoTransaccion, Sucursal, TipoCambioDiario, Cliente, Cuenta, SaldoInicial, Transaccion.
-- TODO: Todas con IdEjecucion y FechaActualizacion; llaves de negocio con UQ.
-- TODO: silver.Transaccion: SilverTransaccionId BIGINT IDENTITY (marca de agua hacia Gold), FechaTransaccion DATETIME2(0) ya convertida.
GO
