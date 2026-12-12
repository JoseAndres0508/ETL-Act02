# Fuentes de datos

- `BFN_Operacional.bak` — backup de la base operacional (se restaura con `sql/00_setup/00_restaurar_operacional.sql`).
- `02_TipoCambio.csv` — tipos de cambio USD y EUR (separador `;`, UTF-8 con BOM).
- `03_Sucursales.xlsx` — catálogo de sucursales (hoja `Sucursales`).

La carpeta debe ser legible por el servicio de SQL Server. Ruta configurable en `ctl.Parametro` (`RutaFuentes`).
