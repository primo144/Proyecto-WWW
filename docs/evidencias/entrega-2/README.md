# Evidencia ejecutable — Unidad 2

La prueba de integración ejecutable es `npm run test:oracle`; su runbook [`../../../tests/oracle/run-entrega2-tests.ps1`](../../../tests/oracle/run-entrega2-tests.ps1) restaura Oracle con datos ficticios y habilita un reloj controlado para el recorrido normal de emisión a las 21:00 de Santiago (turno 2). La corrida añade controles de seguridad, un caso de alta de funcionario con ficha Auth/Clients vinculada, prueba de turno 3, saldo a favor persistido, recorridos de administración y caja/tótem en Playwright, y dos perfiles de carga con muestreo Docker. GitHub Actions conserva la salida vigente como artefacto.

## Corridas conservadas

| Corrida | Resultado | Archivo |
| --- | --- | --- |
| `RUN_UNIT2_2026-11-29T22-21-40-434Z` | 32 aprobadas, 0 fallidas; alta Auth/Clients vinculada, turno 3, saldo a favor y rechazos de seguridad | [`summary.json`](RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json) |
| `RUN_UNIT2_2026-11-28T03-05-06-867Z` | 22 aprobadas, 0 fallidas; Oracle API, rotación de refresh y administración desde SPA | [`summary.json`](RUN_UNIT2_2026-11-28T03-05-06-867Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-49-46-852Z` | 21 aprobadas, 0 fallidas; API Oracle y administración desde SPA headless, deps npm audit limpias | [`summary.json`](RUN_UNIT2_2026-11-28T02-49-46-852Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-47-13-889Z` | 21 aprobadas, 0 fallidas; API Oracle y administración desde SPA headless | [`summary.json`](RUN_UNIT2_2026-11-28T02-47-13-889Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-38-38-776Z` | 21 aprobadas, 0 fallidas; API Oracle y administración desde SPA en Edge headless | [`summary.json`](RUN_UNIT2_2026-11-28T02-38-38-776Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-28-46-225Z` | 21 aprobadas, 0 fallidas; imagen y seeds finales, reloj de prueba controlado | [`summary.json`](RUN_UNIT2_2026-11-28T02-28-46-225Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-26-16-599Z` | 21 aprobadas, 0 fallidas; asignación de turnos determinista y reloj controlado | [`summary.json`](RUN_UNIT2_2026-11-28T02-26-16-599Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-21-11-357Z` | 21 aprobadas, 0 fallidas | [`summary.json`](RUN_UNIT2_2026-11-28T02-21-11-357Z/summary.json) |
| `RUN_UNIT2_2026-11-28T02-16-20-922Z` | Corrida inicial de depuración: 15 aprobadas; el rechazo FUERA_DE_HORARIO llevó a alinear seed y reloj de prueba | [`summary.json`](RUN_UNIT2_2026-11-28T02-16-20-922Z/summary.json) |

Cada summary registra fecha UTC, resultado HTTP, latencia observada y `X-Correlation-ID`; no escribe tokens, contraseñas ni datos personales reales. Las cuentas y productos usados son ficticios. La corrida controlada valida lógica y contratos locales. La [caracterización de carga](load-report-2026-11-29T22-21-53-482Z.json) pasó dos perfiles: 10 usuarios por 5 minutos (600 solicitudes; 2 req/s; p95 41 ms) y 25 usuarios por 1 minuto (500 solicitudes; 8,31 req/s; p95 41 ms), sin fallos. Es medición sintética del runner, no un SLO de producción ni una prueba de usuarios reales, SMTP o WAN.

La ruta de administrador se prueba en navegador headless contra el frontend servido por Nginx: [`ui-admin-report.json`](ui-admin-report.json) enlaza las capturas de creación de producto y funcionario; después el funcionario recién creado inicia sesión y su resumen GraphQL debe cargar sin errores parciales. El runbook genera además `ui-workflows-report.json`, con capturas `ui-totem-vale-impreso.png`, `ui-caja-vale-canjeado.png` y `ui-caja-saldo-favor.png`; esta última verifica desde la UI un vale de $5.000 contra consumo de $1.800 y saldo a favor persistido de $3.200. Es evidencia de UI automatizada/emulada, no de hardware físico.

La evidencia heredada de Entrega 1 se regeneró también desde esta rama: [`../entrega-1/responsive-report.json`](../entrega-1/responsive-report.json) registra los cuatro viewports, catálogo por turno/perfil y rechazo de emisión fuera de ventana.
