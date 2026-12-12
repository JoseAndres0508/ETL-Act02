-- =============================================================================
-- sql/04_gold/05_usp_Gold_DimCliente.sql
-- Responsable : Sebastián
-- Tarea       : S5  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Cargar gold.DimCliente de forma incremental (SCD1).
-- Depende de  : 00_ddl_gold.sql; silver.Cliente
-- Marca agua  : GOLD_DimCliente = último IdEjecucion de silver.Cliente
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE gold.usp_Gold_DimCliente
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'GOLD', N'gold.usp_Gold_DimCliente', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'GOLD_DimCliente');
        IF @Desde IS NULL THROW 50001, N'Falta la marca de agua GOLD_DimCliente en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(IdEjecucion), @Desde) FROM silver.Cliente WHERE IdEjecucion > @Desde);
        SELECT @Extraidos = COUNT(*) FROM silver.Cliente WHERE IdEjecucion > @Desde AND IdEjecucion <= @Hasta;

        SELECT s.IdCliente, s.Identificacion, s.Nombre, s.Apellido, s.Correo, s.Telefono, s.FechaNacimiento, s.FechaRegistro, s.Estado
          INTO #Origen
          FROM silver.Cliente AS s
         WHERE s.IdEjecucion > @Desde AND s.IdEjecucion <= @Hasta;

        MERGE gold.DimCliente AS d
        USING #Origen AS o
           ON d.IdCliente = o.IdCliente
        WHEN MATCHED AND EXISTS (SELECT o.Identificacion, o.Nombre, o.Apellido, o.Correo, o.Telefono, o.FechaNacimiento, o.FechaRegistro, o.Estado
                                 EXCEPT
                                 SELECT d.Identificacion, d.Nombre, d.Apellido, d.Correo, d.Telefono, d.FechaNacimiento, d.FechaRegistro, d.Estado) THEN
            UPDATE SET d.Identificacion = o.Identificacion, d.Nombre = o.Nombre, d.Apellido = o.Apellido, d.Correo = o.Correo, d.Telefono = o.Telefono, d.FechaNacimiento = o.FechaNacimiento, d.FechaRegistro = o.FechaRegistro, d.Estado = o.Estado,
                       d.IdEjecucion = @IdEjecucion, d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono, FechaNacimiento, FechaRegistro, Estado, IdEjecucion)
            VALUES (o.IdCliente, o.Identificacion, o.Nombre, o.Apellido, o.Correo, o.Telefono, o.FechaNacimiento, o.FechaRegistro, o.Estado, @IdEjecucion);
        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'GOLD_DimCliente';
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
