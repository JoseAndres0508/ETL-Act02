-- =============================================================================
-- sql/03_silver/05_usp_Silver_Cliente.sql
-- Responsable : Sebastián
-- Tarea       : S2  (ver REPARTO_TRABAJO.md)
-- Objetivo    : Limpiar y validar silver.Cliente.
-- Depende de  : 00_ddl_silver.sql; bronze.Cliente; ctl y aud
-- Reglas      : V01, V04, V13
-- Marca agua  : SILVER_Cliente  (ctl.ControlCarga)
-- Esperado    : 198 filas (los clientes 5 y 15 no entran)
-- =============================================================================
USE BFN_Medallion;
GO

CREATE OR ALTER PROCEDURE silver.usp_Silver_Cliente
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0, @Rechazados INT;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_Cliente', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;

        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WITH (UPDLOCK) WHERE Proceso = N'SILVER_Cliente');
        IF @Desde IS NULL THROW 50001, N'Falta la marca de agua SILVER_Cliente en ctl.ControlCarga.', 1;
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(BronzeId), @Desde) FROM bronze.Cliente);

        SELECT @Extraidos = COUNT(*) FROM bronze.Cliente WHERE BronzeId > @Desde AND BronzeId <= @Hasta;

        -- Limpieza y V04. De cada cliente queda la versión válida más reciente (V01).
        WITH Limpio AS
        (
            SELECT BronzeId, IdCliente,
                   NULLIF(LTRIM(RTRIM(Identificacion)), N'') AS Identificacion,
                   NULLIF(LTRIM(RTRIM(Nombre)), N'')         AS Nombre,
                   NULLIF(LTRIM(RTRIM(Apellido)), N'')       AS Apellido,
                   NULLIF(LOWER(LTRIM(RTRIM(Correo))), N'')  AS Correo,
                   NULLIF(LTRIM(RTRIM(Telefono)), N'')       AS Telefono,
                   FechaNacimiento, FechaRegistro,
                   UPPER(LTRIM(RTRIM(Estado)))               AS Estado
              FROM bronze.Cliente
             WHERE BronzeId > @Desde AND BronzeId <= @Hasta
        ),
        Version AS
        (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY IdCliente ORDER BY BronzeId DESC) AS rn
              FROM Limpio
             WHERE IdCliente IS NOT NULL AND Identificacion IS NOT NULL AND Nombre IS NOT NULL
        ),
        -- V13 dentro del lote: gana el IdCliente menor.
        Unico AS
        (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY Identificacion ORDER BY IdCliente) AS rnIdent
              FROM Version
             WHERE rn = 1
        )
        SELECT IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono, FechaNacimiento, FechaRegistro, Estado
          INTO #Validos
          FROM Unico AS u
         WHERE u.rnIdent = 1
           -- V13 contra lo ya cargado.
           AND NOT EXISTS (SELECT 1 FROM silver.Cliente AS s
                            WHERE s.Identificacion = u.Identificacion AND s.IdCliente <> u.IdCliente);

        MERGE silver.Cliente AS d
        USING #Validos AS o
           ON d.IdCliente = o.IdCliente
        WHEN MATCHED THEN UPDATE SET
            d.Identificacion = o.Identificacion,
            d.Nombre = o.Nombre,
            d.Apellido = o.Apellido,
            d.Correo = o.Correo,
            d.Telefono = o.Telefono,
            d.FechaNacimiento = o.FechaNacimiento,
            d.FechaRegistro = o.FechaRegistro,
            d.Estado = o.Estado,
            d.IdEjecucion = @IdEjecucion,
            d.FechaActualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono, FechaNacimiento, FechaRegistro, Estado, IdEjecucion)
            VALUES (o.IdCliente, o.Identificacion, o.Nombre, o.Apellido, o.Correo, o.Telefono, o.FechaNacimiento, o.FechaRegistro, o.Estado, @IdEjecucion);

        SET @Cargados = @@ROWCOUNT;

        UPDATE ctl.ControlCarga
           SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_Cliente';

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
