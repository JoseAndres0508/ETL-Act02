# ETL-Act02 · Banco Financiero Nacional (BFN)

Curso ISW-623 Bases de Datos Avanzadas · Ingeniería del Software · Universidad Técnica Nacional

Solución ETL **en SQL puro (T-SQL, sin SSIS)** que integra la información del BFN en un Data Warehouse dimensional, usando **carga incremental** (no *full load*) y **arquitectura Medallion** (Bronze → Silver → Gold).

Es la versión en SQL del Proyecto 01 que ya se resolvió con SSIS (`JoseAndres0508/ETLs`). Los resultados deben coincidir con los de esa versión.

## Equipo

| Integrante | Responsabilidad principal |
|---|---|
| Fabian | Ingesta (Bronze) y datos de referencia: monedas, tipos de transacción, sucursales y tipo de cambio |
| Sebastián | Clientes, cuentas y saldos, incluido el saldo mensual incremental; pruebas y evidencias |
| Josito | Plataforma (BD, control, auditoría, orquestación) y núcleo transaccional; documento técnico |

El detalle de tareas, pesos y entregables está en [`REPARTO_TRABAJO.md`](REPARTO_TRABAJO.md).

## Fuentes de datos

| Fuente | Contenido |
|---|---|
| `BFN_Operacional` (backup `.bak`) | Cliente, Cuenta, Moneda, TipoTransaccion, SaldoInicialCuenta, Transaccion |
| `02_TipoCambio.csv` | Tipos de cambio USD y EUR contra CRC (separador `;`, UTF-8) |
| `03_Sucursales.xlsx` | Catálogo de 10 sucursales (hoja `Sucursales`) |

## Arquitectura

```
Fuentes ──► BRONZE (crudo, solo se agrega) ──► SILVER (limpio y validado) ──► GOLD (modelo estrella)
            bronze.*                           silver.*                        gold.*

            ctl.*  marcas de agua y parámetros      aud.*  auditoría de cada ejecución
            etl.usp_EjecutarBronze → etl.usp_EjecutarSilver → etl.usp_EjecutarGold   (etl.usp_EjecutarTodo)
```

| Capa | Qué contiene |
|---|---|
| Bronze | Copia fiel de las fuentes con metadatos (`IdEjecucion`, `FechaCarga`, `HashFila`) |
| Silver | Datos tipados, deduplicados y validados con las reglas V01–V15 |
| Gold | 7 dimensiones y 3 hechos: `FactTransaccion`, `FactSaldoCuenta`, `FactTipoCambio` |

Base de datos: `BFN_Operacional` (fuente) y `BFN_Medallion` (esquemas `bronze`, `silver`, `gold`, `ctl`, `aud`, `etl`).

## Carga incremental

- **Transacciones:** marca de agua por ID.
- **Catálogos y archivos:** detección de cambios por hash de fila.
- **Silver y Gold:** marca de agua sobre la capa anterior.
- **Saldos mensuales:** recálculo solo de las cuentas afectadas, desde su primer mes con cambios.
- Re-ejecutar sin datos nuevos no inserta ni modifica nada.

## Estructura del repositorio

```
fuentes/   BFN_Operacional.bak, 02_TipoCambio.csv, 03_Sucursales.xlsx
sql/
  00_setup/        restaurar BFN_Operacional, crear BFN_Medallion y esquemas, reiniciar
  01_control/      ctl.* y aud.*
  02_bronze/       DDL y cargas Bronze
  03_silver/       DDL y cargas Silver (validaciones)
  04_gold/         DDL y cargas Gold (dimensiones y hechos)
  05_orquestacion/ procedimientos etl.usp_Ejecutar*
  06_pruebas/      perfilado, aceptación y prueba incremental
docs/      arquitectura, modelo dimensional, documento técnico, evidencias
```

> Estado: la estructura completa ya está creada; cada script tiene un encabezado con responsable, tarea y reglas, y se completa por fases según `REPARTO_TRABAJO.md`. Los archivos se numeran (`NN_`) en orden de ejecución.

## Requisitos

- SQL Server (LocalDB o Developer) y SQL Server Management Studio.
- Para leer el Excel: Microsoft Access Database Engine (x64) y la opción *Ad Hoc Distributed Queries* habilitada.
- Permiso del servicio de SQL Server para leer la carpeta `fuentes` (para `BULK INSERT`).
- La ruta de `fuentes` se configura en `ctl.Parametro` (`RutaFuentes`); cada integrante usa la suya.

## Cómo ejecutarlo (orden previsto)

1. `sql/00_setup/` — restaurar `BFN_Operacional` y crear `BFN_Medallion`.
2. `sql/01_control/` — tablas y procedimientos de control y auditoría.
3. DDL: `02_bronze`, `03_silver` y `04_gold`.
4. Procedimientos de carga de cada capa.
5. `EXEC etl.usp_EjecutarTodo;`
6. `sql/06_pruebas/` — verificar conteos, re-ejecución sin duplicados y carga incremental.

Para empezar de cero: script de reinicio en `sql/00_setup/`.

## Resultados esperados (carga inicial)

| Objeto | Filas |
|---|---|
| DimCliente / DimCuenta / DimSaldoCuenta | 198 / 296 / 296 |
| DimMoneda / DimSucursal / DimTipoTransaccion / DimFecha | 4 / 10 / 5 / 1 096 |
| FactTipoCambio | 1 188 |
| FactTransaccion | 5 918 (4 922 ORIGEN + 996 DESTINO) |
| FactSaldoCuenta | 3 848 |

## Flujo de trabajo en Git

- Se trabaja directamente sobre `main`; antes de cada push: `git pull --rebase origin main`.
- Commits atómicos: un cambio lógico por commit.
- [Conventional Commits](https://www.conventionalcommits.org/es/v1.0.0/) en español: `tipo(alcance): descripción`.
  - Tipos: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`.
  - Alcances: `setup`, `ctl`, `aud`, `bronze`, `silver`, `gold`, `etl`, `pruebas`, `docs`.
  - Ejemplo: `feat(silver): valida cuentas con reglas V14, V09 y V10`.
