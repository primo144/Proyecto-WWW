# Evidencias — Unidad 3

## Corridas finales (`RUN17` y `RUN18`)

Las dos corridas finales se ejecutan con `.\tests\oracle\run-entrega3-cycle.ps1`, que antes de cada pasada resetea Oracle y fija el reloj de prueba a las 21:00 de Santiago. Ambas prueban los mismos 10 criterios invirtiendo móvil y escritorio entre emisión y canje:

| Run | Emisión en Tótem | Canje en Caja | Viewports revisados | Resultado |
| --- | --- | --- | --- | --- |
| `RUN17` | Móvil (`375x812`) | Escritorio (`1440x900`) | 375, 768, 1024, 1440 | **10/10 aprobadas** · [`summary.json`](RUN17/summary.json) |
| `RUN18` | Escritorio (`1440x900`) | Móvil (`375x812`) | 375, 768, 1024, 1440 | **10/10 aprobadas** · [`summary.json`](RUN18/summary.json) |

Qué verifican ambas corridas:
1. Gateway arriba y rechazo `401` si no hay sesión.
2. `SEC001` emite 2 vales para visitas distintas en `CENTRAL` y `NORTE`, y bloquea la repetición.
3. Emisión fuera de turno rechazada con `422 FUERA_DE_HORARIO`.
4. Tótem carga `miResumenComensal` por GraphQL sin scroll horizontal en los 4 viewports.
5. Emisión de `CENA1` desde Tótem, verificación en Oracle, impresión y permanencia tras recargar la página.
6. Bloqueos de vale duplicado (`409`), ficha ajena (`403`) y auditoría con rol funcionario (`403`).
7. Con `payments-service` detenido: Caja muestra el error `UPSTREAM_UNAVAILABLE`, REST da `504`, GraphQL reporta `partialErrors` y el vale sigue `IMPRESO`.
8. Al volver a levantar `payments-service`, el mismo carrito se confirma una sola vez (`CANJEADO` + 1 pago `LIQUIDADO`).
9. Admin crea un vale adicional en la SPA y el beneficiario lo imprime desde el Tótem.
10. Admin vuelve al panel de auditoría sin errores JS en consola.

## Corridas previas de depuración (guardadas para trazabilidad)

- `RUN01`: faltaba `canjeadoEn` en la respuesta GraphQL del Tótem; lo agregamos y guardamos `failure-state.png`.
- `RUN02`: el test buscaba `[role="alert"]` y la UI mostraba `.state-error`; corregimos el selector del test.
- `RUN07`: el formulario dejaba seleccionado `SEC001` pero el script intentaba imprimir con `EMP001`; corregimos el script para leer el beneficiario real.
- `RUN03`–`RUN16`: pasadas intermedias mientras íbamos ajustando la suite antes de llegar a la versión final de `RUN17` y `RUN18`.
