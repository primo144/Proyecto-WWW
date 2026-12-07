# Evidencias — Entrega 1

Al ejecutar `npm run test:prototype`, el script [`tests/prototype/eval1-responsive.mjs`](../../../tests/prototype/eval1-responsive.mjs) levanta `server.mjs`, abre Chrome/Chromium/Edge en modo headless, recorre el flujo completo del prototipo en los **4 anchos de viewport** definidos y guarda las capturas junto con [`responsive-report.json`](responsive-report.json).

> Las capturas corresponden a emulación de viewports en navegador headless (no pruebas sobre hardware físico móvil o impresora térmica).

## Comportamiento responsivo verificado por viewport

| Archivo | Viewport | Qué escala | Qué refluye | Qué se transforma | Resultado |
| --- | --- | --- | --- | --- | :---: |
| [`viewport-375x812.png`](viewport-375x812.png) | **375 × 812** (Móvil) | Tipografía del hero (`clamp(1.85rem, 4vw, 3.05rem)`), padding de `.page-shell` y `.flow-card` | Zonas principales (`col-12`: comprobante bajo catálogo) y tarjetas de servicio (`col-12`: 1 por fila, 2 filas) | Cabecera, panel de escenario, fila de código + botón (`identity-row` pasa a columna con botón `100 %`), notas de diseño y pie se apilan verticalmente (`@media max-width: 575.98px`) | **PASSED** |
| [`viewport-768x1024.png`](viewport-768x1024.png) | **768 × 1024** (Tablet) | Ancho del contenedor `container-xl`, encabezados y comprobante centrado (`max-width: 360px`) | Tarjetas de servicio refluyen a **2 columnas** (`col-sm-6`, 1 fila); el comprobante permanece en `12/12` debajo del catálogo | Cabecera, panel de escenario e `identity-row` adoptan disposición horizontal en una fila | **PASSED** |
| [`viewport-1024x768.png`](viewport-1024x768.png) | **1024 × 768** (Laptop · Turno 3 nocturno) | Contenedor útil (`max-width: 960px` en Bootstrap `lg`), tipografía y paddings internos | Macroestructura refluye a **2 columnas principales** (`col-lg-7` para consulta/catálogo y `col-lg-5` para comprobante lateral); tarjetas mantienen `col-sm-6` (2 por fila) | Panel de comprobante pasa a columna lateral y `EMP003` (Turno 3) activa el tema nocturno (`body.night-shift`) | **PASSED** |
| [`viewport-1440x900.png`](viewport-1440x900.png) | **1440 × 900** (Escritorio) | Contenedor alcanza techo `container-xl` con márgenes amplios; tipografía alcanza tope `3.05rem` | Mantiene distribución `7/12` + `5/12` y las 2 tarjetas del turno ocupan `6/12` + `6/12` simétricamente sin espacios vacíos | En impresión (`@media print`), se ocultan cabecera, controles y catálogo para aislar únicamente el vale térmico centrado | **PASSED** |

## Validaciones funcionales y de API simulada (`responsive-report.json`)

- **Desbordamiento horizontal:** `horizontalOverflow: false` en los 4 viewports.
- **Reflujo verificado por DOM:** `cardRows === 2` en `375x812` y `cardRows === 1` en `768x1024`, `1024x768` y `1440x900`.
- **Controles de API y estados operacionales:**
  - JSON malformado rechazado con `400` sin detener el servidor.
  - Código inexistente rechazado en UI con alerta accesible (`401`).
  - Estado de carga con botón deshabilitado mientras espera respuesta (`role="status"`).
  - Catálogo filtrado por turno y valorizado por perfil (`EMP001`, `EMP002`, `EMP003`, `SEC001`), incluyendo ventana `04:00–08:00` para desayuno del Turno 3.
  - Servicio fuera de horario (`CENA1` en Turno 2) bloqueado en UI y rechazado con `422` en API; servicio de otro turno rechazado con `422`.
  - Bloqueo de vale duplicado (`409 VALE_DUPLICADO`).
  - Catálogo vacío (`scenario=empty`) y error `503` (`scenario=error`) con recuperación exitosa mediante botón **Reintentar consulta**.
- **Rendimiento:** consulta (`queryDurationMs`) y emisión (`issueDurationMs`) completadas en menos de `2000 ms`, con cero errores en consola (`pageErrors: []`).
