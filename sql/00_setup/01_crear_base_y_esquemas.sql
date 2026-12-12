
USE master;
GO

IF DB_ID(N'BFN_Medallion') IS NULL
    CREATE DATABASE BFN_Medallion;
GO

USE BFN_Medallion;
GO

-- bronze: crudo (append-only) · silver: limpio y validado · gold: modelo dimensional
-- ctl: marcas de agua y parámetros · aud: auditoría · etl: orquestadores
IF SCHEMA_ID(N'bronze') IS NULL EXEC (N'CREATE SCHEMA bronze');
IF SCHEMA_ID(N'silver') IS NULL EXEC (N'CREATE SCHEMA silver');
IF SCHEMA_ID(N'gold')   IS NULL EXEC (N'CREATE SCHEMA gold');
IF SCHEMA_ID(N'ctl')    IS NULL EXEC (N'CREATE SCHEMA ctl');
IF SCHEMA_ID(N'aud')    IS NULL EXEC (N'CREATE SCHEMA aud');
IF SCHEMA_ID(N'etl')    IS NULL EXEC (N'CREATE SCHEMA etl');
GO

-- Verificación (esperado: 6 esquemas)
SELECT name AS Esquema
FROM sys.schemas
WHERE name IN (N'bronze', N'silver', N'gold', N'ctl', N'aud', N'etl')
ORDER BY name;
GO
