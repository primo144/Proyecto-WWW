# Entrega 1 — Prototipo frontend responsivo y dinámico

## Caso, actor y flujo

- **Caso:** Caso 18, Sistema de Emisión y Control de Vales de Alimentación.
- **Actor principal:** funcionario de planta que trabaja por turnos.
- **Objetivo:** obtener el vale de alimentación correspondiente a un servicio habilitado durante su turno.
- **Flujo:** identificarse con un código ficticio → consultar los servicios → seleccionar uno → emitir y visualizar el comprobante imprimible.
- **Requisitos del caso representados:** autenticación inicial como interacción de prototipo, emisión inferior a dos segundos por operación simulada, valorización según perfil y horario, registro de emisión demostrativo.

## Diseño y arquitectura de interfaz

El **artefacto de diseño local equivalente a Figma** está en [`prototipos/entrega-1.html`](prototipos/entrega-1.html); documenta el flujo, la jerarquía y los frames para escritorio, tablet y móvil. El prototipo funcional navegable está en [`../frontend/prototipo-eval1.html`](../frontend/prototipo-eval1.html); permite recorrer el mismo flujo de inicio a fin y verificar escenarios seleccionables. No requiere cuenta de Figma. La macroestructura usa el grid de 12 columnas de Bootstrap; el encabezado, las acciones y los controles de cada tarjeta utilizan Flexbox; `frontend/prototipo/eval1.css` declara `box-sizing`, espacios, bordes y anchos de los componentes.

La página genera tarjetas y comprobantes con `document.createElement`, `querySelector`, `append` y `addEventListener`. Los datos no están incrustados en el HTML.

## API simulada

Se ejecuta con un servidor Node.js mínimo sin dependencias, en [`../frontend/prototipo/server.mjs`](../frontend/prototipo/server.mjs). El adaptador conserva el estado en memoria y lo elimina al detener el proceso; no autentica cuentas, no usa base de datos y no representa vales reales.

| Operación | Contrato simulado | Resultado |
| --- | --- | --- |
| Identificación | `POST /api/demo/session` `{ "codigoFuncionario": "EMP001" }` | `200` con el perfil ficticio; `401` para un código desconocido |
| Consulta | `GET /api/demo/services?scenario=success&codigoFuncionario=EMP001` | `200` con opciones, horarios y valores del perfil ficticio |
| Consulta vacía | `GET /api/demo/services?scenario=empty&codigoFuncionario=EMP001` | `200` con `services: []` |
| Error recuperable | `GET /api/demo/services?scenario=error&codigoFuncionario=EMP001` | Primer intento `503` comprensible; el reintento devuelve el catálogo ficticio |
| Acción simulada | `POST /api/demo/vouchers` con código y servicio | `201` con comprobante ficticio; `409` si se repite el mismo servicio |
| Validación de turno | `POST /api/demo/vouchers` con servicio no asignado al turno | `422 SERVICIO_FUERA_DE_TURNO` |
| Validación de ventana | `POST /api/demo/vouchers` con servicio asignado pero no disponible ahora | `422 SERVICIO_FUERA_DE_HORARIO`; el botón del servicio queda deshabilitado |

Cada solicitud propaga o genera `X-Correlation-ID`. El selector visible permite comprobar normal, vacío y error sin editar código.

## Supuestos explícitos del prototipo

- Los códigos EMP001, EMP002, EMP003 y SEC001 son identidades ficticias predefinidas. No existe contraseña ni autenticación real.
- Los perfiles y turnos de demostración son: EMP001/OBRERO/turno 1, EMP002/ADMINISTRATIVO/turno 2, EMP003/JEFE/turno 3 y SEC001/SECRETARIA_GERENCIA/turno 1. Se usan para demostrar personalización del catálogo y su valor desde la respuesta del servicio.
- El catálogo aplica la correspondencia descrita en el caso: turno 1 (desayuno y almuerzo), turno 2 (once y cena 1), turno 3 (cena 2 y desayuno). Los horarios, valores CLP y banderas de disponibilidad son datos ilustrativos creados para el prototipo, no tarifas ni turnos oficiales.
- La API simula una consulta correcta de catálogo, un catálogo vacío, un error transitorio (un fallo por usuario y luego éxito al reintentar) y la emisión de un vale. No representa impresión física, persistencia, canje ni integración con casinos.
- `disponibleAhora` es un estado fijo de la API ficticia, no una lectura del reloj. Demuestra que una opción asignada al turno puede estar fuera de su ventana; tanto la interfaz como el servicio de demostración impiden emitirla.
- La regla de duplicado bloquea otra emisión del mismo servicio para la misma persona durante la vida del proceso. No pretende definir la regla productiva por turno o fecha.
- El servidor espera 240 ms para hacer visible el estado de carga. La meta demostrada de menos de dos segundos se mide en la prueba automatizada y solo cubre esta API local.
- El prototipo queda deliberadamente limitado a un flujo de funcionario y una consulta/emisión. Administración, cajeros, visitas, vales adicionales, auditoría, rendición y correo quedan fuera de esta evaluación.
- La emulación de viewport verifica cuatro dimensiones en navegador headless; no demuestra compatibilidad con dispositivos físicos ni todos los navegadores.

## Trazabilidad de la rúbrica

| Criterio | Decisión y evidencia |
| --- | --- |
| C1 · Flujo y concerns (5 %) | Funcionario de planta obtiene un comprobante; se priorizan simplicidad, lectura, rapidez, accesibilidad básica y recuperación ante falla. La API local evita depender de infraestructura real. |
| C2 · Diseño previo (15 %) | [`prototipos/entrega-1.html`](prototipos/entrega-1.html) es el artefacto equivalente a herramienta de diseño: flujo, jerarquía y frames móvil, tablet y escritorio enlazados al prototipo ejecutable. |
| C3 · Grid (15 %) | Bootstrap de 12 columnas estructura las dos regiones principales (`col-lg-7`/`col-lg-5`) y las tarjetas (`col-12`, `col-md-6`, `col-xl-4`); cuatro capturas y reporte verifican reflujo y desbordamiento. |
| C4 · Box Model (10 %) | `box-sizing: border-box`, espaciado fluido con `clamp`, límites de ancho, bordes y padding están definidos en `frontend/prototipo/eval1.css`. |
| C5 · Flexbox (10 %) | Flexbox alinea cabecera, formulario, tarjetas, controles y pie; en móvil los grupos se apilan. |
| C6 · Coherencia (10 %) | Los mismos tres pasos, jerarquía, tarjetas y comprobante aparecen en el artefacto de diseño y en el flujo funcional; diferencias por breakpoint están documentadas. |
| C7 · DOM (15 %) | `eval1.js` obtiene nodos, registra eventos, crea tarjetas/estados/comprobante desde respuestas HTTP y actualiza la vista sin recarga. |
| C8 · Servicios dummy (10 %) | La API en memoria atiende identificación, consulta personalizada y emisión; ofrece éxito, carga, vacío, error, recuperación, conflicto de duplicado y rechazo de servicio no disponible. |
| C9 · Calidad y validación (10 %) | La prueba automatizada cubre fin a fin, cuatro viewports, errores, recuperación, personalización de valores, rechazo de servicio no disponible y latencia menor a dos segundos; las capturas y el reporte se guardan en `docs/evidencias/entrega-1/`. |

## Ejecutar

Requiere Node.js 20 o superior. Desde la raíz del repositorio:

```sh
npm run prototype
```

Abre `http://localhost:8081/prototipo-eval1.html`. Detén el servidor con `Ctrl+C`; los datos temporales se descartan.

## Validación responsiva y evidencia

La prueba `npm run test:prototype` automatiza el flujo de consulta y emisión con Edge/Chrome, revisa ausencia de desbordamiento horizontal en `375 × 812`, `768 × 1024`, `1024 × 768` y `1440 × 900`, y genera una captura de página completa por tamaño. También comprueba validación de identidad, indicador de carga, catálogo según turno, valor de demostración según perfil, respuesta vacía, error y recuperación, duplicidad, servicio fuera de turno, servicio asignado pero fuera de su ventana y latencia menor a dos segundos para consultar y emitir. En móvil el encabezado, controles y columnas se apilan; en tablet las tarjetas se presentan en dos columnas; en laptop y escritorio el panel usa dos regiones. La impresión oculta el formulario y produce un comprobante centrado.

La carpeta [`evidencias/entrega-1/`](evidencias/entrega-1/README.md) contiene las cuatro capturas y el reporte de la última ejecución, generados después de los cambios de catálogo por turno y valores por perfil. Las capturas representan emulación de viewport en navegador headless, no pruebas en dispositivos físicos.

## Archivos relevantes

- `frontend/prototipo-eval1.html`
- `frontend/prototipo/eval1.css`
- `frontend/prototipo/eval1.js`
- `frontend/prototipo/server.mjs`
