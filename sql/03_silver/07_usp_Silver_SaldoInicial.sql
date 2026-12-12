-- =============================================================================
-- sql/03_silver/07_usp_Silver_SaldoInicial.sql
-- Responsable : Sebastián
-- Tarea       : S4  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.SaldoInicial.
-- Depende de  : 00_ddl_silver.sql; bronze.SaldoInicial; silver Cuenta, Moneda
-- Reglas      : V01, V02, V03, V06, V10
-- Marca agua  : SILVER_SaldoInicial  (ctl.ControlCarga)
-- Esperado    : 296 filas
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_SaldoInicial
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_SaldoInicial', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'SILVER_SaldoInicial');
        IF @Desde IS NULL THROW 50001, N'Falta la marca de agua SILVER_SaldoInicial en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(BronzeId), @Desde) FROM bronze.SaldoInicial);

        SELECT @Extraidos = COUNT(*) FROM bronze.SaldoInicial WHERE BronzeId > @Desde AND BronzeId <= @Hasta;

        -- V02 y V03. De cada saldo queda la versión válida más reciente (V01).
        WITH Version AS
        (
            SELECT BronzeId, IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda,
                   ROW_NUMBER() OVER (PARTITION BY IdSaldoInicial ORDER BY BronzeId DESC) AS rn
              FROM bronze.SaldoInicial
             WHERE BronzeId > @Desde AND BronzeId <= @Hasta
               AND IdSaldoInicial IS NOT NULL
               AND SaldoInicial IS NOT NULL          -- V02
               AND FechaSaldoInicial IS NOT NULL     -- V03
        ),
        -- V01 (cuenta, fecha) repetido dentro del lote.
        Unico AS
        (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY IdCuenta, FechaSaldoInicial ORDER BY IdSaldoInicial) AS rnCta
              FROM Version
             WHERE rn = 1
        )
        SELECT IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda
          INTO #Validos
          FROM Unico AS u
         WHERE u.rnCta = 1
           AND NOT EXISTS (SELECT 1 FROM silver.SaldoInicial AS s
                            WHERE s.IdCuenta = u.IdCuenta AND s.FechaSaldoInicial = u.FechaSaldoInicial
                              AND s.IdSaldoInicial <> u.IdSaldoInicial)                            -- V01
           AND EXISTS (SELECT 1 FROM silver.Cuenta AS c WHERE c.IdCuenta = u.IdCuenta)              -- V06
           AND EXISTS (SELECT 1 FROM silver.Moneda AS m WHERE m.IdMoneda = u.IdMoneda);             -- V10

        MERGE silver.SaldoInicial AS d
        USING #Validos AS o
           ON d.IdSaldoInicial = o.IdSaldoInicial
        WHEN MATCHED THEN UPDATE SET
            d.IdCuenta = o.IdCuenta,
            d.FechaSaldoInicial = o.FechaSaldoInicial,
            d.SaldoInicial = o.SaldoInicial,
            d.IdMoneda = o.IdMoneda,
            d.IdEjecucion = @IdEjecucion,
            d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda, IdEjecucion)
            VALUES (o.IdSaldoInicial, o.IdCuenta, o.FechaSaldoInicial, o.SaldoInicial, o.IdMoneda, @IdEjecucion);

        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_SaldoInicial';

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
