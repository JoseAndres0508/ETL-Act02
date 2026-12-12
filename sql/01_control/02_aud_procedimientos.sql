-- =============================================================================
-- sql/01_control/02_aud_procedimientos.sql
-- Responsable : Josito
-- Tarea       : J3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Procedimientos de auditoría usados por todas las cargas.
-- Depende de  : 01_ctl_aud_tablas.sql
-- Nota        : Proceso ∈ {BRONZE, SILVER, GOLD}; Paquete = nombre del procedimiento.
--               Basado en 01_auditoria.sql del proyecto SSIS. Cambio: FinalizarEjecucion
--               recibe @Rechazados (ya no existe aud.RegistroRechazado para contarlos).
--               Firma usada por la plantilla 5.2:
--                 EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados,
--                                                 @Rechazados, @Estado, @Mensaje;
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE aud.usp_IniciarEjecucion
    @Proceso     NVARCHAR(20),
    @Paquete     NVARCHAR(128),
    @IdEjecucion INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO aud.EjecucionETL (Proceso, Paquete) VALUES (@Proceso, @Paquete);
    SET @IdEjecucion = CAST(SCOPE_IDENTITY() AS INT);
END;
GO

CREATE OR ALTER PROCEDURE aud.usp_FinalizarEjecucion
    @IdEjecucion INT,
    @Extraidos   INT,
    @Cargados    INT,
    @Rechazados  INT,
    @Estado      NVARCHAR(15),
    @Mensaje     NVARCHAR(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE aud.EjecucionETL
       SET FechaFin            = SYSDATETIME(),
           RegistrosExtraidos  = ISNULL(@Extraidos, 0),
           RegistrosCargados   = ISNULL(@Cargados, 0),
           RegistrosRechazados = CASE WHEN ISNULL(@Rechazados, 0) < 0 THEN 0 ELSE ISNULL(@Rechazados, 0) END,
           Estado              = @Estado,
           MensajeError        = @Mensaje
     WHERE IdEjecucion = @IdEjecucion;
END;
GO

-- -----------------------------------------------------------------------------
-- Prueba de punta a punta de la plantilla 5.2 (dentro de una transacción que se
-- revierte, para no dejar filas de prueba en la auditoría)
-- -----------------------------------------------------------------------------
BEGIN TRAN;
    DECLARE @id INT;
    EXEC aud.usp_IniciarEjecucion N'PRUEBA', N'Manual', @id OUTPUT;
    EXEC aud.usp_FinalizarEjecucion @id, 10, 8, 2, N'EXITOSO', NULL;
    SELECT * FROM aud.EjecucionETL WHERE IdEjecucion = @id;   -- esperado: 10 / 8 / 2 / EXITOSO
ROLLBACK;
GO
