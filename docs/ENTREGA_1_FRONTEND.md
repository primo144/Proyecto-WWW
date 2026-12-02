# Entrega 1 — Prototipo frontend responsivo y dinámico

## Caso, actor y flujo elegido

- **Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.).
- **Actor principal:** Funcionario de planta que trabaja por turnos.
- **Objetivo:** Identificarse, ver los servicios de alimentación disponibles para su turno y emitir el comprobante de su vale.
- **Flujo:** Ingresar código de funcionario → consultar servicios del turno → elegir un servicio disponible → emitir y ver el comprobante imprimible.
- **Requisitos cubiertos en el prototipo:** identificación por código (simulada), tiempo de respuesta menor a 2 segundos, valorización según perfil y horario del turno, y simulación de registro del vale.

## Diseño previo y estructura del prototipo

Como diseño previo armamos [`docs/prototipos/entrega-1.html`](prototipos/entrega-1.html) (equivalente local al wireframe de Figma), donde definimos el flujo de 3 pasos y cómo se acomodan los bloques en móvil, tablet y escritorio.

El prototipo navegable está en [`frontend/prototipo-eval1.html`](../frontend/prototipo-eval1.html) junto con [`frontend/prototipo/eval1.css`](../frontend/prototipo/eval1.css) y [`frontend/prototipo/eval1.js`](../frontend/prototipo/eval1.js):

- **Grid System:** usamos el grid de 12 columnas de Bootstrap 5.3 para dividir las dos zonas principales en pantalla grande (`col-lg-7` para consulta/catálogo y `col-lg-5` para el comprobante) y para las tarjetas de servicios (`col-12`, `col-md-6`, `col-xl-4`).
- **Box Model:** en `eval1.css` definimos `box-sizing: border-box`, padding, bordes y anchos máximos para que nada se desborde ni quede apretado.
- **Flexbox:** lo usamos dentro de la cabecera, las tarjetas de servicios, los formularios y los botones de acción para alinearlos y hacer que en celular se apilen.
- **JavaScript DOM:** `eval1.js` no tiene tarjetas escritas a mano en el HTML; todo se genera y actualiza en tiempo de ejecución con `querySelector`, `createElement`, `append` y `addEventListener` según lo que responde la API simulada.

## API simulada

Para simular el backend levantamos un servidor simple en Node.js sin dependencias externas en [`frontend/prototipo/server.mjs`](../frontend/prototipo/server.mjs). Guarda los datos solo en memoria mientras está corriendo (si se cierra, se reinicia).

| Operación | Endpoint simulado | Qué responde |
| --- | --- | --- |
| Identificación | `POST /api/demo/session` `{ "codigoFuncionario": "EMP001" }` | `200` con el perfil y turno de prueba; `401` si el código no existe |
| Consulta normal | `GET /api/demo/services?scenario=success&codigoFuncionario=EMP001` | `200` con las opciones, horarios y montos del perfil |
| Catálogo vacío | `GET /api/demo/services?scenario=empty&codigoFuncionario=EMP001` | `200` con `services: []` para mostrar estado vacío |
| Error con reintento | `GET /api/demo/services?scenario=error&codigoFuncionario=EMP001` | Primer intento `503` con mensaje claro; al reintentar devuelve `200` |
| Emitir vale | `POST /api/demo/vouchers` | `201` con el comprobante; `409` si ya emitió ese mismo servicio |
| Servicio de otro turno | `POST /api/demo/vouchers` | `422 SERVICIO_FUERA_DE_TURNO` |
| Servicio fuera de ventana | `POST /api/demo/vouchers` | `422 SERVICIO_FUERA_DE_HORARIO` (en la UI ese botón aparece deshabilitado) |

En la pantalla hay un selector de escenario para probar normal, vacío y error sin tocar código, y cada request lleva `X-Correlation-ID`.

## Supuestos del prototipo

- Las cuentas `EMP001` (Obrero, turno 1), `EMP002` (Administrativo, turno 2), `EMP003` (Jefe, turno 3) y `SEC001` (Secretaría de Gerencia, turno 1) son solo de prueba; aquí todavía no hay contraseñas ni base de datos real.
- El catálogo sigue la tabla del Caso 18: turno 1 (desayuno y almuerzo), turno 2 (once y cena 1), turno 3 (cena 2 y desayuno). Los montos, horarios y `disponibleAhora` son de ejemplo para mostrar el comportamiento de la UI.
- Los estados de carga (con 240 ms de espera simulada), error, duplicado y comprobante viven en memoria mientras corre Node; la caja, administración, correos e impresión física quedan fuera de esta entrega.

## Cómo cumple con la rúbrica (C1–C9)

| Criterio | Qué hicimos |
| --- | --- |
| C1 · Flujo y concerns (5 %) | Acotamos el flujo al funcionario sacando su vale, priorizando que sea rápido, claro en celular/PC y con manejo de errores. |
| C2 · Diseño previo (15 %) | `docs/prototipos/entrega-1.html` muestra el flujo y las vistas en móvil, tablet y escritorio antes de pasar al código. |
| C3 · Grid System (15 %) | Usamos Bootstrap de 12 columnas para reordenar las zonas y tarjetas según el ancho de pantalla. |
| C4 · Box Model (10 %) | Espaciados, bordes, `box-sizing` y límites de ancho definidos en `eval1.css`. |
| C5 · Flexbox (10 %) | Alineación interna de cabecera, formularios, tarjetas y acciones; en móvil se apilan verticalmente. |
| C6 · Coherencia (10 %) | El prototipo funcional sigue la misma estructura y pasos que el diseño previo. |
| C7 · JavaScript DOM (15 %) | Todo el catálogo, estados de carga/error y el comprobante se construyen y actualizan por DOM desde `eval1.js`. |
| C8 · Servicios dummy (10 %) | `server.mjs` cubre consulta, emisión, vacío, error `503` recuperable, duplicado `409` y rechazos `422`. |
| C9 · Calidad y pruebas (10 %) | Flujo completo probado en 4 tamaños de pantalla, validaciones claras y tiempos de respuesta menores a 2 segundos. |

## Cómo ejecutarlo y evidencias

Necesitas Node.js 20 o superior. Para levantarlo manualmente:

```powershell
npm run prototype
```

Después abre `http://localhost:8081/prototipo-eval1.html`.

Para correr las pruebas responsivas automáticas y generar las capturas:

```powershell
npm run test:prototype
```

Eso prueba todo el flujo en Chromium/Chrome/Edge headless en `375x812`, `768x1024`, `1024x768` y `1440x900`, revisa que no haya scroll horizontal, verifica errores y duplicados, y guarda el reporte y las 4 imágenes en [`docs/evidencias/entrega-1/`](evidencias/entrega-1/README.md).
