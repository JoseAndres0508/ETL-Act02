
USE master;
GO

IF DB_ID(N'BFN_Medallion') IS NOT NULL
BEGIN
    ALTER DATABASE BFN_Medallion SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BFN_Medallion;
END;
GO

-- Verificación (esperado: BFN_Medallion = NULL, BFN_Operacional con valor)
SELECT DB_ID(N'BFN_Medallion') AS BFN_Medallion, DB_ID(N'BFN_Operacional') AS BFN_Operacional;
GO
