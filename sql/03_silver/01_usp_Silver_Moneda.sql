-- =============================================================================
-- sql/03_silver/01_usp_Silver_Moneda.sql
-- Responsable : Fabian
-- Tarea       : F6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar, validar y cargar silver.Moneda desde bronze.Moneda.
-- Depende de  : 00_ddl_silver.sql; bronze.usp_Bronze_Moneda; 03_ctl_semilla.sql
-- Reglas      : V01 (código ISO repetido), V04 (campo obligatorio vacío)
-- Marca agua  : SILVER_Moneda = último BronzeId procesado (ctl.ControlCarga)
-- Esperado    : 4 filas en la primera corrida; 0 en la segunda
-- Nota        : Solo se leen filas de Bronze con BronzeId > marca de agua; si una clave trae
--               varias versiones nuevas se usa la última. Los rechazados no se guardan:
--               Rechazados = Extraídos - filas válidas.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_Moneda
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_Moneda', @IdEjecucion OUTPUT;
    BEGIN TRY
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WHERE Proceso = N'SILVER_Moneda');
        DECLARE @Hasta BIGINT;
        IF @Desde IS NULL
            THROW 50010, N'Falta la marca de agua SILVER_Moneda en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;

        -- 1) Filas nuevas de Bronze, limpias (trim/upper); la última versión por clave
        SELECT b.BronzeId,
               b.IdMoneda,
               UPPER(LTRIM(RTRIM(b.CodigoISO))) AS CodigoISO,
               LTRIM(RTRIM(b.Nombre))           AS Nombre,
               b.EsBase,
               ROW_NUMBER() OVER (PARTITION BY b.IdMoneda ORDER BY b.BronzeId DESC) AS rn
        INTO   #Nuevo
        FROM   bronze.Moneda b
        WHERE  b.BronzeId > @Desde;

        SELECT @Hasta = MAX(BronzeId) FROM #Nuevo;
        SELECT * INTO #Ultimo FROM #Nuevo WHERE rn = 1;
        SET @Extraidos = @@ROWCOUNT;

        -- 2) Validación: V04 obligatorios; V01 código repetido (en el lote o ya usado por otra moneda)
        SELECT u.IdMoneda, u.CodigoISO, u.Nombre, u.EsBase
        INTO   #Valido
        FROM  (SELECT x.*, ROW_NUMBER() OVER (PARTITION BY x.CodigoISO ORDER BY x.BronzeId DESC) AS rc
               FROM   #Ultimo x
               WHERE  x.IdMoneda IS NOT NULL
                 AND  LEN(ISNULL(x.CodigoISO, N'')) = 3
                 AND  LEN(ISNULL(x.Nombre, N'')) > 0
                 AND  x.EsBase IS NOT NULL) u
        WHERE  u.rc = 1
          AND  NOT EXISTS (SELECT 1 FROM silver.Moneda s
                           WHERE s.CodigoISO = u.CodigoISO AND s.IdMoneda <> u.IdMoneda);
        SET @Rechazados = @Extraidos - @@ROWCOUNT;

        -- 3) Carga (MERGE) y marca de agua en la misma transacción
        BEGIN TRAN;
        MERGE silver.Moneda AS t
        USING #Valido AS s ON t.IdMoneda = s.IdMoneda
        WHEN MATCHED AND (t.CodigoISO <> s.CodigoISO OR t.Nombre <> s.Nombre OR t.EsBase <> s.EsBase) THEN
            UPDATE SET CodigoISO = s.CodigoISO, Nombre = s.Nombre, EsBase = s.EsBase,
                       IdEjecucion = @IdEjecucion, FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (IdMoneda, CodigoISO, Nombre, EsBase, IdEjecucion)
            VALUES (s.IdMoneda, s.CodigoISO, s.Nombre, s.EsBase, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = ISNULL(@Hasta, UltimoValor), FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_Moneda';
        COMMIT;

        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Rechazados, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, @Rechazados, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO

/* Prueba rápida (ejecutar por separado):
   EXEC silver.usp_Silver_Moneda;    -- 1ª vez: 4 extraídas / 4 cargadas / 0 rechazadas
   EXEC silver.usp_Silver_Moneda;    -- 2ª vez: 0 / 0 / 0
   SELECT * FROM silver.Moneda;
   SELECT * FROM ctl.ControlCarga WHERE Proceso = N'SILVER_Moneda';
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'silver.usp_Silver_Moneda' ORDER BY IdEjecucion DESC;
*/
