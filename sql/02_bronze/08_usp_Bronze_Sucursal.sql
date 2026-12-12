-- =============================================================================
-- sql/02_bronze/08_usp_Bronze_Sucursal.sql
-- Responsable : Fabian
-- Tarea       : F5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Sucursal desde 03_Sucursales.xlsx de forma incremental (hash).
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql (ctl.Parametro RutaFuentes)
-- Marca agua  : — (hash por CodigoSucursal)
-- Esperado    : 10 filas en la carga inicial; 0 en la segunda corrida
-- Nota        : Modo EXCEL (por defecto): OPENROWSET con Microsoft.ACE.OLEDB.12.0 sobre la hoja [Sucursales$]. Requiere el
-- Nota        : Access Database Engine x64 y 'Ad Hoc Distributed Queries' habilitado (ver bloque de configuración abajo).
-- Nota        : Modo VALORES (plan B): EXEC bronze.usp_Bronze_Sucursal @Modo = N'VALORES' carga las 10 filas del Excel escritas en
-- Nota        : este script, para máquinas donde OPENROWSET no se puede usar. El resultado en Bronze es el mismo.
-- Nota        : Si algún día cambia el Excel, actualizar también la lista de VALORES del plan B.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

/* Configuración única para el modo EXCEL (ejecutar una vez como administrador, en master):
   EXEC sp_configure 'show advanced options', 1;       RECONFIGURE;
   EXEC sp_configure 'Ad Hoc Distributed Queries', 1;  RECONFIGURE;
   EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.12.0', N'AllowInProcess', 1;
   EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.12.0', N'DynamicParameters', 1;
*/

CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Sucursal
    @Modo NVARCHAR(10) = N'EXCEL'      -- EXCEL | VALORES (plan B)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'BRONZE', N'bronze.usp_Bronze_Sucursal', @IdEjecucion OUTPUT;
    BEGIN TRY
        IF @Modo NOT IN (N'EXCEL', N'VALORES')
            THROW 50003, N'@Modo debe ser EXCEL o VALORES.', 1;

        -- 1) Origen -> tabla temporal (todo texto)
        CREATE TABLE #Landing (
            IdSucursal NVARCHAR(30), CodigoSucursal NVARCHAR(10), Nombre NVARCHAR(100),
            Provincia NVARCHAR(50), Canton NVARCHAR(50), Estado NVARCHAR(5));

        IF @Modo = N'EXCEL'
        BEGIN
            DECLARE @Ruta NVARCHAR(400) = (SELECT Valor FROM ctl.Parametro WHERE Nombre = N'RutaFuentes');
            IF @Ruta IS NULL
                THROW 50002, N'Falta el parámetro RutaFuentes en ctl.Parametro (ejecutar 03_ctl_semilla.sql).', 1;
            DECLARE @Archivo NVARCHAR(660) = @Ruta + N'\03_Sucursales.xlsx';
            DECLARE @sql NVARCHAR(MAX) =
                N'INSERT INTO #Landing (IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado)
                  SELECT IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado
                  FROM OPENROWSET(N''Microsoft.ACE.OLEDB.12.0'',
                                  N''Excel 12.0;Database=' + REPLACE(@Archivo, N'''', N'''''') + N';HDR=YES;IMEX=1'',
                                  N''SELECT * FROM [Sucursales$]'');';
            EXEC sys.sp_executesql @sql;
        END
        ELSE
        BEGIN
            INSERT INTO #Landing (IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado)
            VALUES
                (N'1', N'SJ-001', N'Sucursal San José Centro', N'San José', N'San José', N'A'),
                (N'2', N'AL-001', N'Sucursal Alajuela', N'Alajuela', N'Alajuela', N'A'),
                (N'3', N'HE-001', N'Sucursal Heredia', N'Heredia', N'Heredia', N'A'),
                (N'4', N'CA-001', N'Sucursal Cartago', N'Cartago', N'Cartago', N'A'),
                (N'5', N'LI-001', N'Sucursal Liberia', N'Guanacaste', N'Liberia', N'A'),
                (N'6', N'PU-001', N'Sucursal Puntarenas', N'Puntarenas', N'Puntarenas', N'A'),
                (N'7', N'LI-002', N'Sucursal Limón', N'Limón', N'Limón', N'A'),
                (N'8', N'SJ-002', N'Sucursal Escazú', N'San José', N'Escazú', N'A'),
                (N'9', N'SJ-003', N'Sucursal Desamparados', N'San José', N'Desamparados', N'A'),
                (N'10', N'AL-002', N'Sucursal San Carlos', N'Alajuela', N'San Carlos', N'A');
        END;

        -- 2) Origen tipado con hash
        SELECT x.*,
               HashFila = HASHBYTES('SHA2_256', CONCAT_WS(N'|',
            ISNULL(CONVERT(NVARCHAR(4000), x.IdSucursal), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.CodigoSucursal), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Nombre), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Provincia), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Canton), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Estado), N'~NULL~')))
        INTO   #Origen
        FROM  (SELECT TRY_CONVERT(INT, TRY_CONVERT(FLOAT, IdSucursal)) AS IdSucursal,
                      CAST(CodigoSucursal AS NVARCHAR(10))  AS CodigoSucursal,
                      CAST(Nombre         AS NVARCHAR(100)) AS Nombre,
                      CAST(Provincia      AS NVARCHAR(50))  AS Provincia,
                      CAST(Canton         AS NVARCHAR(50))  AS Canton,
                      CAST(Estado         AS NVARCHAR(5))   AS Estado
               FROM   #Landing
               WHERE  LEN(CONCAT(IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado)) > 0) x;

        -- 3) Delta: filas cuya clave no existe en Bronze o cuyo hash cambió respecto a la última versión
        SELECT o.*
        INTO   #Delta
        FROM   #Origen o
        LEFT JOIN (SELECT CodigoSucursal, HashFila,
                          ROW_NUMBER() OVER (PARTITION BY CodigoSucursal ORDER BY BronzeId DESC) AS rn
                   FROM   bronze.Sucursal) u
               ON u.rn = 1 AND ISNULL(u.CodigoSucursal, N'~NULL~') = ISNULL(o.CodigoSucursal, N'~NULL~')
        WHERE  u.rn IS NULL OR u.HashFila <> o.HashFila;
        SET @Extraidos = @@ROWCOUNT;

        -- 4) Carga: solo se AGREGAN versiones nuevas (append-only)
        BEGIN TRAN;
        INSERT INTO bronze.Sucursal (IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado, HashFila, IdEjecucion)
        SELECT d.IdSucursal, d.CodigoSucursal, d.Nombre, d.Provincia, d.Canton, d.Estado, d.HashFila, @IdEjecucion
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
   EXEC bronze.usp_Bronze_Sucursal;                      -- 1ª vez: 10 filas (modo EXCEL)
   EXEC bronze.usp_Bronze_Sucursal;                      -- 2ª vez: 0 extraídas / 0 cargadas
   -- Plan B si OPENROWSET falla: EXEC bronze.usp_Bronze_Sucursal @Modo = N'VALORES';
   SELECT * FROM bronze.Sucursal ORDER BY IdSucursal;
*/
