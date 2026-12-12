-- =============================================================================
-- sql/06_pruebas/04_incremental.sql
-- Responsable : Sebastián
-- Tarea       : S8  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Prueba de carga incremental.
-- Depende de  : —
-- Nota        : INSERTA datos: dejar comentado y ejecutar solo en la prueba.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Operacional;
GO

-- TODO: (Comentado) Insertar 3 transacciones nuevas en dbo.Transaccion (2 transferencias y 1 depósito) como en 06_pruebas.sql del repo ETLs.
-- TODO: Esperado: Bronze +3, Silver +3, FactTransaccion +5, FactSaldoCuenta recalculado solo para las cuentas involucradas.
-- TODO: Cambiar teléfono de un cliente: solo 1 fila nueva en bronze.Cliente y 1 actualizada en gold.DimCliente.
-- TODO: Agregar fila al CSV: entra solo esa en bronze.TipoCambio.
GO
