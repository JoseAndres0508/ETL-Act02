# ETL Act02 · BFN en SQL puro con Carga Incremental y Arquitectura Medallion

Curso ISW-623 Bases de Datos Avanzadas · Repositorio: https://github.com/JoseAndres0508/ETL-Act02
Equipo: **Fabian**, **Sebastián** y **Josito** (coordinador)

> Este documento es el **contrato del equipo**: define qué se construye, cómo se llaman los objetos, qué reglas se validan y quién hace cada cosa.
> Se basa en el análisis del enunciado (`ISW623_Proyecto_01`) y del proyecto SSIS ya terminado en `C:\dev\ETLs` (21 paquetes `.dtsx`, 8 scripts SQL, README y `hallazgos_calidad.md`).

---

## 1. Alcance

| Se recrea | No se recrea |
|---|---|
| Extracción de las 3 fuentes (SQL Server, CSV, Excel) | Tabla y lógica de **registros rechazados** (`aud.RegistroRechazado`) |
| Validación y limpieza de datos (reglas V01–V15) | Paquetes SSIS (`.dtsx`), conexiones, `Project.params` |
| Transformaciones (conversión a CRC, 2 movimientos por transferencia, saldos mensuales) | |
| Carga de dimensiones y 3 hechos | |
| Auditoría de ejecuciones (fechas, extraídos, cargados, rechazados, estado) | |
| **Carga incremental** (nunca *full load* sobre las tablas de destino) | |
| Orquestación (maestros) | |

Todo se hace en **T-SQL puro** sobre SQL Server: tablas, procedimientos almacenados, `MERGE`/`INSERT…SELECT`, `BULK INSERT` y `OPENROWSET`. Sin SSIS, sin Python, sin herramientas externas.

> Sobre "rechazados": la validación **sí** se ejecuta (una fila inválida **no** entra a Silver/Gold), pero no se guarda el detalle de cada fila rechazada. Sí se conserva el **conteo** de rechazados en la auditoría (`Rechazados = Extraídos − Cargados`), porque el enunciado lo pide.

---

## 2. Qué hace el proyecto SSIS actual (resumen del análisis)

**Fuentes**

| Fuente | Contenido | Detalle relevante |
|---|---|---|
| `BFN_Operacional` (backup `.bak`) | Cliente (200), Cuenta (300), Moneda (4), TipoTransaccion (5), SaldoInicialCuenta (300), Transaccion (5 000) | `Transaccion.FechaTransaccion` es `varchar(30)` con formatos mezclados; hay datos sucios a propósito |
| `02_TipoCambio.csv` | 730 filas, USD y EUR, 2025-01-02 → 2026-01-01 | Separador `;`, UTF-8 con BOM, columnas `FechaTipoCambio;CodigoMoneda;TipoCambioCRC;Fuente;Referencia` |
| `03_Sucursales.xlsx` | Hoja `Sucursales`, 10 filas | `IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado` |

**Flujo SSIS**

```
ETL01 (8 paquetes): fuentes ──► stg.* (sin transformar) + ctl.ControlCarga + aud.EjecucionETL
ETL02 (9 paquetes): stg.*   ──► validar/limpiar ──► dimensiones ──► hechos (dw.*)
```

- **ETL01** copia las tablas tal cual a `stg`. Solo `Transaccion` era incremental (`WHERE IdTransaccion > UltimoId`, marca en `ctl.ControlCarga`); los catálogos se recargaban completos → **eso es lo que hay que cambiar**.
- **ETL02** aplica las reglas V01–V15, carga las dimensiones con *upsert* (inserta nuevas, actualiza las cambiadas), y calcula los hechos.
- `dw.usp_CompletarTipoCambio` rellena los días sin tasa con la del día anterior más cercano (o la siguiente si no hay anterior) y pone CRC = 1.
- `dw.usp_CargarFactSaldoCuenta` borraba y recalculaba **todos** los saldos → **también hay que hacerlo incremental**.

**Reglas de validación encontradas en los paquetes**

| Código | Regla |
|---|---|
| V01 | Registro duplicado (misma clave de negocio) |
| V02 | Monto / tipo de cambio / saldo nulo o ≤ 0 |
| V03 | Fecha nula |
| V04 | Campo obligatorio vacío |
| V05 | Tipo de transacción no existe |
| V06 | Cuenta no existe |
| V07 | Transferencia sin cuenta destino válida |
| V08 | Transferencia a la misma cuenta |
| V09 | Sucursal no existe |
| V10 | Moneda no existe |
| V11 | No hay tipo de cambio para la fecha |
| V12 | Naturaleza distinta de C o D |
| V13 | Identificación de cliente repetida |
| V14 | Cliente no existe |
| V15 | Fecha fuera del calendario de `DimFecha` |

(V16 se menciona en el README pero no aparece en ningún paquete.)

**Resultados que el SSIS produjo** (los usaremos como criterio de aceptación, ver sección 9)

| Tabla | Filas |
|---|---|
| DimCliente / DimCuenta / DimSaldoCuenta | 198 / 296 / 296 |
| DimMoneda / DimSucursal / DimTipoTransaccion / DimFecha | 4 / 10 / 5 / 1 096 |
| FactTipoCambio | 1 188 |
| FactTransaccion | 5 918 (4 922 ORIGEN + 996 DESTINO), 77 transacciones rechazadas |
| FactSaldoCuenta | 3 848 (296 cuentas × 13 meses) |

---

## 3. Arquitectura Medallion propuesta

```
 FUENTES                    BRONZE                    SILVER                       GOLD
 (sin tocar)                (crudo, histórico)        (limpio y validado)          (modelo dimensional)

 BFN_Operacional ─┐
   Cliente        │         bronze.Cliente            silver.Cliente               gold.DimCliente
   Cuenta         │         bronze.Cuenta             silver.Cuenta                gold.DimCuenta
   Moneda         ├──────►  bronze.Moneda     ─────►  silver.Moneda        ─────►  gold.DimMoneda
   TipoTransaccion│         bronze.TipoTransaccion    silver.TipoTransaccion       gold.DimTipoTransaccion
   SaldoInicial   │         bronze.SaldoInicial       silver.SaldoInicial          gold.DimSaldoCuenta
   Transaccion    │         bronze.Transaccion        silver.Transaccion           gold.FactTransaccion
 02_TipoCambio.csv┤         bronze.TipoCambio         silver.TipoCambioDiario      gold.FactTipoCambio
 03_Sucursales.xls┘         bronze.Sucursal           silver.Sucursal              gold.DimSucursal
                                                                                   gold.DimFecha
                                                                                   gold.FactSaldoCuenta
        ctl.* (marcas de agua / parámetros)      aud.EjecucionETL (auditoría de cada procedimiento)
        etl.usp_EjecutarBronze → etl.usp_EjecutarSilver → etl.usp_EjecutarGold   (etl.usp_EjecutarTodo)
```

| Capa | Rol | Qué contiene |
|---|---|---|
| **Bronze** | Copia fiel de la fuente, **solo se agregan filas** (append-only) | Datos tal como llegan (incluso sucios), con metadatos `IdEjecucion`, `FechaCarga`, `HashFila` |
| **Silver** | Datos **limpios, tipados, deduplicados y validados** (reglas V01–V15) | Una versión vigente por clave de negocio. Aquí se descartan las filas inválidas |
| **Gold** | Modelo **dimensional** (estrella) listo para análisis | Dimensiones con llave sustituta, hechos con CRC y saldos mensuales |

**Base de datos (decisión propuesta):** `BFN_Operacional` (fuente, restaurada del `.bak`) y **una sola base nueva `BFN_Medallion`** con los esquemas `bronze`, `silver`, `gold`, `ctl`, `aud` y `etl`.
Equivalencia con el enunciado: *Stage* = `bronze` + `silver`; *Data Warehouse* = `gold`.

---

## 4. Estrategia incremental (el corazón del cambio)

Ninguna tabla de destino se trunca ni se recarga completa. Cada carga lee una **marca de agua** de `ctl.ControlCarga` y solo procesa lo nuevo o lo que cambió.

| Capa / objeto | Técnica | Marca de agua / criterio |
|---|---|---|
| Bronze `Transaccion` | Marca de agua por ID | `IdTransaccion > UltimoValor` (igual que el SSIS) |
| Bronze `Cliente`, `Cuenta`, `Moneda`, `TipoTransaccion`, `SaldoInicial` | **Detección de cambios por hash** (la fuente no tiene fecha de modificación) | Se calcula `HASHBYTES('SHA2_256', …)` por fila; solo se inserta una versión nueva si la clave no existe o el hash cambió |
| Bronze `TipoCambio` (CSV) y `Sucursal` (Excel) | Archivo a tabla temporal → hash | Solo se agregan claves nuevas (`Fecha+Moneda` / `CodigoSucursal`) o versiones cambiadas |
| Silver (todas) | Marca de agua sobre Bronze | `BronzeId > UltimoValor` (solo filas bronze nuevas desde la última corrida) |
| Silver `TipoCambioDiario` | `MERGE` sobre una tabla diminuta (~1 200 filas) | Inserta días nuevos, actualiza solo los que cambian (p. ej. un día completado que luego trae tasa real) |
| Gold dimensiones | `MERGE` por clave de negocio (SCD tipo 1, como el SSIS) | Solo filas Silver con `IdEjecucion > UltimoValor` |
| Gold `FactTransaccion` | Marca de agua | `SilverTransaccionId > UltimoValor` + llave única `(IdTransaccion, TipoMovimiento)` como segunda defensa |
| Gold `FactSaldoCuenta` | **Recalculo parcial** | Solo las cuentas con movimientos nuevos (o meses nuevos), desde el **primer mes afectado** hacia adelante, porque el saldo inicial de cada mes es el final del anterior |

**Reglas de oro**

1. La marca de agua se actualiza **dentro de la misma transacción** que la carga. Si algo falla: `ROLLBACK` y la marca no se mueve.
2. Re-ejecutar sin datos nuevos debe dar **0 filas extraídas** y **0 cambios** (idempotencia).
3. Duplicados: se detectan **dentro del lote** (`ROW_NUMBER`) **y contra lo ya cargado** (`NOT EXISTS`), porque en incremental un duplicado puede llegar en otra corrida.
4. Una fila rechazada no se reintenta (igual que el SSIS: la marca de agua ya pasó).

---

## 5. Contrato de datos

### 5.1 Control y auditoría (`ctl`, `aud`)

```
ctl.ControlCarga ( Proceso NVARCHAR(50) PK, TablaDestino, UltimoValor BIGINT, FechaUltimaCarga, IdEjecucion )
ctl.Parametro    ( Nombre NVARCHAR(50) PK, Valor NVARCHAR(400) )   -- 'RutaFuentes' = C:\dev\ETL-Act02\fuentes (cada quien ajusta la suya)
aud.EjecucionETL ( IdEjecucion IDENTITY PK, Proceso, Paquete, FechaInicio, FechaFin,
                   RegistrosExtraidos, RegistrosCargados, RegistrosRechazados, Estado, MensajeError )
aud.usp_IniciarEjecucion    @Proceso, @Paquete, @IdEjecucion OUTPUT
aud.usp_FinalizarEjecucion  @IdEjecucion, @Extraidos, @Cargados, @Rechazados, @Estado, @Mensaje
```

`Proceso` ∈ {`BRONZE`, `SILVER`, `GOLD`}; `Paquete` = nombre del procedimiento (ej. `silver.usp_Silver_Cliente`).
Nombres de marca de agua en `ctl.ControlCarga`: `BRONZE_Transaccion`, `SILVER_Cliente`, `SILVER_Transaccion`, `GOLD_DimCliente`, `GOLD_FactTransaccion`, … (uno por procedimiento incremental).

### 5.2 Plantilla obligatoria de procedimiento (todos la usan)

```sql
CREATE OR ALTER PROCEDURE silver.usp_Silver_Cliente
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @IdEjecucion INT, @Extraidos INT = 0, @Cargados INT = 0;
    EXEC aud.usp_IniciarEjecucion N'SILVER', N'silver.usp_Silver_Cliente', @IdEjecucion OUTPUT;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @Desde BIGINT = (SELECT UltimoValor FROM ctl.ControlCarga WHERE Proceso = N'SILVER_Cliente');
        DECLARE @Hasta BIGINT = (SELECT ISNULL(MAX(BronzeId), @Desde) FROM bronze.Cliente);
        -- 1) lote nuevo: bronze.Cliente WHERE BronzeId > @Desde AND BronzeId <= @Hasta  → @Extraidos
        -- 2) validar y deduplicar (reglas V..)  → solo filas válidas
        -- 3) MERGE / INSERT en silver.Cliente   → @Cargados
        UPDATE ctl.ControlCarga SET UltimoValor = @Hasta, FechaUltimaCarga = SYSDATETIME(), IdEjecucion = @IdEjecucion
         WHERE Proceso = N'SILVER_Cliente';
        COMMIT;
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, @Cargados, @Extraidos - @Cargados, N'EXITOSO', NULL;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @Msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC aud.usp_FinalizarEjecucion @IdEjecucion, @Extraidos, 0, 0, N'FALLIDO', @Msg;
        THROW;
    END CATCH
END;
```

### 5.3 Bronze (8 tablas)

Todas llevan: `BronzeId BIGINT IDENTITY PK`, columnas de la fuente **sin transformar**, `HashFila BINARY(32)`, `IdEjecucion INT`, `FechaCarga DATETIME2(0)`.

| Tabla | Columnas de la fuente | Nota |
|---|---|---|
| `bronze.Cliente` | IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono, FechaNacimiento, FechaRegistro, Estado | hash |
| `bronze.Cuenta` | IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal, IdMoneda, TipoCuenta, FechaApertura, Estado | hash |
| `bronze.Moneda` | IdMoneda, CodigoISO, Nombre, EsBase | hash |
| `bronze.TipoTransaccion` | IdTipoTransaccion, Codigo, Nombre, RequiereDestino, NaturalezaOrigen, NaturalezaDestino | hash |
| `bronze.SaldoInicial` | IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda | hash |
| `bronze.Transaccion` | IdTransaccion, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal, IdTipoTransaccion, IdMoneda, **FechaTransaccion NVARCHAR(30) (texto crudo)**, FechaRegistro, Monto, Descripcion, NumeroReferencia, Estado | marca de agua por `IdTransaccion` |
| `bronze.TipoCambio` | FechaTipoCambio, CodigoMoneda, TipoCambioCRC, Fuente, Referencia, `ArchivoOrigen` | texto crudo; hash |
| `bronze.Sucursal` | IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado | hash |

> Diferencia con el SSIS: el SSIS convertía la fecha de transacción en ETL01. En Medallion Bronze es **crudo**, así que la conversión (`COALESCE(TRY_CONVERT(…,120), TRY_CONVERT(…,103))`) pasa a **Silver**.

### 5.4 Silver (8 tablas) y sus validaciones

Todas llevan `IdEjecucion` y `FechaActualizacion`. Se aplican `LTRIM/RTRIM`, `UPPER`/`LOWER` como en las consultas origen de ETL02. Solo entran filas que pasan **todas** las reglas.

| Tabla | Reglas (qué se descarta) |
|---|---|
| `silver.Moneda` | V01 `IdMoneda` repetido (queda la versión más reciente) · V04 `IdMoneda` o `CodigoISO` nulo/vacío |
| `silver.TipoTransaccion` | V01 · V04 `Codigo`, `RequiereDestino` o `NaturalezaOrigen` nulos · V12 naturaleza ≠ `C`/`D`, o destino requerido sin naturaleza válida |
| `silver.Sucursal` | V01 `CodigoSucursal` repetido (upper/trim) · V04 código o nombre vacío |
| `silver.TipoCambioDiario` | V01 (fecha+moneda) repetido · V03 fecha nula · V02 tasa nula o ≤ 0 · V10 moneda no existe · V15 fecha fuera de 2024-01-01…2026-12-31. **Luego completa** el calendario diario: CRC = 1 todos los días; USD/EUR sin tasa toman la del día anterior más cercano (o la siguiente si no hay anterior). Rango: 1-ene del año mínimo → fin de mes de la fecha máxima del CSV (2025-01-01 → 2026-01-31 = 396 días × 3 monedas = 1 188) |
| `silver.Cliente` | V01 `IdCliente` repetido · V04 identificación vacía/nula o nombre nulo · V13 identificación repetida |
| `silver.Cuenta` | V01 `IdCuenta` o `NumeroCuenta` repetido · V04 `NumeroCuenta`, `IdCliente`, `IdMoneda` o `CodigoSucursal` nulos · V14 cliente no existe en `silver.Cliente` · V09 sucursal no existe · V10 moneda no existe |
| `silver.SaldoInicial` | V01 `IdSaldoInicial` repetido o `(IdCuenta, FechaSaldoInicial)` repetido · V02 saldo nulo · V03 fecha nula · V06 cuenta no existe · V10 moneda no existe |
| `silver.Transaccion` | Orden de evaluación: V01 referencia repetida (`NumeroReferencia` trim) o `IdTransaccion` repetido (se conserva la primera) · V02 monto nulo/≤ 0 · V03 fecha nula (ya convertida) · V04 nulos en `IdCuentaOrigen`, `IdTipoTransaccion`, `IdMoneda`, `NumeroReferencia`, `Estado` · V05 tipo no existe · V06 cuenta origen no existe · V07 tipo requiere destino y la cuenta destino no existe/es nula · V08 origen = destino · V09 sucursal no existe · V10 moneda no existe · V11 no hay tasa para (fecha, moneda) en `silver.TipoCambioDiario`. Lleva `SilverTransaccionId BIGINT IDENTITY` (marca de agua hacia Gold) |

Orden obligatorio de carga en Silver (por dependencias): `Moneda → TipoTransaccion → Sucursal → TipoCambioDiario → Cliente → Cuenta → SaldoInicial → Transaccion`.

### 5.5 Gold (modelo estrella)

Se reutiliza el DDL de `sql/03_dw.sql` del proyecto SSIS cambiando el esquema `dw` → `gold`:

- Dimensiones: `DimFecha` (2024-01-01 a 2026-12-31 = 1 096 días), `DimMoneda`, `DimSucursal`, `DimTipoTransaccion`, `DimCliente`, `DimCuenta`, `DimSaldoCuenta`.
- Hechos: `FactTipoCambio` (PK fecha+moneda), `FactTransaccion` (UQ `IdTransaccion + TipoMovimiento`), `FactSaldoCuenta` (UQ `CuentaKey + AnioMes`).
- Reglas de negocio ya definidas por el enunciado:
  - `FactTransaccion`: una transferencia genera **2 filas** (ORIGEN y DESTINO); `MontoCRC = ROUND(Monto × TipoCambio del día, 2)`; `MontoConSigno` = +monto si naturaleza `C`, −monto si `D`; se conserva la moneda original.
  - `FactSaldoCuenta`: solo `Estado = 'A'`; saldo inicial del primer mes = saldo inicial de la cuenta; el de los meses siguientes = saldo final del mes anterior; valores en CRC con el tipo de cambio del **último día del mes**. Si la moneda del movimiento ≠ moneda de la cuenta se convierte con `MontoCRC / TC de la cuenta`.
- Orden de carga Gold: `DimFecha → DimMoneda → DimSucursal → DimTipoTransaccion → DimCliente → DimCuenta → DimSaldoCuenta → FactTipoCambio → FactTransaccion → FactSaldoCuenta`.

---

## 6. Estructura del repositorio y trabajo con Git

```
ETL-Act02/
├─ README.md                      (cómo ejecutar, en orden)
├─ fuentes/                       BFN_Operacional.bak, 02_TipoCambio.csv, 03_Sucursales.xlsx
├─ sql/
│  ├─ 00_setup/                   restaurar Operacional, crear BFN_Medallion y esquemas, reiniciar
│  ├─ 01_control/                 ctl.* y aud.* (tablas y procedimientos)
│  ├─ 02_bronze/                  ddl_bronze.sql + usp_Bronze_*.sql
│  ├─ 03_silver/                  ddl_silver.sql + usp_Silver_*.sql
│  ├─ 04_gold/                    ddl_gold.sql + usp_Gold_*.sql
│  ├─ 05_orquestacion/            etl.usp_EjecutarBronze / Silver / Gold / Todo
│  └─ 06_pruebas/                 perfilado, aceptación, prueba incremental
├─ docs/                          arquitectura, modelo dimensional, documento técnico, evidencias/
└─ REPARTO_TRABAJO.md             (este documento)
```

- Todo el trabajo se hace directamente sobre `main`, sin ramas ni Pull Requests.
- Antes de empezar a trabajar y antes de cada push: `git pull --rebase origin main` (evita commits de merge y conflictos innecesarios).
- **Commits atómicos:** un commit = un cambio lógico y completo (un procedimiento, un DDL, un documento). Nada de commits que mezclen capas o personas.
- **Conventional Commits en español:** `tipo(alcance): descripción` en minúscula, en infinitivo o presente, sin punto final.
  - Tipos: `feat` (objeto o procedimiento nuevo), `fix` (corrección), `docs`, `test`, `refactor`, `chore`.
  - Alcances: `setup`, `ctl`, `aud`, `bronze`, `silver`, `gold`, `etl`, `pruebas`, `docs`.
  - Ejemplos: `feat(bronze): agrega carga incremental de transacciones por marca de agua` · `feat(silver): valida cuentas con reglas V14, V09 y V10` · `fix(gold): corrige signo de MontoCRC en movimientos de débito` · `test(pruebas): agrega prueba de re-ejecución sin duplicados` · `docs(readme): actualiza orden de ejecución`.
- Para revisar el trabajo de otro, se hace después del push (`git pull` y ejecutar su script); si algo falla, se avisa y quien lo escribió lo corrige con un commit `fix`.
- **Nombres de objetos:** procedimientos `<esquema>.usp_<Capa>_<Objeto>` (ej. `bronze.usp_Bronze_Cliente`, `silver.usp_Silver_Cuenta`, `gold.usp_Gold_DimCliente`); orquestadores `etl.usp_Ejecutar<Capa>`.
- **Nombres de archivos:** `NN_usp_<Capa>_<Objeto>.sql`. El prefijo numérico es el **orden de ejecución** dentro de la carpeta (`00_ddl_*` siempre primero). Los archivos ya existen con encabezado (responsable, tarea, reglas, marca de agua, filas esperadas); solo hay que completar el `TODO`.
- Cada script se puede **re-ejecutar sin error** (`CREATE OR ALTER`, `IF OBJECT_ID … IS NULL`).
- La ruta de las fuentes **no se escribe fija** en los procedimientos: se lee de `ctl.Parametro` (`RutaFuentes`); cada integrante ajusta la suya.

---

## 7. Reparto de trabajo

### Resumen

| | **Fabian** | **Sebastián** | **Josito** |
|---|---|---|---|
| Rol | Ingesta y datos de referencia | Clientes, cuentas y saldos | Núcleo transaccional y plataforma |
| Bronze | Las 8 cargas | — | — |
| Silver | Moneda, TipoTransaccion, Sucursal, TipoCambioDiario | Cliente, Cuenta, SaldoInicial | **Transaccion** |
| Gold | DimMoneda, DimSucursal, DimTipoTransaccion, FactTipoCambio | DimCliente, DimCuenta, DimSaldoCuenta, **FactSaldoCuenta** | DimFecha, **FactTransaccion** |
| Plataforma | DDL Bronze | DDL Silver y Gold | Repo, BD, `ctl`/`aud`, orquestadores |
| Documentación | Perfilado de calidad, diagrama de arquitectura | Diagrama dimensional, pruebas y evidencias | Documento técnico, integración, defensa |
| Peso aproximado | ≈ 33 % | ≈ 33 % | ≈ 33 % |

Peso de cada tarea (1 = simple, 2 = media, 3–5 = compleja/difícil): Fabian = 21 · Sebastián = 22 · Josito = 20, más la coordinación e integración final (que no se pesa pero recae en él).

---

### 7.1 Fabian — Ingesta y datos de referencia (= 21)

**Responsabilidad:** que todo dato de las 3 fuentes llegue a Bronze de forma incremental, y que los catálogos y el tipo de cambio queden listos en Silver y Gold.

| ID | Tarea | Peso | Entregable (archivo) | Listo cuando… |
|---|---|---|---|---|
| F1 | DDL de las 8 tablas Bronze con columnas de metadatos | 1 | `sql/02_bronze/ddl_bronze.sql` | Se crean sin error, re-ejecutables |
| F2 | Cargas Bronze de catálogos con **hash**: `usp_Bronze_Moneda`, `_TipoTransaccion`, `_Cliente`, `_Cuenta`, `_SaldoInicial` (3-part names `BFN_Operacional.dbo.*`) | 3 | `usp_Bronze_*.sql` | 1ª corrida carga todo; 2ª corrida: 0 filas; si se modifica un cliente en la fuente, se agrega **solo esa** versión |
| F3 | `usp_Bronze_Transaccion` con marca de agua `IdTransaccion > UltimoValor` | 2 | `usp_Bronze_Transaccion.sql` | **4 999** filas la 1ª vez (el registro 111, sin `IdTransaccion`, no se extrae, igual que el SSIS); 0 la 2ª |
| F4 | `usp_Bronze_TipoCambio`: `BULK INSERT` del CSV (`;`, `CODEPAGE='65001'`, `FIRSTROW=2`) a tabla temporal y luego inserción incremental por hash. Ruta dinámica desde `ctl.Parametro` | 2 | `usp_Bronze_TipoCambio.sql` | 730 filas la 1ª vez; 0 la 2ª; si se agrega una fila al CSV entra solo esa |
| F5 | `usp_Bronze_Sucursal`: leer el Excel con `OPENROWSET('Microsoft.ACE.OLEDB.12.0', …, 'SELECT * FROM [Sucursales$]')` (requiere *Ad Hoc Distributed Queries* y el Access Database Engine x64, que ya está instalado por el SSIS). **Plan B documentado** si el servidor no lo permite: script de carga con `INSERT … VALUES` generado de las 10 filas | 2 | `usp_Bronze_Sucursal.sql` | 10 filas la 1ª vez; 0 la 2ª |
| F6 | Silver: `usp_Silver_Moneda`, `usp_Silver_TipoTransaccion`, `usp_Silver_Sucursal` con sus reglas (sección 5.4) | 3 | `03_silver/usp_Silver_*.sql` | 4 / 5 / 10 filas |
| F7 | Silver: `usp_Silver_TipoCambioDiario` (validar + **completar calendario** + `MERGE`) | 3 | `usp_Silver_TipoCambioDiario.sql` | 1 188 filas (396 días × 3 monedas); CRC = 1 siempre |
| F8 | Gold: `usp_Gold_DimMoneda`, `_DimSucursal`, `_DimTipoTransaccion` (`MERGE` SCD1) | 2 | `04_gold/usp_Gold_Dim*.sql` | 4 / 10 / 5 filas, re-ejecución sin cambios |
| F9 | Gold: `usp_Gold_FactTipoCambio` (desde `silver.TipoCambioDiario`, convierte fecha a `FechaKey`) | 1 | `usp_Gold_FactTipoCambio.sql` | 1 188 filas |
| F10 | Perfilado de calidad adaptado (`06_pruebas/perfilado.sql`) y **diagrama de arquitectura** del ETL (Bronze→Silver→Gold) | 2 | `06_pruebas/perfilado.sql`, `docs/arquitectura.png` + `.drawio` | Las consultas reproducen los hallazgos de `hallazgos_calidad.md`; el diagrama muestra fuentes, capas, `ctl`, `aud` y orquestadores |

**Evidencia que debe capturar:** corrida inicial y re-ejecución de las 5 cargas Bronze de su responsabilidad + F4/F5 con un archivo modificado.

---

### 7.2 Sebastián — Clientes, cuentas y saldos (= 22)

**Responsabilidad:** todo el dominio de cliente/cuenta/saldo, el hecho de saldos mensuales (la pieza incremental más delicada) y la validación global del equipo.

| ID | Tarea | Peso | Entregable | Listo cuando… |
|---|---|---|---|---|
| S1 | DDL de Silver (8 tablas) y Gold (10 tablas, adaptando `sql/03_dw.sql` del SSIS: esquema `gold`, columna `IdEjecucion`) | 2 | `03_silver/ddl_silver.sql`, `04_gold/ddl_gold.sql` | Se crean sin error, re-ejecutables, con PK/UQ/FK |
| S2 | Silver: `usp_Silver_Cliente` (V01, V04, V13 contra lo ya cargado y dentro del lote) | 2 | `usp_Silver_Cliente.sql` | **198** clientes; los clientes 5 y 15 no entran |
| S3 | Silver: `usp_Silver_Cuenta` (V01, V04, V14, V09, V10) | 2 | `usp_Silver_Cuenta.sql` | **296** cuentas (las 4 de los clientes 5 y 15 no entran) |
| S4 | Silver: `usp_Silver_SaldoInicial` (V01, V02, V03, V06, V10) | 2 | `usp_Silver_SaldoInicial.sql` | **296** saldos |
| S5 | Gold: `usp_Gold_DimCliente`, `_DimCuenta` (resuelve `ClienteKey`, `SucursalKey`, `MonedaKey`), `_DimSaldoCuenta` | 4 | `usp_Gold_Dim*.sql` | 198 / 296 / 296; si cambia el correo de un cliente se actualiza solo esa fila |
| S6 | Gold: `usp_Gold_FactSaldoCuenta` **incremental**: detecta cuentas afectadas (movimientos nuevos con `Estado='A'` o meses nuevos), borra y recalcula solo desde su primer mes afectado, tomando como apertura el saldo final del mes anterior | 5 | `usp_Gold_FactSaldoCuenta.sql` | **3 848** filas la 1ª vez; con 3 transacciones nuevas solo se tocan las cuentas involucradas; los saldos coinciden con un recálculo total de control |
| S7 | Diagrama del modelo dimensional | 2 | `docs/modelo_dw.png` + `.drawio` | Muestra 7 dimensiones, 3 hechos, llaves y cardinalidad |
| S8 | Pruebas de aceptación y evidencias globales (`06_pruebas/aceptacion.sql`, `incremental.sql`) y carpeta `docs/evidencias/` | 3 | scripts + capturas numeradas | Todos los conteos de la sección 9 se cumplen; prueba incremental documentada |

**Nota técnica para S6:** el recalculo total (como hacía el SSIS) sirve como **oráculo de prueba**: se compara contra el resultado incremental, pero **nunca** se usa en el flujo normal.

---

### 7.3 Josito — Núcleo transaccional y plataforma (= 20 + coordinación)

**Responsabilidad:** dejar lista la plataforma que usan los demás (BD, control, auditoría), la parte más compleja del negocio (transacciones) y la integración final.

| ID | Tarea | Peso | Entregable | Listo cuando… |
|---|---|---|---|---|
| J1 | Repo: estructura de carpetas, README de ejecución, convenciones de commits | 1 | repo | Los 3 pueden clonar y trabajar |
| J2 | Scripts de setup: restaurar `BFN_Operacional` (adaptar `00a_restaurar_operacional.sql`), crear `BFN_Medallion` y esquemas, `99_reiniciar.sql` | 1 | `sql/00_setup/*.sql` | Setup completo en < 2 minutos y re-ejecutable |
| J3 | Control y auditoría: `ctl.ControlCarga`, `ctl.Parametro`, `aud.EjecucionETL`, `aud.usp_IniciarEjecucion/FinalizarEjecucion` (con `@Rechazados`) y **siembra** de una fila de marca de agua por proceso | 2 | `sql/01_control/*.sql` | Plantilla de la sección 5.2 funciona de punta a punta con un procedimiento de prueba |
| J4 | DimFecha: `gold.usp_Gold_DimFecha` (1 096 días, idioma español como en el SSIS) | 1 | `usp_Gold_DimFecha.sql` | 1 096 filas; re-ejecución no duplica |
| J5 | Silver: `usp_Silver_Transaccion` — conversión de fecha (`TRY_CONVERT` 120 → 103), 11 reglas V01–V11, deduplicación por referencia **y** por `IdTransaccion` dentro del lote y contra lo ya cargado, marca de agua por `BronzeId` | 4 | `usp_Silver_Transaccion.sql` | **4 922** transacciones válidas, 77 descartadas (ver tabla de la sección 9) |
| J6 | Gold: `usp_Gold_FactTransaccion` — genera ORIGEN y, si el tipo requiere destino, DESTINO; naturalezas C/D; `MontoCRC` con la tasa del día; marca de agua por `SilverTransaccionId` + guardia `NOT EXISTS` | 4 | `usp_Gold_FactTransaccion.sql` | **5 918** filas (4 922 ORIGEN + 996 DESTINO); 2ª corrida: 0 |
| J7 | Orquestadores: `etl.usp_EjecutarBronze`, `etl.usp_EjecutarSilver`, `etl.usp_EjecutarGold`, `etl.usp_EjecutarTodo` en el orden de la sección 5 (si un paso falla, se detiene y queda en auditoría) | 2 | `sql/05_orquestacion/*.sql` | `EXEC etl.usp_EjecutarTodo` corre todo; se puede ejecutar cada capa por separado |
| J8 | Documento técnico final (arquitectura, procesos, transformaciones, validaciones, pruebas) consolidando lo de los tres | 3 | `docs/Documento_Tecnico.docx` + `.pdf` | Incluye los diagramas y las evidencias |
| J9 | Integración: revisión del trabajo de los demás, corrida completa desde cero (`99_reiniciar` → todo), ensayo de defensa | 2 | — | Pasa la lista de la sección 9 |

---

## 8. Dependencias y orden de trabajo

```
Fase 0  Reunión de arranque (los 3): leer este documento, fijar nombres y convenciones de commits
Fase 1  Fundación (en paralelo)
          Josito:   J1, J2, J3            ── desbloquea a los demás (BD, ctl, aud)
          Fabian:   F1 (DDL Bronze)
          Sebastián: S1 (DDL Silver y Gold)
Fase 2  Bronze y catálogos
          Fabian:   F2, F3, F4, F5        ── Bronze completo
          Sebastián: S2 (Cliente)         ── necesita bronze.Cliente (F2)
Fase 3  Silver y dimensiones
          Fabian:   F6, F7, F8
          Sebastián: S3, S4, S5 (depende de F6 Sucursal/Moneda y de J4)
          Josito:   J4, J5                ── J5 necesita Silver de catálogos y TipoCambioDiario (F6, F7) y Silver Cuenta (S3)
Fase 4  Hechos
          Fabian:   F9
          Josito:   J6, J7
          Sebastián: S6 (necesita FactTransaccion de J6)
Fase 5  Cierre
          Sebastián: S8 (pruebas y evidencias)   Josito: J8, J9   Fabian: F10   Sebastián: S7
```

**Cómo no bloquearse:** mientras llega el trabajo del compañero, cada quien puede escribir y probar sus procedimientos con datos de prueba en su propia copia de la BD (las tablas ya existen desde la Fase 1).
**Puntos de sincronización (reunión corta):** fin de Fase 1, fin de Fase 3 y antes de la corrida completa de Fase 5.

---

## 9. Plan de pruebas y criterios de aceptación

La solución SQL debe reproducir los resultados del proyecto SSIS.

### 9.1 Carga inicial (desde cero)

| Objeto | Esperado |
|---|---|
| bronze: Cliente / Cuenta / Moneda / TipoTransaccion / SaldoInicial / Transaccion / TipoCambio / Sucursal | 200 / 300 / 4 / 5 / 300 / **4 999** (de 5 000 en origen; el registro 111 sin Id no se extrae) / 730 / 10 |
| silver.Cliente / Cuenta / SaldoInicial | 198 / 296 / 296 |
| silver.Moneda / TipoTransaccion / Sucursal | 4 / 5 / 10 |
| silver.TipoCambioDiario | 1 188 |
| silver.Transaccion | 4 922 válidas de 4 999 extraídas (77 descartadas) |
| gold.DimFecha | 1 096 |
| gold.FactTipoCambio | 1 188 |
| gold.FactTransaccion | 5 918 (4 922 ORIGEN + 996 DESTINO) |
| gold.FactSaldoCuenta | 3 848 (296 cuentas × 13 meses) |

**Descartes esperados en transacciones** (sirven para comprobar la lógica, aunque no se guarden): V01 = 1 · V02 = 2 · V03 = 1 · V04 = 1 · V06 = 67 · V07 = 1 · V08 = 1 · V09 = 1 · V11 = 2 → **77**.

### 9.2 Re-ejecución sin duplicados

- Ejecutar `etl.usp_EjecutarTodo` por segunda vez sin tocar nada: **todos** los procedimientos reportan 0 extraídos / 0 cargados y los conteos no cambian.
- Consultas de duplicados (deben dar 0 filas): `FactTransaccion (IdTransaccion, TipoMovimiento)`, `DimCliente (IdCliente)`, `DimCuenta (IdCuenta)`, `FactSaldoCuenta (CuentaKey, AnioMes)`.

### 9.3 Carga incremental (la prueba que más pesa en la defensa)

1. Anotar conteos.
2. Insertar 3 transacciones nuevas en `BFN_Operacional` (2 transferencias y 1 depósito, como `06_pruebas.sql` del SSIS).
3. Ejecutar `etl.usp_EjecutarTodo`.
4. Esperado: Bronze +3, Silver +3, Gold `FactTransaccion` **+5** (2 transferencias × 2 + 1 depósito), `FactSaldoCuenta` recalculado **solo** para las cuentas involucradas, marcas de agua avanzadas, auditoría con 3 extraídos en los pasos de transacción.
5. Cambiar el teléfono de un cliente en la fuente → solo esa fila nueva en `bronze.Cliente` y solo esa fila actualizada en `gold.DimCliente`.
6. Agregar una fila nueva al CSV de tipo de cambio → entra solo esa fila en Bronze.

### 9.4 Comparación de saldos
`FactSaldoCuenta` incremental vs recálculo total de control: **0 diferencias**.

---

## 10. Entregables del enunciado ↔ responsable

| # | Entregable (puntos) | Cómo se cubre | Responsable |
|---|---|---|---|
| 1 | Script SQL de creación de BD y tablas (5) | `00_setup`, `ddl_bronze/silver/gold` | Josito (J2) + Fabian (F1) + Sebastián (S1) |
| 2 | Diagrama de arquitectura ETL (5) | `docs/arquitectura` | Fabian (F10) |
| 3 | Diagrama del modelo dimensional (5) | `docs/modelo_dw` | Sebastián (S7) |
| 4 | Proyecto ETL con ambos procesos (25) | Procedimientos Bronze → Silver → Gold + orquestadores (reemplaza a los paquetes SSIS) | Los 3 (ver sección 7) |
| 5 | Control de errores y auditoría (5) | `aud.*` + `TRY/CATCH` en cada procedimiento | Josito (J3) |
| 6 | Evidencia de cargas iniciales e incrementales (2.5) | `docs/evidencias/` | Sebastián (S8), con capturas de Fabian y Josito |
| 7 | Documento técnico (2.5) | `docs/Documento_Tecnico` | Josito (J8) |
| 8 | **Defensa (50)** | Ver abajo | Los 3 |

**Defensa (50 pts, la mitad de la nota):** cada integrante debe poder explicar **todo** el flujo, no solo su parte.
- Cada uno presenta su capa y los otros dos le hacen preguntas cruzadas.
- Preguntas que hay que saber contestar: ¿por qué Bronze es crudo? ¿cómo se evita el *full load*? ¿qué pasa si el proceso falla a la mitad? ¿cómo se detectan cambios si la fuente no tiene fecha de modificación? ¿cómo se recalculan los saldos sin recargar todo? ¿por qué la re-ejecución no duplica? ¿cómo se convierten las transferencias en 2 movimientos?
- Ensayo completo con la demo (`99_reiniciar` → carga inicial → re-ejecución → incremental) antes del día de la defensa.

---

## 11. Riesgos y decisiones abiertas

| Tema | Detalle | Propuesta |
|---|---|---|
| `OPENROWSET` para Excel | Puede estar deshabilitado o faltar el proveedor ACE en alguna máquina | Plan B de F5 (carga con `INSERT … VALUES`); habilitar con `sp_configure 'Ad Hoc Distributed Queries'` |
| `BULK INSERT` y permisos | El servicio de SQL Server debe poder leer la carpeta de `fuentes` (en LocalDB, la cuenta del usuario) | Ruta en `ctl.Parametro`; probar en las 3 máquinas en Fase 1 |
| Fechas con formato `12-30-2025` | El SSIS no las convertía (queda NULL y se rechaza por V03). Agregar el formato 110 las rescataría pero **cambiaría los conteos esperados** | Mantener el comportamiento del SSIS para poder comparar; discutirlo en la defensa como mejora |
| Dimensión que llega tarde | Si una transacción llega antes que su cuenta, se descarta y no se reintenta (la marca de agua ya pasó), igual que en el SSIS | Documentarlo como limitación conocida |
| Cliente válido que luego se vuelve inválido | Una nueva versión inválida se ignora y se conserva la última versión válida | Documentarlo |
| Tasas tardías en `FactSaldoCuenta` | Si llega una tasa real que reemplaza una tasa completada de un cierre de mes ya calculado, ese saldo CRC no se recalcula solo | Incluir en S6 la opción de recalcular los meses cuyo `TipoCambioCierre` cambió |
| Alcance vs enunciado original | El enunciado del curso pide SSIS y el entregable 4 es el proyecto SSIS | Confirmar con el profesor que para esta actividad (ETL-Act02) se acepta la versión en SQL puro |
| Una sola BD vs Stage y DW separadas | Se propuso `BFN_Medallion` por simplicidad (sin consultas entre bases) | Si el profesor exige dos bases, basta con renombrar: `bronze`+`silver` → `BFN_Stage`, `gold` → `BFN_DW` |
