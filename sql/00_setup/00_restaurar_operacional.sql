
USE master;
GO

-- >>> Cada integrante ajusta esta ruta a su copia del repositorio <<<
DECLARE @bak NVARCHAR(400) = N'C:\dev\base de datos\ETL-Act02\fuentes\BFN_Operacional.bak';

-- 1) Leer los nombres lógicos de los archivos del backup
DECLARE @files TABLE (
    LogicalName NVARCHAR(128), PhysicalName NVARCHAR(260), [Type] CHAR(1), FileGroupName NVARCHAR(128),
    Size NUMERIC(20,0), MaxSize NUMERIC(20,0), FileID BIGINT, CreateLSN NUMERIC(25,0), DropLSN NUMERIC(25,0),
    UniqueID UNIQUEIDENTIFIER, ReadOnlyLSN NUMERIC(25,0), ReadWriteLSN NUMERIC(25,0), BackupSizeInBytes BIGINT,
    SourceBlockSize INT, FileGroupID INT, LogGroupGUID UNIQUEIDENTIFIER, DifferentialBaseLSN NUMERIC(25,0),
    DifferentialBaseGUID UNIQUEIDENTIFIER, IsReadOnly BIT, IsPresent BIT, TDEThumbprint VARBINARY(32),
    SnapshotUrl NVARCHAR(360));
INSERT INTO @files EXEC (N'RESTORE FILELISTONLY FROM DISK = N''' + @bak + N'''');

DECLARE @mdf NVARCHAR(128) = (SELECT TOP 1 LogicalName FROM @files WHERE [Type] = 'D');
DECLARE @ldf NVARCHAR(128) = (SELECT TOP 1 LogicalName FROM @files WHERE [Type] = 'L');

-- 2) Rutas físicas de destino (carpetas por defecto de la instancia)
DECLARE @rutaMdf NVARCHAR(400) = CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS NVARCHAR(400)) + N'BFN_Operacional.mdf';
DECLARE @rutaLdf NVARCHAR(400) = CAST(SERVERPROPERTY('InstanceDefaultLogPath')  AS NVARCHAR(400)) + N'BFN_Operacional_log.ldf';

SELECT @mdf AS LogicoDatos, @ldf AS LogicoLog, @rutaMdf AS DestinoMdf, @rutaLdf AS DestinoLdf;

-- 3) Si ya existe, cerrar conexiones para poder reemplazarla (re-ejecutable)
IF DB_ID(N'BFN_Operacional') IS NOT NULL
    ALTER DATABASE BFN_Operacional SET SINGLE_USER WITH ROLLBACK IMMEDIATE;

-- 4) Restaurar
RESTORE DATABASE BFN_Operacional
FROM DISK = @bak
WITH MOVE @mdf TO @rutaMdf,
     MOVE @ldf TO @rutaLdf,
     REPLACE, STATS = 10;

ALTER DATABASE BFN_Operacional SET MULTI_USER;
GO

-- Verificación (esperado: Cliente 200, Cuenta 300, Moneda 4, TipoTransaccion 5, SaldoInicialCuenta 300, Transaccion 5 000)
SELECT N'Cliente'            AS Tabla, COUNT(*) AS Filas FROM BFN_Operacional.dbo.Cliente
UNION ALL SELECT N'Cuenta',             COUNT(*) FROM BFN_Operacional.dbo.Cuenta
UNION ALL SELECT N'Moneda',             COUNT(*) FROM BFN_Operacional.dbo.Moneda
UNION ALL SELECT N'TipoTransaccion',    COUNT(*) FROM BFN_Operacional.dbo.TipoTransaccion
UNION ALL SELECT N'SaldoInicialCuenta', COUNT(*) FROM BFN_Operacional.dbo.SaldoInicialCuenta
UNION ALL SELECT N'Transaccion',        COUNT(*) FROM BFN_Operacional.dbo.Transaccion;
GO
