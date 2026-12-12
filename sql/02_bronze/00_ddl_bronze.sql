-- =============================================================================
-- sql/02_bronze/00_ddl_bronze.sql
-- Responsable : Fabian
-- Tarea       : F1  (ver REPARTO_TRABAJO.md)
-- Objetivo    : DDL de las 8 tablas Bronze.
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: 8 tablas: Cliente, Cuenta, Moneda, TipoTransaccion, SaldoInicial, Transaccion, TipoCambio, Sucursal.
-- TODO: Cada una: BronzeId BIGINT IDENTITY PK + columnas de la fuente sin transformar + HashFila BINARY(32) + IdEjecucion INT + FechaCarga DATETIME2(0).
-- TODO: bronze.Transaccion.FechaTransaccion es NVARCHAR(30) (texto crudo). bronze.TipoCambio lleva ArchivoOrigen.
GO
