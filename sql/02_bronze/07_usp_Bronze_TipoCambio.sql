-- =============================================================================
-- sql/02_bronze/07_usp_Bronze_TipoCambio.sql
-- Responsable : Fabian
-- Tarea       : F4  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.TipoCambio desde el CSV 02_TipoCambio.csv de forma incremental (hash).
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql (ctl.Parametro RutaFuentes)
-- Marca agua  : — (hash por (FechaTipoCambio, CodigoMoneda))
-- Esperado    : 730 filas en la carga inicial; 0 en la segunda corrida
-- Nota        : BULK INSERT a una tabla temporal (todo texto), luego se agregan solo claves nuevas o versiones cambiadas.
-- Nota        : Ruta: ctl.Parametro 'RutaFuentes' + \02_TipoCambio.csv. El servicio de SQL Server debe poder leer esa carpeta y
-- Nota        : el usuario necesita permiso ADMINISTER BULK OPERATIONS (sysadmin lo tiene).
-- Nota        : CSV: separador ';', UTF-8 (CODEPAGE 65001), encabezado en la fila 1. Terminador de fila 0x0a; si el archivo trae
-- Nota        : CRLF, el CHAR(13) sobrante se quita de la última columna (funciona con CRLF y con LF).
-- Nota        : Si SQL Server no puede leer la ruta (error 'Operating system error 5'), dar permiso de lectura a la cuenta del servicio.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE bronze.usp_Bronze_TipoCambio
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'BRONZE', N'bronze.usp_Bronze_TipoCambio', @IdEjecucion OUTPUT;
    BEGIN TRY
        DECLARE @Ruta    NVARCHAR(400) = (SELECT Valor FROM ctl.Parametro WHERE Nombre = N'RutaFuentes');
        DECLARE @Nombre  NVARCHAR(260) = N'02_TipoCambio.csv';
        IF @Ruta IS NULL
            THROW 50002, N'Falta el parámetro RutaFuentes en ctl.Parametro (ejecutar 03_ctl_semilla.sql).', 1;
        DECLARE @Archivo NVARCHAR(660) = @Ruta + N'\' + @Nombre;

        -- 1) Archivo -> tabla temporal (todo texto)
        CREATE TABLE #Landing (
            FechaTipoCambio NVARCHAR(30), CodigoMoneda NVARCHAR(10), TipoCambioCRC NVARCHAR(30),
            Fuente NVARCHAR(100), Referencia NVARCHAR(100));

        DECLARE @sql NVARCHAR(MAX) =
            N'BULK INSERT #Landing FROM N''' + REPLACE(@Archivo, N'''', N'''''') + N'''
              WITH (FIRSTROW = 2, FIELDTERMINATOR = '';'', ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'', TABLOCK);';
        EXEC sys.sp_executesql @sql;

        -- 2) Origen con hash (se quita el CR de fin de línea y las filas totalmente vacías)
        SELECT x.*,
               HashFila = HASHBYTES('SHA2_256', CONCAT_WS(N'|',
            ISNULL(CONVERT(NVARCHAR(4000), x.FechaTipoCambio), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.CodigoMoneda), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.TipoCambioCRC), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Fuente), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Referencia), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.ArchivoOrigen), N'~NULL~')))
        INTO   #Origen
        FROM  (SELECT FechaTipoCambio,
                      CodigoMoneda,
                      TipoCambioCRC,
                      Fuente,
                      REPLACE(Referencia, CHAR(13), N'') AS Referencia,
                      @Nombre AS ArchivoOrigen
               FROM   #Landing
               WHERE  LEN(CONCAT(FechaTipoCambio, CodigoMoneda, TipoCambioCRC, Fuente, REPLACE(Referencia, CHAR(13), N''))) > 0) x;

        -- 3) Delta: filas cuya clave no existe en Bronze o cuyo hash cambió respecto a la última versión
        SELECT o.*
        INTO   #Delta
        FROM   #Origen o
        LEFT JOIN (SELECT FechaTipoCambio, CodigoMoneda, HashFila,
                          ROW_NUMBER() OVER (PARTITION BY FechaTipoCambio, CodigoMoneda ORDER BY BronzeId DESC) AS rn
                   FROM   bronze.TipoCambio) u
               ON u.rn = 1 AND ISNULL(u.FechaTipoCambio, N'~NULL~') = ISNULL(o.FechaTipoCambio, N'~NULL~') AND ISNULL(u.CodigoMoneda, N'~NULL~') = ISNULL(o.CodigoMoneda, N'~NULL~')
        WHERE  u.rn IS NULL OR u.HashFila <> o.HashFila;
        SET @Extraidos = @@ROWCOUNT;

        -- 4) Carga: solo se AGREGAN versiones nuevas (append-only)
        BEGIN TRAN;
        INSERT INTO bronze.TipoCambio (FechaTipoCambio, CodigoMoneda, TipoCambioCRC, Fuente, Referencia, ArchivoOrigen, HashFila, IdEjecucion)
        SELECT d.FechaTipoCambio, d.CodigoMoneda, d.TipoCambioCRC, d.Fuente, d.Referencia, d.ArchivoOrigen, d.HashFila, @IdEjecucion
        FROM   #Delta d;
        SET @Cargados = @@ROWCOUNT;
        COMMIT;
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, 0, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, 0, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO

/* Prueba rápida (ejecutar por separado):
   EXEC bronze.usp_Bronze_TipoCambio;   -- 1ª vez: 730 filas
   EXEC bronze.usp_Bronze_TipoCambio;   -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT CodigoMoneda, COUNT(*) AS Filas, MIN(FechaTipoCambio) AS Desde, MAX(FechaTipoCambio) AS Hasta
   FROM bronze.TipoCambio GROUP BY CodigoMoneda;      -- EUR y USD: 365 filas, 2025-01-02 a 2026-01-01
   -- Prueba incremental: agregar una fila nueva al final del CSV, ejecutar otra vez -> entra solo esa fila.
*/
