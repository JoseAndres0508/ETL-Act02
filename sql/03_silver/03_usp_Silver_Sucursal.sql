-- =============================================================================
-- sql/03_silver/03_usp_Silver_Sucursal.sql
-- Responsable : Fabian
-- Tarea       : F6  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar, validar y cargar silver.Sucursal desde bronze.Sucursal (Excel).
-- Depende de  : 00_ddl_silver.sql; bronze.usp_Bronze_Sucursal; 03_ctl_semilla.sql
-- Reglas      : V01 (código repetido), V04 (código o nombre vacío)
-- Marca agua  : SILVER_Sucursal = último BronzeId procesado (ctl.ControlCarga)
-- Esperado    : 10 filas en la primera corrida; 0 en la segunda
-- Nota        : Texto vacío en provincia, cantón o estado se guarda como NULL.
--               Los rechazados no se guardan: Rechazados = Extraídos - filas válidas.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_Sucursal
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_Sucursal', @IdEjecucion OUTPUT;
    BEGIN TRY
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WHERE Proceso = N'SILVER_Sucursal');
        DECLARE @Hasta BIGINT;
        IF @Desde IS NULL
            THROW 50012, N'Falta la marca de agua SILVER_Sucursal en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;

        -- 1) Filas nuevas de Bronze, limpias; la última versión por clave
        SELECT b.BronzeId,
               b.IdSucursal,
               UPPER(LTRIM(RTRIM(b.CodigoSucursal)))     AS CodigoSucursal,
               LTRIM(RTRIM(b.Nombre))                    AS Nombre,
               NULLIF(LTRIM(RTRIM(b.Provincia)), N'')    AS Provincia,
               NULLIF(LTRIM(RTRIM(b.Canton)), N'')       AS Canton,
               UPPER(NULLIF(LTRIM(RTRIM(b.Estado)), N'')) AS Estado,
               ROW_NUMBER() OVER (PARTITION BY UPPER(LTRIM(RTRIM(b.CodigoSucursal))) ORDER BY b.BronzeId DESC) AS rn
        INTO   #Nuevo
        FROM   bronze.Sucursal b
        WHERE  b.BronzeId > @Desde;

        SELECT @Hasta = MAX(BronzeId) FROM #Nuevo;
        SELECT * INTO #Ultimo FROM #Nuevo WHERE rn = 1;   -- rn = 1 resuelve V01 dentro del lote
        SET @Extraidos = @@ROWCOUNT;

        -- 2) Validación: V04 código y nombre obligatorios
        SELECT u.CodigoSucursal, u.IdSucursal, u.Nombre, u.Provincia, u.Canton, u.Estado
        INTO   #Valido
        FROM   #Ultimo u
        WHERE  LEN(ISNULL(u.CodigoSucursal, N'')) > 0
          AND  LEN(ISNULL(u.Nombre, N'')) > 0;
        SET @Rechazados = @Extraidos - @@ROWCOUNT;

        -- 3) Carga (MERGE) y marca de agua en la misma transacción
        BEGIN TRAN;
        MERGE silver.Sucursal AS t
        USING #Valido AS s ON t.CodigoSucursal = s.CodigoSucursal
        WHEN MATCHED AND (ISNULL(t.IdSucursal, -1) <> ISNULL(s.IdSucursal, -1) OR t.Nombre <> s.Nombre
                          OR ISNULL(t.Provincia, N'') <> ISNULL(s.Provincia, N'')
                          OR ISNULL(t.Canton, N'')    <> ISNULL(s.Canton, N'')
                          OR ISNULL(t.Estado, N'')    <> ISNULL(s.Estado, N'')) THEN
            UPDATE SET IdSucursal = s.IdSucursal, Nombre = s.Nombre, Provincia = s.Provincia,
                       Canton = s.Canton, Estado = s.Estado,
                       IdEjecucion = @IdEjecucion, FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (CodigoSucursal, IdSucursal, Nombre, Provincia, Canton, Estado, IdEjecucion)
            VALUES (s.CodigoSucursal, s.IdSucursal, s.Nombre, s.Provincia, s.Canton, s.Estado, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = ISNULL(@Hasta, UltimoValor), FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_Sucursal';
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
   EXEC silver.usp_Silver_Sucursal;    -- 1ª vez: 10 extraídas / 10 cargadas / 0 rechazadas
   EXEC silver.usp_Silver_Sucursal;    -- 2ª vez: 0 / 0 / 0
   SELECT * FROM silver.Sucursal;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'silver.usp_Silver_Sucursal' ORDER BY IdEjecucion DESC;
*/
