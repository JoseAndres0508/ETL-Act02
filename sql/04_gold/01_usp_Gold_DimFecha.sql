-- =============================================================================
-- sql/04_gold/01_usp_Gold_DimFecha.sql
-- Responsable : Josito
-- Tarea       : J4  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimFecha de forma incremental.
-- Depende de  : 00_ddl_gold.sql; Silver no aplica
-- Marca agua  : — (solo inserta los días del rango que todavía no existen)
-- Esperado    : 1 096 filas (2024-01-01 a 2026-12-31, SET LANGUAGE Spanish); 2ª corrida: 0
-- Nota        : Basado en el llenado de dw.DimFecha de 03_dw.sql del proyecto SSIS.
--               Nombres de mes y día en español; DiaSemana con lunes = 1 (DATEFIRST de Spanish).
--               El rango se puede ampliar con los parámetros sin duplicar nada.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimFecha
    @FechaInicio DATE = '2024-01-01',
    @FechaFin    DATE = '2026-12-31'
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET LANGUAGE Spanish;      -- solo afecta a este procedimiento
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimFecha', @IdEjecucion OUTPUT;
    BEGIN TRY
        IF @FechaInicio IS NULL OR @FechaFin IS NULL OR @FechaFin < @FechaInicio
            THROW 50030, N'Rango de fechas inválido para gold.usp_Gold_DimFecha.', 1;

        -- 1) Días del rango que todavía no existen
        ;WITH Dias AS (
            SELECT @FechaInicio AS Fecha
            UNION ALL
            SELECT DATEADD(DAY, 1, Fecha) FROM Dias WHERE Fecha < @FechaFin)
        SELECT d.Fecha
        INTO   #Nuevo
        FROM   Dias d
        WHERE  NOT EXISTS (SELECT 1 FROM gold.DimFecha f WHERE f.Fecha = d.Fecha)
        OPTION (MAXRECURSION 0);
        SET @Extraidos = @@ROWCOUNT;

        -- 2) Carga
        BEGIN TRAN;
        INSERT INTO gold.DimFecha (FechaKey, Fecha, Anio, Trimestre, Mes, NombreMes, Dia, DiaSemana, NombreDia, IdEjecucion)
        SELECT YEAR(n.Fecha) * 10000 + MONTH(n.Fecha) * 100 + DAY(n.Fecha),
               n.Fecha,
               YEAR(n.Fecha),
               DATEPART(QUARTER, n.Fecha),
               MONTH(n.Fecha),
               DATENAME(MONTH, n.Fecha),
               DAY(n.Fecha),
               DATEPART(WEEKDAY, n.Fecha),
               DATENAME(WEEKDAY, n.Fecha),
               @IdEjecucion
        FROM   #Nuevo n
        ORDER BY n.Fecha;
        SET @Cargados = @@ROWCOUNT;
        COMMIT;

        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Extraidos - @Cargados, N'EXITOSO', NULL;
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
   EXEC gold.usp_Gold_DimFecha;     -- 1ª vez: 1 096 extraídas / 1 096 cargadas
   EXEC gold.usp_Gold_DimFecha;     -- 2ª vez: 0 / 0
   SELECT COUNT(*) AS Filas, MIN(Fecha) AS Desde, MAX(Fecha) AS Hasta FROM gold.DimFecha;
   SELECT TOP 7 * FROM gold.DimFecha ORDER BY FechaKey;   -- 2024-01-01 = lunes, DiaSemana 1, "enero"
*/
