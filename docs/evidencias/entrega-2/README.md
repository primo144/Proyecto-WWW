# Evidencia ejecutable — Unidad 2

La prueba de integración ejecutable es `npm run test:oracle`; su runbook [`../../../tests/oracle/run-entrega2-tests.ps1`](../../../tests/oracle/run-entrega2-tests.ps1) restaura Oracle con datos ficticios y habilita un reloj controlado para los flujos de 21:00 Santiago (turno 2). La validación actualizada ejecuta API, auth y permisos, GraphQL, alta vinculada, turno 3, saldo a favor, UI admin/tótem/caja y caracterización de carga.

## Corridas conservadas

| Corrida | Resultado | Archivo |
| --- | --- | --- |
| `RUN_UNIT2_2026-11-30T00-18-36-378Z` | 32 aprobadas, 0 fallidas; Gateway reconstruido por el runbook, alta Auth/Clients vinculada, turno 3, saldo a favor | [`summary.json`](RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json) |
| `RUN_UNIT2_2026-11-28T03-05-06-867Z` | 22 aprobadas, 0 fallidas; Oracle API, rotación de refresh y administración desde SPA | [`summary.json`](RUN_UNIT2_2026-11-28T03-05-06-867Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-49-46-852Z` | 21 aprobadas, 0 fallidas; API Oracle y administración desde SPA headless, deps npm audit limpias | [`summary.json`](RUN_UNIT2_2026-11-28T02-49-46-852Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-47-13-889Z` | 21 aprobadas, 0 fallidas; API Oracle y administración desde SPA headless | [`summary.json`](RUN_UNIT2_2026-11-28T02-47-13-889Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-38-38-776Z` | 21 aprobadas, 0 fallidas; API Oracle y administración desde SPA en Edge headless | [`summary.json`](RUN_UNIT2_2026-11-28T02-38-38-776Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-28-46-225Z` | 21 aprobadas, 0 fallidas; imagen y seeds finales, reloj de prueba controlado | [`summary.json`](RUN_UNIT2_2026-11-28T02-28-46-225Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-26-16-599Z` | 21 aprobadas, 0 fallidas; asignación de turnos determinista y reloj controlado | [`summary.json`](RUN_UNIT2_2026-11-28T02-26-16-599Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-21-11-357Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-21-11-357Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-16-20-922Z` | Corrida inicial de depuración: 15 aprobadas; el rechazo FUERA_DE_HORARIO llevó a alinear seed y reloj de prueba | [`summary.json`](RUN_UNIT2_2026-11-28T02-16-20-922Z/summary.json) |

Cada summary registra fecha UTC, resultado HTTP, latencia observada y `X-Correlation-ID`; no escribe tokens, contraseñas ni datos personales reales. Las cuentas y productos usados son ficticios. La corrida controlada valida lógica y contratos locales, no concurrencia/p95 de producción ni interoperabilidad SMTP real.

La [carga más reciente](load-report-2026-11-30T00-18-48-347Z.json) registra p95 de 82 ms (10 workers) y 45 ms (25), 0 fallos y recursos Docker muestreados. Esto caracteriza el stack local de prueba; no representa carga real ni un SLA.

La UI headless también prueba alta de producto/funcionario, login del funcionario nuevo con resumen GraphQL, impresión en Tótem y canje en Caja en los dos sentidos financieros. [`ui-workflows-report.json`](ui-workflows-report.json) enlaza capturas de diferencia a pagar y saldo a favor ($3.200) con respuesta/persistencia. Es evidencia de emulación de navegador, no de hardware físico.

## Corridas diagnósticas de la integración acumulativa

- [`RUN_UNIT2_2026-11-29T23-29-47-353Z`](RUN_UNIT2_2026-11-29T23-29-47-353Z/summary.json): 26 pruebas aprobadas; suite previa a añadir al resumen los seis controles P22–P27.
- [`RUN_UNIT2_2026-11-29T23-44-46-834Z`](RUN_UNIT2_2026-11-29T23-44-46-834Z/summary.json) y [`RUN_UNIT2_2026-11-29T23-45-57-735Z`](RUN_UNIT2_2026-11-29T23-45-57-735Z/summary.json): se preservan con fallo temprano en P25 porque quedó ejecutándose un contenedor Gateway antiguo; el código actual rechaza settlement directo con 404 y la corrida final de 32 pruebas lo confirma. El runbook se actualizó para reconstruir también Gateway.

Las dos corridas de navegador finales de Unidad 3 están indexadas en [`../entrega-3/README.md`](../entrega-3/README.md); se ejecutaron después de reconstruir Gateway.
