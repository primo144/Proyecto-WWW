# Evidencias — Entrega 2

La suite de Entrega 2 se corre con `.\tests\oracle\run-entrega2-tests.ps1` (que resetea Oracle, ajusta el reloj a las 21:00 de Santiago para probar `CENA1` del turno 2, ejecuta `npm run test:oracle`, las pruebas de UI y la carga).

## Corridas guardadas

| Corrida | Resultado | Archivo |
| --- | --- | --- |
| `RUN_UNIT2_2026-11-30T00-18-36-378Z` | 32 aprobadas, 0 fallidas (incluye Gateway reconstruido, alta ligada Auth/Clients, turno 3 y saldo a favor) | [`summary.json`](RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json) |
| `RUN_UNIT2_2026-11-28T03-05-06-867Z` | 22 aprobadas, 0 fallidas (API Oracle, refresh y UI admin) | [`summary.json`](RUN_UNIT2_2026-11-28T03-05-06-867Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-49-46-852Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-49-46-852Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-47-13-889Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-47-13-889Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-38-38-776Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-38-38-776Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-28-46-225Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-28-46-225Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-26-16-599Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-26-16-599Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-21-11-357Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-21-11-357Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-16-20-922Z` | Corrida inicial de debug: 15 aprobadas (nos ayudó a detectar un desfase entre seed y reloj de prueba) | [`summary.json`](RUN_UNIT2_2026-11-28T02-16-20-922Z/summary.json) |

## Carga y flujos en navegador

- **Prueba de carga:** [`load-report-2026-11-30T00-18-48-347Z.json`](load-report-2026-11-30T00-18-48-347Z.json) dio p95 de 82 ms con 10 usuarios (5 min) y p95 de 45 ms con 25 usuarios (1 min), con 0 fallos y uso de CPU/RAM muestreado en Docker.
- **Pruebas de UI:** [`ui-admin-report.json`](ui-admin-report.json) (creación de producto y funcionario nuevo que inicia sesión) y [`ui-workflows-report.json`](ui-workflows-report.json) (impresión en Tótem, canje con diferencia y canje con saldo a favor de $3.200 en Caja, con capturas `ui-*.png`).

## Corridas previas de depuración guardadas

- [`RUN_UNIT2_2026-11-29T23-29-47-353Z`](RUN_UNIT2_2026-11-29T23-29-47-353Z/summary.json): 26 aprobadas antes de sumar los controles P22–P27 al resumen.
- [`RUN_UNIT2_2026-11-29T23-44-46-834Z`](RUN_UNIT2_2026-11-29T23-44-46-834Z/summary.json) y [`RUN_UNIT2_2026-11-29T23-45-57-735Z`](RUN_UNIT2_2026-11-29T23-45-57-735Z/summary.json): fallaron en P25 porque había quedado corriendo un contenedor viejo de `gateway` antes de agregar la reconstrucción al script.

*(Los reportes no guardan contraseñas ni tokens y corresponden a pruebas en Docker local.)*
