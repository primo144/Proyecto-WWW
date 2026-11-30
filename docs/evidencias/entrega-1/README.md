# Evidencias manuales — Entrega 1

Las siguientes dimensiones corresponden a la rúbrica. `npm run test:prototype` ejecuta el flujo usando Chromium/Chrome/Edge headless con emulación de viewport y genera capturas y `responsive-report.json`. La última ejecución pasó en los cuatro tamaños. La emulación no representa pruebas en dispositivos físicos. No guardes tokens, contraseñas reales ni datos personales.

| Archivo | Viewport | Comprobaciones | Resultado observado |
| --- | --- | --- | --- |
| `viewport-375x812.png` | 375 × 812 | Encabezado/controles apilados, sin desplazamiento horizontal, flujo y estados alternos | PASSED · Chromium headless |
| `viewport-768x1024.png` | 768 × 1024 | Tarjetas en dos columnas, formularios legibles, sin desbordamiento | PASSED · Chromium headless |
| `viewport-1024x768.png` | 1024 × 768 | Panel en dos regiones, contenido sin recorte, sin desbordamiento | PASSED · Chromium headless |
| `viewport-1440x900.png` | 1440 × 900 | Panel en dos regiones, comprobante centrado, sin desbordamiento | PASSED · Chromium headless |

## Escenarios de servicio

El reporte registra identificación inválida, estado de carga, catálogo por turno, valores por perfil, errores/reintento, elegibilidad temporal y tiempos menores a dos segundos.

- Respuesta normal: consultar, emitir un vale de demostración, recargar y observar que el estado en memoria vive solo durante esa instancia.
- Catálogo vacío: seleccionar `Catálogo vacío` y consultar el mensaje vacío.
- Error: seleccionar `Error recuperable`, observar el `503` y activar `Reintentar consulta`.
- Regla de duplicado: emitir dos veces el mismo servicio para el mismo código y verificar `409 VALE_DUPLICADO`.
- Reglas de elegibilidad: un servicio de otro turno o asignado pero fuera de su ventana recibe `422`; la tarjeta fuera de ventana deshabilita su botón.

El reporte JSON incluye navegador, versión, fecha UTC, latencias y casos de validación por viewport. No infieras compatibilidad con hardware físico a partir de esta emulación.
