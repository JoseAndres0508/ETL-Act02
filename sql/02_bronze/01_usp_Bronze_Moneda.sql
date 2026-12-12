-- =============================================================================
-- sql/02_bronze/01_usp_Bronze_Moneda.sql
-- Responsable : Fabian
-- Tarea       : F2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Moneda desde BFN_Operacional.dbo.Moneda de forma incremental (hash).
-- Depende de  : 00_ddl_bronze.sql; 01_ctl_aud_tablas.sql; 02_aud_procedimientos.sql
-- Marca agua  : — (detección de cambios por HashFila, sin marca de agua)
-- Esperado    : 4 filas en la carga inicial; 0 en la segunda corrida
-- Nota        : La fuente no tiene fecha de modificación: se calcula SHA2_256 de la fila y solo se agrega una versión nueva si la clave no existe
-- Nota        : o si el hash cambió respecto a la última versión guardada. Supone que la clave es única en la fuente.
-- Nota        : Extraídos = filas nuevas o cambiadas detectadas (por eso la 2ª corrida reporta 0).
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Moneda
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'BRONZE', N'bronze.usp_Bronze_Moneda', @IdEjecucion OUTPUT;
    BEGIN TRY
        -- 1) Origen con hash de fila
        SELECT x.*,
               HashFila = HASHBYTES('SHA2_256', CONCAT_WS(N'|',
            ISNULL(CONVERT(NVARCHAR(4000), x.IdMoneda), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.CodigoISO), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Nombre), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.EsBase), N'~NULL~')))
        INTO   #Origen
        FROM  (SELECT CAST(IdMoneda AS INT) AS IdMoneda,
                   CAST(CodigoISO AS NVARCHAR(5)) AS CodigoISO,
                   CAST(Nombre AS NVARCHAR(50)) AS Nombre,
                   CAST(EsBase AS BIT) AS EsBase
               FROM   BFN_Operacional.dbo.Moneda) x;

        -- 2) Delta: filas cuya clave no existe en Bronze o cuyo hash cambió respecto a la última versión
        SELECT o.*
        INTO   #Delta
        FROM   #Origen o
        LEFT JOIN (SELECT IdMoneda, HashFila,
                          ROW_NUMBER() OVER (PARTITION BY IdMoneda ORDER BY BronzeId DESC) AS rn
                   FROM   bronze.Moneda) u
               ON u.rn = 1 AND ISNULL(u.IdMoneda, -2147483648) = ISNULL(o.IdMoneda, -2147483648)
        WHERE  u.rn IS NULL OR u.HashFila <> o.HashFila;
        SET @Extraidos = @@ROWCOUNT;

        -- 3) Carga: solo se AGREGAN versiones nuevas (append-only)
        BEGIN TRAN;
        INSERT INTO bronze.Moneda (IdMoneda, CodigoISO, Nombre, EsBase, HashFila, IdEjecucion)
        SELECT d.IdMoneda, d.CodigoISO, d.Nombre, d.EsBase, d.HashFila, @IdEjecucion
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
   EXEC bronze.usp_Bronze_Moneda;    -- 1ª vez: 4 filas cargadas
   EXEC bronze.usp_Bronze_Moneda;    -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT COUNT(*) AS Filas FROM bronze.Moneda;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'bronze.usp_Bronze_Moneda' ORDER BY IdEjecucion DESC;
*/
