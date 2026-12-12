-- =============================================================================
-- sql/06_pruebas/03_reejecucion.sql
-- Responsable : Sebastián
-- Tarea       : S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Probar que re-ejecutar no duplica.
-- Depende de  : —
-- Nota        : Solo lectura.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: Consultas de duplicados (deben dar 0 filas): FactTransaccion, DimCliente, DimCuenta, FactSaldoCuenta, bronze.Transaccion por BronzeId/IdTransaccion.
-- TODO: Comparar conteos antes/después de la 2ª ejecución de etl.usp_EjecutarTodo.
GO
