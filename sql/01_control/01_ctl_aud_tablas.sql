-- =============================================================================
-- sql/01_control/01_ctl_aud_tablas.sql
-- Responsable : Josito
-- Tarea       : J3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Tablas de control (marcas de agua, parámetros) y auditoría.
-- Depende de  : 01_crear_base_y_esquemas.sql
-- Nota        : NO se crea aud.RegistroRechazado (fuera de alcance).
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

-- TODO: ctl.ControlCarga (Proceso NVARCHAR(50) PK, TablaDestino, UltimoValor BIGINT, FechaUltimaCarga, IdEjecucion).
-- TODO: ctl.Parametro (Nombre NVARCHAR(50) PK, Valor NVARCHAR(400)); sembrar RutaFuentes.
-- TODO: aud.EjecucionETL (IdEjecucion, Proceso, Paquete, FechaInicio, FechaFin, RegistrosExtraidos, RegistrosCargados, RegistrosRechazados, Estado, MensajeError).
GO
