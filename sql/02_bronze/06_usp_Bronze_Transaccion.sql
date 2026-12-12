-- =============================================================================
-- sql/02_bronze/06_usp_Bronze_Transaccion.sql
-- Responsable : Fabian
-- Tarea       : F3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar bronze.Transaccion desde BFN_Operacional.dbo.Transaccion de forma incremental.
-- Depende de  : 00_ddl_bronze.sql; 03_ctl_semilla.sql (marca BRONZE_Transaccion)
-- Marca agua  : BRONZE_Transaccion = último IdTransaccion cargado
-- Esperado    : 4 999 filas en la carga inicial (el registro 111 no tiene IdTransaccion y no se extrae); 0 en la segunda corrida
-- Nota        : Igual que el SSIS: WHERE IdTransaccion > UltimoValor. Las filas con IdTransaccion NULL nunca se extraen.
-- Nota        : IdTransaccion = 1 aparece dos veces en la fuente: ambas entran a Bronze (Silver aplica V01). Se insertan ordenadas
-- Nota        : por IdTransaccion y NumeroReferencia, así el BronzeId más bajo es el de la referencia menor (como el SSIS).
-- Nota        : FechaTransaccion se guarda como texto crudo; Silver la convierte (formatos 120 y 103).
-- Nota        : La marca de agua se actualiza dentro de la misma transacción que la carga.
-- Reglas del equipo: re-ejecutable (CREATE OR ALTER / IF OBJECT_ID ... IS NULL),
--   plantilla de procedimiento de la sección 5.2, auditoría con aud.usp_*Ejecucion.
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE bronze.usp_Bronze_Transaccion
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'BRONZE', N'bronze.usp_Bronze_Transaccion', @IdEjecucion OUTPUT;
    BEGIN TRY
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WHERE Proceso = N'BRONZE_Transaccion');
        DECLARE @Hasta BIGINT;
        IF @Desde IS NULL
            THROW 50001, N'Falta la marca de agua BRONZE_Transaccion en ctl.ControlCarga (ejecutar 03_ctl_semilla.sql).', 1;

        -- 1) Solo lo nuevo en la fuente
        SELECT x.*,
               HashFila = HASHBYTES('SHA2_256', CONCAT_WS(N'|',
            ISNULL(CONVERT(NVARCHAR(4000), x.IdTransaccion), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.IdCuentaOrigen), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.IdCuentaDestino), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.CodigoSucursal), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.IdTipoTransaccion), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.IdMoneda), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.FechaTransaccion), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.FechaRegistro, 126), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Monto), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Descripcion), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.NumeroReferencia), N'~NULL~'),
            ISNULL(CONVERT(NVARCHAR(4000), x.Estado), N'~NULL~')))
        INTO   #Nuevo
        FROM  (SELECT CAST(IdTransaccion AS BIGINT) AS IdTransaccion,
                   CAST(IdCuentaOrigen AS BIGINT) AS IdCuentaOrigen,
                   CAST(IdCuentaDestino AS BIGINT) AS IdCuentaDestino,
                   CAST(CodigoSucursal AS NVARCHAR(10)) AS CodigoSucursal,
                   CAST(IdTipoTransaccion AS INT) AS IdTipoTransaccion,
                   CAST(IdMoneda AS INT) AS IdMoneda,
                   CAST(FechaTransaccion AS NVARCHAR(30)) AS FechaTransaccion,
                   CAST(FechaRegistro AS DATETIME2(0)) AS FechaRegistro,
                   CAST(Monto AS DECIMAL(18,2)) AS Monto,
                   CAST(Descripcion AS NVARCHAR(200)) AS Descripcion,
                   CAST(NumeroReferencia AS NVARCHAR(40)) AS NumeroReferencia,
                   CAST(Estado AS NVARCHAR(5)) AS Estado
               FROM   BFN_Operacional.dbo.Transaccion
               WHERE  IdTransaccion > @Desde) x;
        SET @Extraidos = @@ROWCOUNT;
        SELECT @Hasta = MAX(IdTransaccion) FROM #Nuevo;

        -- 2) Carga + avance de la marca de agua en la misma transacción
        BEGIN TRAN;
        INSERT INTO bronze.Transaccion (IdTransaccion, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal, IdTipoTransaccion, IdMoneda, FechaTransaccion, FechaRegistro, Monto, Descripcion, NumeroReferencia, Estado, HashFila, IdEjecucion)
        SELECT n.IdTransaccion, n.IdCuentaOrigen, n.IdCuentaDestino, n.CodigoSucursal, n.IdTipoTransaccion, n.IdMoneda, n.FechaTransaccion, n.FechaRegistro, n.Monto, n.Descripcion, n.NumeroReferencia, n.Estado, n.HashFila, @IdEjecucion
        FROM   #Nuevo n
        ORDER BY n.IdTransaccion, LTRIM(RTRIM(n.NumeroReferencia));
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = ISNULL(@Hasta, UltimoValor), FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'BRONZE_Transaccion';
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
   EXEC bronze.usp_Bronze_Transaccion;   -- 1ª vez: 4 999 filas
   EXEC bronze.usp_Bronze_Transaccion;   -- 2ª vez: 0 extraídas / 0 cargadas
   SELECT COUNT(*) AS Filas, MAX(IdTransaccion) AS Marca FROM bronze.Transaccion;
   SELECT * FROM ctl.ControlCarga WHERE Proceso = N'BRONZE_Transaccion';
   SELECT BronzeId, IdTransaccion, NumeroReferencia FROM bronze.Transaccion WHERE IdTransaccion = 1;  -- 2 filas
*/
