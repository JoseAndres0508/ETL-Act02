-- =============================================================================
-- sql/04_gold/06_usp_Gold_DimCuenta.sql
-- Responsable : Sebastián
-- Tarea       : S5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimCuenta de forma incremental (SCD1).
-- Depende de  : 00_ddl_gold.sql; silver.Cuenta; DimCliente, DimSucursal, DimMoneda
-- Marca agua  : GOLD_DimCuenta = último IdEjecucion de silver.Cuenta
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimCuenta
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimCuenta', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_DimCuenta');
        IF @Desde IS NULL THROW 50001, N'Falta la marca de agua GOLD_DimCuenta en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.Cuenta WHERE IdEjecucion > @Desde);
        SELECT @Extraidos = COUNT(*) FROM silver.Cuenta WHERE IdEjecucion > @Desde AND IdEjecucion <= @Hasta;

        SELECT s.IdCuenta, s.NumeroCuenta, c.ClienteKey, su.SucursalKey, m.MonedaKey,
               s.TipoCuenta, s.FechaApertura, s.Estado
          INTO #Origen
          FROM silver.Cuenta AS s
          JOIN gold.DimCliente  AS c  ON c.IdCliente = s.IdCliente
          JOIN gold.DimSucursal AS su ON su.CodigoSucursal = s.CodigoSucursal
          JOIN gold.DimMoneda   AS m  ON m.IdMoneda = s.IdMoneda
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;

        -- Si falta una dimensión no se avanza la marca: se aborta para no perder filas.
        IF @@ROWCOUNT <> @Extraidos
            THROW 50002, N'Faltan dimensiones relacionadas: cargue primero las dimensiones de las que depende.', 1;

        MERGE gold.DimCuenta AS d
        USING #Origen AS o
           ON d.IdCuenta = o.IdCuenta
        WHEN MATCHED AND EXISTS (SELECT o.NumeroCuenta, o.ClienteKey, o.SucursalKey, o.MonedaKey, o.TipoCuenta, o.FechaApertura, o.Estado
                                 EXCEPT
                                 SELECT d.NumeroCuenta, d.ClienteKey, d.SucursalKey, d.MonedaKey, d.TipoCuenta, d.FechaApertura, d.Estado) THEN
            UPDATE SET d.NumeroCuenta = o.NumeroCuenta, d.ClienteKey = o.ClienteKey, d.SucursalKey = o.SucursalKey, d.MonedaKey = o.MonedaKey, d.TipoCuenta = o.TipoCuenta, d.FechaApertura = o.FechaApertura, d.Estado = o.Estado,
                       d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (IdCuenta, NumeroCuenta, ClienteKey, SucursalKey, MonedaKey, TipoCuenta, FechaApertura, Estado, IdEjecucion)
            VALUES (o.IdCuenta, o.NumeroCuenta, o.ClienteKey, o.SucursalKey, o.MonedaKey, o.TipoCuenta, o.FechaApertura, o.Estado, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_DimCuenta';
        COMMIT;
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
