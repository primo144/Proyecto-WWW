# Evidencias manuales — Entrega 1

Las siguientes dimensiones corresponden a la rúbrica. `npm run test:prototype` ejecuta el flujo usando Chrome/Edge headless con emulación de viewport y genera las capturas y `responsive-report.json`. La emulación no representa pruebas en dispositivos físicos. Las evidencias versionadas corresponden a una ejecución anterior; deben regenerarse después de los últimos cambios que agregan catálogo por turno y valores por perfil. No guardes tokens, contraseñas reales ni datos personales.

| Archivo | Viewport | Comprobaciones | Resultado registrado |
| --- | --- | --- | --- |
| `viewport-375x812.png` | 375 × 812 | Encabezado/controles apilados, sin desplazamiento horizontal, flujo y estados alternos | PASSED · emulación de navegador (ejecución anterior) |
| `viewport-768x1024.png` | 768 × 1024 | Tarjetas en dos columnas, formularios legibles, sin desbordamiento | PASSED · emulación de navegador (ejecución anterior) |
| `viewport-1024x768.png` | 1024 × 768 | Panel en dos regiones, contenido sin recorte, sin desbordamiento | PASSED · emulación de navegador (ejecución anterior) |
| `viewport-1440x900.png` | 1440 × 900 | Panel en dos regiones, comprobante centrado, sin desbordamiento | PASSED · emulación de navegador (ejecución anterior) |

## Escenarios de servicio

El formulario presenta estados de carga durante la identificación y la consulta, y deshabilita temporalmente el botón para evitar envíos simultáneos. La prueba actual está preparada para registrar estos escenarios al regenerar el paquete de evidencia:

- Respuesta normal: consultar, emitir un vale de demostración, recargar y observar que el estado en memoria vive solo durante esa instancia.
- Catálogo vacío: seleccionar `Catálogo vacío` y consultar el mensaje vacío.
- Error: seleccionar `Error recuperable`, observar el `503` y activar `Reintentar consulta`; el servicio simula una recuperación en el segundo intento.
- Regla de duplicado: emitir dos veces el mismo servicio para el mismo código y verificar `409 VALE_DUPLICADO`.

El reporte JSON anterior incluye el navegador, su versión, fecha UTC y resultado observado de cada viewport. La versión actual de `npm run test:prototype` también valida identificación inválida, estado de carga, catálogo según turno, valor según perfil, tiempos inferiores a dos segundos, recuperación después de un error y conflicto por emisión duplicada. No infieras compatibilidad con hardware físico a partir de esta emulación.
