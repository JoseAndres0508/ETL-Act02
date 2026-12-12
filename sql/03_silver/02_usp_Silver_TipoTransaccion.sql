-- =============================================================================
-- sql/03_silver/02_usp_Silver_TipoTransaccion.sql
-- Responsable : Fabian
-- Tarea       : F6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar, validar y cargar silver.TipoTransaccion desde bronze.TipoTransaccion.
-- Depende de  : 00_ddl_silver.sql; bronze.usp_Bronze_TipoTransaccion; 03_ctl_semilla.sql
-- Reglas      : V01 (código repetido), V04 (campo obligatorio vacío), V12 (naturaleza distinta de C/D)
-- Marca agua  : SILVER_TipoTransaccion = último BronzeId procesado (ctl.ControlCarga)
-- Esperado    : 5 filas en la primera corrida; 0 en la segunda
-- Nota        : Si RequiereDestino = 0 la naturaleza destino se guarda NULL (lo exige el CHECK de silver).
--               Los rechazados no se guardan: Rechazados = Extraídos - filas válidas.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_TipoTransaccion
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_TipoTransaccion', @IdEjecucion OUTPUT;
    BEGIN TRY
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WHERE Proceso = N'SILVER_TipoTransaccion');
        DECLARE @Hasta BIGINT;
        IF @Desde IS NULL
            THROW 50011, N'Falta la marca de agua SILVER_TipoTransaccion en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;

        -- 1) Filas nuevas de Bronze, limpias; la última versión por clave
        SELECT b.BronzeId,
               b.IdTipoTransaccion,
               UPPER(LTRIM(RTRIM(b.Codigo)))            AS Codigo,
               LTRIM(RTRIM(b.Nombre))                   AS Nombre,
               b.RequiereDestino,
               UPPER(LTRIM(RTRIM(b.NaturalezaOrigen)))  AS NaturalezaOrigen,
               UPPER(LTRIM(RTRIM(b.NaturalezaDestino))) AS NaturalezaDestino,
               ROW_NUMBER() OVER (PARTITION BY b.IdTipoTransaccion ORDER BY b.BronzeId DESC) AS rn
        INTO   #Nuevo
        FROM   bronze.TipoTransaccion b
        WHERE  b.BronzeId > @Desde;

        SELECT @Hasta = MAX(BronzeId) FROM #Nuevo;
        SELECT * INTO #Ultimo FROM #Nuevo WHERE rn = 1;
        SET @Extraidos = @@ROWCOUNT;

        -- 2) Validación: V04 obligatorios; V12 naturalezas C/D; V01 código repetido
        SELECT u.IdTipoTransaccion, u.Codigo, u.Nombre, u.RequiereDestino, u.NaturalezaOrigen,
               CASE WHEN u.RequiereDestino = 1 THEN u.NaturalezaDestino END AS NaturalezaDestino
        INTO   #Valido
        FROM  (SELECT x.*, ROW_NUMBER() OVER (PARTITION BY x.Codigo ORDER BY x.BronzeId DESC) AS rc
               FROM   #Ultimo x
               WHERE  x.IdTipoTransaccion IS NOT NULL
                 AND  LEN(ISNULL(x.Codigo, N'')) > 0
                 AND  LEN(ISNULL(x.Nombre, N'')) > 0
                 AND  x.RequiereDestino IS NOT NULL
                 AND  x.NaturalezaOrigen IN (N'C', N'D')
                 AND  (x.RequiereDestino = 0 OR x.NaturalezaDestino IN (N'C', N'D'))) u
        WHERE  u.rc = 1
          AND  NOT EXISTS (SELECT 1 FROM silver.TipoTransaccion s
                           WHERE s.Codigo = u.Codigo AND s.IdTipoTransaccion <> u.IdTipoTransaccion);
        SET @Rechazados = @Extraidos - @@ROWCOUNT;

        -- 3) Carga (MERGE) y marca de agua en la misma transacción
        BEGIN TRAN;
        MERGE silver.TipoTransaccion AS t
        USING #Valido AS s ON t.IdTipoTransaccion = s.IdTipoTransaccion
        WHEN MATCHED AND (t.Codigo <> s.Codigo OR t.Nombre <> s.Nombre OR t.RequiereDestino <> s.RequiereDestino
                          OR t.NaturalezaOrigen <> s.NaturalezaOrigen
                          OR ISNULL(t.NaturalezaDestino, N'') <> ISNULL(s.NaturalezaDestino, N'')) THEN
            UPDATE SET Codigo = s.Codigo, Nombre = s.Nombre, RequiereDestino = s.RequiereDestino,
                       NaturalezaOrigen = s.NaturalezaOrigen, NaturalezaDestino = s.NaturalezaDestino,
                       IdEjecucion = @IdEjecucion, FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (IdTipoTransaccion, Codigo, Nombre, RequiereDestino, NaturalezaOrigen, NaturalezaDestino, IdEjecucion)
            VALUES (s.IdTipoTransaccion, s.Codigo, s.Nombre, s.RequiereDestino, s.NaturalezaOrigen, s.NaturalezaDestino, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = ISNULL(@Hasta, UltimoValor), FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_TipoTransaccion';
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
   EXEC silver.usp_Silver_TipoTransaccion;    -- 1ª vez: 5 extraídas / 5 cargadas / 0 rechazadas
   EXEC silver.usp_Silver_TipoTransaccion;    -- 2ª vez: 0 / 0 / 0
   SELECT * FROM silver.TipoTransaccion;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'silver.usp_Silver_TipoTransaccion' ORDER BY IdEjecucion DESC;
*/
