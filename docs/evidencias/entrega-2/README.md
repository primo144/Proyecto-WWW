# Evidencias — Entrega 2

La suite de Entrega 2 se corre con `.\tests\oracle\run-entrega2-tests.ps1` (que resetea Oracle, ajusta el reloj a las 21:00 de Santiago para probar `CENA1` del turno 2, ejecuta `npm run test:oracle`, las pruebas de UI y la prueba de carga).

## Corridas guardadas

| Corrida | Resultado | Archivo |
| --- | --- | --- |
| `RUN_UNIT2_2026-12-08T17-36-29-594Z` | **34 aprobadas, 0 fallidas**, incluidas `P32` y `P33` (cierre mensual) · Docker local, commit `402b9de` | [`summary.json`](RUN_UNIT2_2026-12-08T17-36-29-594Z/summary.json) |
| `RUN_UNIT2_2026-12-08T17-13-41-134Z` | 33 aprobadas, 0 fallidas · [CI en `6b22cbd`](https://github.com/primo144/Proyecto-WWW/actions/runs/48114588934) · anterior a `P33` | [`summary.json`](RUN_UNIT2_2026-12-08T17-13-41-134Z/summary.json) |
| `RUN_UNIT2_2026-11-29T22-21-40-434Z` | 32 aprobadas, 0 fallidas (alta Auth/Clients ligada, turno 3, saldo a favor y controles de seguridad) | [`summary.json`](RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json) |
| `RUN_UNIT2_2026-11-28T03-05-06-867Z` | 22 aprobadas, 0 fallidas (API Oracle, rotación de refresh y UI admin) | [`summary.json`](RUN_UNIT2_2026-11-28T03-05-06-867Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-49-46-852Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-49-46-852Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-47-13-889Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-47-13-889Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-38-38-776Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-38-38-776Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-28-46-225Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-28-46-225Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-26-16-599Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-26-16-599Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-21-11-357Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-21-11-357Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-16-20-922Z` | Corrida inicial de debug: 15 aprobadas (nos ayudó a alinear seed y reloj de prueba) | [`summary.json`](RUN_UNIT2_2026-11-28T02-16-20-922Z/summary.json) |

## Carga y flujos en navegador

- **Carga de la CI en `6b22cbd`:** [reporte versionado](load-report-2026-12-08T17-13-54-952Z.json), 600 y 500 solicitudes, p95 de 38 y 60 ms, cero fallos. Mide lecturas de catálogo y GraphQL. `P15` mide de forma separada la emisión de un vale.
- **Prueba de carga:** [`load-report-2026-11-29T22-21-53-482Z.json`](load-report-2026-11-29T22-21-53-482Z.json) dio p95 de 41 ms con 10 usuarios por 5 minutos (600 requests, 2 req/s) y p95 de 41 ms con 25 usuarios por 1 minuto (500 requests, 8,31 req/s), con 0 fallos y uso de CPU/RAM muestreado en Docker.
- **Pruebas de UI:** [`ui-admin-report.json`](ui-admin-report.json) (creación de producto y funcionario nuevo que inicia sesión y carga su resumen GraphQL) y [`ui-workflows-report.json`](ui-workflows-report.json) (impresión en Tótem, canje con diferencia y canje con saldo a favor de $3.200 en Caja, con capturas `ui-*.png`).

*(Los reportes no guardan contraseñas ni tokens y corresponden a pruebas en Docker local.)*
