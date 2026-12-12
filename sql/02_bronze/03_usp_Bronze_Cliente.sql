-- =============================================================================
-- sql/02_bronze/03_usp_Bronze_Cliente.sql
-- Responsable : Fabian
-- Tarea       : F2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Cliente desde BFN_Operacional.dbo.Cliente de forma incremental (hash).
-- Depende de  : 00_ddl_bronze.sql; 01_ctl_aud_tablas.sql; 02_aud_procedimientos.sql
-- Marca agua  : — (detección de cambios por HashFila, sin marca de agua)
-- Esperado    : 200 filas en la carga inicial; 0 en la segunda corrida
-- Nota        : La fuente no tiene fecha de modificación: se calcula SHA2_256 de la fila y solo se agrega una versión nueva si la clave no existe
-- Nota        : o si el hash cambió respecto a la última versión guardada. Supone que la clave es única en la fuente.
-- Nota        : Extraídos = filas nuevas o cambiadas detectadas (por eso la 2ª corrida reporta 0).
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Cliente
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'BRONZE', N'bronze.usp_Bronze_Cliente', @IdEjecucion OUTPUT;
    BEGIN TRY
        -- 1) Origen con hash de fila
        SELECT x.*,
               HashFila = HASHBYTES('SHA2_256', CONCAT_WS(N'|',
            ISNULL(CONVERT(NVARCHAR(4000), x.IdCliente), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Identificacion), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Nombre), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Apellido), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Correo), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Telefono), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.FechaNacimiento, 126), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.FechaRegistro, 126), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Estado), N'~NULL~')))
        INTO   #Origen
        FROM  (SELECT CAST(IdCliente AS INT) AS IdCliente,
                   CAST(Identificacion AS NVARCHAR(30)) AS Identificacion,
                   CAST(Nombre AS NVARCHAR(100)) AS Nombre,
                   CAST(Apellido AS NVARCHAR(100)) AS Apellido,
                   CAST(Correo AS NVARCHAR(150)) AS Correo,
                   CAST(Telefono AS NVARCHAR(30)) AS Telefono,
                   CAST(FechaNacimiento AS DATE) AS FechaNacimiento,
                   CAST(FechaRegistro AS DATETIME2(0)) AS FechaRegistro,
                   CAST(Estado AS NVARCHAR(5)) AS Estado
               FROM   BFN_Operacional.dbo.Cliente) x;

        -- 2) Delta: filas cuya clave no existe en Bronze o cuyo hash cambió respecto a la última versión
        SELECT o.*
        INTO   #Delta
        FROM   #Origen o
        LEFT JOIN (SELECT IdCliente, HashFila,
                          ROW_NUMBER() OVER (PARTITION BY IdCliente ORDER BY BronzeId DESC) AS rn
                   FROM   bronze.Cliente) u
               ON u.rn = 1 AND ISNULL(u.IdCliente, -2147483648) = ISNULL(o.IdCliente, -2147483648)
        WHERE  u.rn IS NULL OR u.HashFila <> o.HashFila;
        SET @Extraidos = @@ROWCOUNT;

        -- 3) Carga: solo se AGREGAN versiones nuevas (append-only)
        BEGIN TRAN;
        INSERT INTO bronze.Cliente (IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono, FechaNacimiento, FechaRegistro, Estado, HashFila, IdEjecucion)
        SELECT d.IdCliente, d.Identificacion, d.Nombre, d.Apellido, d.Correo, d.Telefono, d.FechaNacimiento, d.FechaRegistro, d.Estado, d.HashFila, @IdEjecucion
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
   EXEC bronze.usp_Bronze_Cliente;    -- 1ª vez: 200 filas cargadas
   EXEC bronze.usp_Bronze_Cliente;    -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT COUNT(*) AS Filas FROM bronze.Cliente;
   SELECT TOP 2 * FROM aud.EjecucionETL WHERE Paquete = N'bronze.usp_Bronze_Cliente' ORDER BY IdEjecucion DESC;
*/
