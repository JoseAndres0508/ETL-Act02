-- =============================================================================
-- sql/01_control/02_aud_procedimientos.sql
-- Responsable : Josito
-- Tarea       : J3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Procedimientos de auditoría usados por todas las cargas.
-- Depende de  : 01_ctl_aud_tablas.sql
-- Nota        : Proceso ∈ {BRONZE, SILVER, GOLD}; Paquete = nombre del procedimiento.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: aud.usp_IniciarEjecucion @Proceso, @Paquete, @IdEjecucion OUTPUT.
-- TODO: aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Rechazados, @Estado, @Mensaje.
GO
