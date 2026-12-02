# Evidencias — Entrega 1

Al ejecutar `npm run test:prototype`, el script abre Chrome/Edge en modo headless, recorre el flujo del prototipo en los 4 tamaños de pantalla pedidos y guarda las capturas junto con `responsive-report.json`.

| Archivo | Tamaño | Qué revisa | Resultado |
| --- | --- | --- | --- |
| `viewport-375x812.png` | 375 × 812 (Móvil) | Elementos apilados, sin scroll horizontal, flujo y estados alternos | PASSED |
| `viewport-768x1024.png` | 768 × 1024 (Tablet) | Tarjetas en 2 columnas y formularios ordenados | PASSED |
| `viewport-1024x768.png` | 1024 × 768 (Laptop) | Dos columnas principales sin recortes ni desbordes | PASSED |
| `viewport-1440x900.png` | 1440 × 900 (Escritorio) | Dos regiones principales y comprobante centrado | PASSED |

Además de las pantallas, `responsive-report.json` registra las pruebas de la API simulada:
- Login con código inválido (`401`).
- Estado de carga, catálogo según turno y precios según perfil.
- Catálogo vacío y error `503` con botón de reintento.
- Bloqueo de vale duplicado (`409 VALE_DUPLICADO`) y servicios fuera de turno o de horario (`422`).
- Tiempos de consulta y emisión menores a 2 segundos.
