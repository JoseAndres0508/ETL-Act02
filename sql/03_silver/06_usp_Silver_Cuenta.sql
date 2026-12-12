-- =============================================================================
-- sql/03_silver/06_usp_Silver_Cuenta.sql
-- Responsable : Sebastián
-- Tarea       : S3  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Cuenta.
-- Depende de  : 00_ddl_silver.sql; bronze.Cuenta; silver Cliente, Sucursal, Moneda
-- Reglas      : V01, V04, V14, V09, V10
-- Marca agua  : SILVER_Cuenta  (ctl.ControlCarga)
-- Esperado    : 296 filas
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_Cuenta
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_Cuenta', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'SILVER_Cuenta');
        IF @Desde IS NULL THROW 50001, N'Falta la marca de agua SILVER_Cuenta en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(BronzeId), @Desde) FROM bronze.Cuenta);

        SELECT @Extraidos = COUNT(*) FROM bronze.Cuenta WHERE BronzeId > @Desde AND BronzeId <= @Hasta;

        -- Limpieza y V04. De cada cuenta queda la versión válida más reciente (V01).
        WITH Limpio AS
        (
            SELECT BronzeId, IdCuenta,
                   NULLIF(UPPER(LTRIM(RTRIM(NumeroCuenta))), N'')   AS NumeroCuenta,
                   IdCliente,
                   NULLIF(UPPER(LTRIM(RTRIM(CodigoSucursal))), N'') AS CodigoSucursal,
                   IdMoneda,
                   NULLIF(UPPER(LTRIM(RTRIM(TipoCuenta))), N'')     AS TipoCuenta,
                   FechaApertura,
                   UPPER(LTRIM(RTRIM(Estado)))                      AS Estado
              FROM bronze.Cuenta
             WHERE BronzeId > @Desde AND BronzeId <= @Hasta
        ),
        Version AS
        (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY IdCuenta ORDER BY BronzeId DESC) AS rn
              FROM Limpio
             WHERE IdCuenta IS NOT NULL AND NumeroCuenta IS NOT NULL AND IdCliente IS NOT NULL
               AND IdMoneda IS NOT NULL AND CodigoSucursal IS NOT NULL
        ),
        -- V01 número de cuenta repetido dentro del lote.
        Unico AS
        (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY NumeroCuenta ORDER BY IdCuenta) AS rnNum
              FROM Version
             WHERE rn = 1
        )
        SELECT IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal, IdMoneda, TipoCuenta, FechaApertura, Estado
          INTO #Validos
          FROM Unico AS u
         WHERE u.rnNum = 1
           AND NOT EXISTS (SELECT 1 FROM silver.Cuenta AS s
                            WHERE s.NumeroCuenta = u.NumeroCuenta AND s.IdCuenta <> u.IdCuenta)      -- V01
           AND EXISTS (SELECT 1 FROM silver.Cliente  AS c WHERE c.IdCliente = u.IdCliente)            -- V14
           AND EXISTS (SELECT 1 FROM silver.Sucursal AS su WHERE su.CodigoSucursal = u.CodigoSucursal) -- V09
           AND EXISTS (SELECT 1 FROM silver.Moneda   AS m WHERE m.IdMoneda = u.IdMoneda);             -- V10

        MERGE silver.Cuenta AS d
        USING #Validos AS o
           ON d.IdCuenta = o.IdCuenta
        WHEN MATCHED THEN UPDATE SET
            d.NumeroCuenta = o.NumeroCuenta,
            d.IdCliente = o.IdCliente,
            d.CodigoSucursal = o.CodigoSucursal,
            d.IdMoneda = o.IdMoneda,
            d.TipoCuenta = o.TipoCuenta,
            d.FechaApertura = o.FechaApertura,
            d.Estado = o.Estado,
            d.IdEjecucion = @IdEjecucion,
            d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal, IdMoneda, TipoCuenta, FechaApertura, Estado, IdEjecucion)
            VALUES (o.IdCuenta, o.NumeroCuenta, o.IdCliente, o.CodigoSucursal, o.IdMoneda, o.TipoCuenta, o.FechaApertura, o.Estado, @IdEjecucion);

        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_Cuenta';

        COMMIT;
        SET @Rechazados = @Extraidos - @Cargados;
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Rechazados, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, 0, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
GO
