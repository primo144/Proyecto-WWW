# Evidencias — Unidad 3

## Corridas finales (`RUN17` y `RUN18`)

Las dos corridas finales se ejecutan con `bash tests/oracle/run-entrega3-cycle.sh` (Git Bash / Linux / macOS) o `.\tests\oracle\run-entrega3-cycle.ps1` (PowerShell), que antes de cada pasada restauran Oracle (`db-reset`), fijan el reloj de prueba a las 21:00 de Santiago, ejecutan la suite completa de navegador (`P01`–`P10`) y guardan un extracto depurado de logs del backend (`backend-logs.txt`) cruzado por `X-Correlation-ID` (sin credenciales ni tokens). Ambas prueban los mismos 10 criterios invirtiendo móvil y escritorio entre emisión y canje:

| Run | Emisión en Tótem | Canje en Caja | Viewports revisados | Reporte y logs sanitizados |
| --- | --- | --- | --- | --- |
| `RUN17` | Móvil (`375x812`) | Escritorio (`1440x900`) | 375, 768, 1024, 1440 | **10/10 aprobadas** (0 fallidas, 0 bloqueadas, 0 no ejecutadas) · [`summary.json`](RUN17/summary.json) · [`backend-logs.txt`](RUN17/backend-logs.txt) |
| `RUN18` | Escritorio (`1440x900`) | Móvil (`375x812`) | 375, 768, 1024, 1440 | **10/10 aprobadas** (0 fallidas, 0 bloqueadas, 0 no ejecutadas) · [`summary.json`](RUN18/summary.json) · [`backend-logs.txt`](RUN18/backend-logs.txt) |

## Índice numerado de evidencias (`E01`–`E12`)

| ID | Prueba / criterio | Artefactos en `RUN17/` y `RUN18/` (o suite complementaria) | Qué acredita |
| --- | --- | --- | --- |
| `E01` | `CA01/P01` | `summary.json` + `backend-logs.txt` | Gateway `/health` (`200`) y rechazo anónimo (`401`) |
| `E02` | `CA02/P02` | `summary.json` + `backend-logs.txt` | `SEC001` emite 2 vales para visitas distintas en `CENTRAL` y `NORTE`, y bloquea repetición (`409`) |
| `E03` | `CA03/P03` | `summary.json` + `backend-logs.txt` | Emisión fuera de turno rechazada con `422 FUERA_DE_HORARIO` |
| `E04` | `CA04/P04` | `summary.json` + `totem-{375x812,768x1024,1024x768,1440x900}.png` | Tótem carga `miResumenComensal` por GraphQL sin scroll horizontal en los 4 viewports |
| `E05` | `CA05/P05` | `summary.json` + `totem-issued-*.png` + `backend-logs.txt` | Emisión de `CENA1` en `< 2000 ms`, verificación en Oracle, impresión `@media print` y permanencia tras recargar |
| `E06` | `CA06/P06` | `summary.json` + `backend-logs.txt` | Bloqueos de vale duplicado (`409`), ficha ajena (`403` IDOR) y auditoría con rol funcionario (`403`) |
| `E07` | `CA07/P07` | `summary.json` + `cashier-failure-*.png` + `backend-logs.txt` | Con `payments-service` detenido: Caja muestra `.state-error` con `UPSTREAM_UNAVAILABLE` y `X-Correlation-ID`, REST da `504`, GraphQL reporta `partialErrors` y el vale sigue `IMPRESO` |
| `E08` | `CA08/P08` | `summary.json` + `cashier-recovered-*.png` + `backend-logs.txt` | Al levantar `payments-service`, el mismo carrito se confirma una sola vez (`CANJEADO` + 1 pago `LIQUIDADO`) |
| `E09` | `CA09/P09` | `summary.json` + `admin-extra-voucher-*.png` + `employee-extra-print-*.png` + `backend-logs.txt` | Admin crea un vale adicional en la SPA (`EMITIDO`) y el beneficiario lo imprime desde el Tótem (`IMPRESO`) |
| `E10` | `CA10/P10` | `summary.json` + `admin-audit-*.png` | Admin vuelve al panel de auditoría con `0` errores JS en consola |
| `E11` | Regresión E2 (`P01`–`P32`) | [`../entrega-2/RUN_UNIT2_2026-12-07T15-53-08-349Z/summary.json`](../entrega-2/RUN_UNIT2_2026-12-07T15-53-08-349Z/summary.json) + [`../entrega-2/load-report-2026-11-30T00-18-48-347Z.json`](../entrega-2/load-report-2026-11-30T00-18-48-347Z.json) | 33/33 pruebas API/puertos/PLSQL/fallback turno (`P32`) + carga sintética separada |
| `E12` | Regresión E1 y fallos históricos | [`../entrega-1/responsive-report.json`](../entrega-1/responsive-report.json) + `RUN01/`, `RUN02/`, `RUN07/` | 4/4 viewports del prototipo E1 y preservación íntegra de corridas fallidas |

## Verificación de integridad y protección de credenciales

- Antes de subir nuevas evidencias tras ejecutar `bash tests/oracle/run-entrega3-cycle.sh` (o `.\tests\oracle\run-entrega3-cycle.ps1`), verificar que `codeCommit` en `RUN17/summary.json` y `RUN18/summary.json` coincida con `git rev-parse HEAD` y que `sourceWorktreeClean` sea `true`.
- `backend-logs.txt` aplica sanitización automática sobre cualquier patrón `Bearer ...`, `password`, `token` o `secret`, y el middleware HTTP de `Program.cs` nunca registra encabezados sensibles ni cuerpos de solicitud.

## Corridas previas de depuración (guardadas para trazabilidad)

- `RUN01`: faltaba `canjeadoEn` en la respuesta GraphQL del Tótem (`INC-01`); lo agregamos en `1485899` y guardamos `failure-state.png`.
- `RUN02`: el test buscaba `[role="alert"]` y la UI mostraba `.state-error` (`INC-02`); corregimos el selector en `12dbceb`.
- `RUN07`: el formulario dejaba seleccionado `SEC001` pero el script intentaba imprimir con `EMP001` (`INC-03`); corregimos el script para leer el beneficiario real en `be38052`/`10d44e3`.
- `RUN03`–`RUN16`: pasadas intermedias conservadas como registro histórico; no se suman a las métricas finales de `RUN17` y `RUN18`.
