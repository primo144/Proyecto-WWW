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
| Validación de turno/ventana | `POST /api/demo/vouchers` con servicio no asignado al turno o fuera de ventana | `422`; servicio no emitible queda deshabilitado en la interfaz |

Cada solicitud propaga o genera `X-Correlation-ID`. El selector visible permite comprobar normal, vacío y error sin editar código.

## Supuestos explícitos del prototipo

- EMP001, EMP002, EMP003 y SEC001 son identidades ficticias; el prototipo no valida passwords ni crea sesiones reales.
- Perfiles/turnos: EMP001/OBRERO/1, EMP002/ADMINISTRATIVO/2, EMP003/JEFE/3 y SEC001/SECRETARIA_GERENCIA/1.
- El servicio devuelve sólo los dos servicios asignados al turno y tarifa del perfil. Horarios, valores CLP y la bandera fija `disponibleAhora` son ilustrativos, no datos oficiales ni lectura del reloj.
- Emisión fuera de turno o con `disponibleAhora=false` recibe 422; la UI deshabilita ese botón. Error temporal devuelve 503 una vez por usuario y luego permite reintentar.
- El estado se guarda en memoria hasta cerrar Node. No hay base de datos, cajero, visitantes, impresión física, auditoría, rendición ni integración de correo en este prototipo.
- Las cuatro dimensiones de viewport son emulación headless; no certifican teléfonos, tótems ni impresoras.

## Trazabilidad de la rúbrica

| Criterio | Evidencia de la entrega |
| --- | --- |
| C1 · Flujo y concerns (5 %) | Un flujo acotado de funcionario; se priorizan rapidez, legibilidad y recuperación del servicio. |
| C2 · Diseño previo (15 %) | El HTML equivalente a herramienta de diseño contiene flujo y frames móvil, tablet y escritorio. |
| C3 · Grid (15 %) | Bootstrap de 12 columnas, reflujo por breakpoint y cuatro screenshots/reporte. |
| C4 · Box Model (10 %) | `box-sizing`, límites, padding y bordes en `eval1.css`. |
| C5 · Flexbox (10 %) | Alineación de controles, tarjetas y acciones; apilamiento móvil. |
| C6 · Coherencia (10 %) | Mismos pasos y jerarquía en diseño local y UI funcional. |
| C7 · DOM (15 %) | `eval1.js` crea tarjetas, estados y recibo desde datos HTTP sin recarga. |
| C8 · API dummy (10 %) | Consulta, emisión, vacío, error/reintento, personalización, reglas negativas y duplicado. |
| C9 · Calidad (10 %) | Flujo fin a fin, cuatro viewports, carga, latencia <2 s y errores controlados. |

## Ejecutar

Requiere Node.js 20 o superior. Desde la raíz del repositorio:

```sh
npm run prototype
```

Abre `http://localhost:8081/prototipo-eval1.html`. Detén el servidor con `Ctrl+C`; los datos temporales se descartan.

## Validación responsiva y evidencia

La prueba `npm run test:prototype` automatiza el flujo de consulta y emisión con Edge/Chrome, revisa ausencia de desbordamiento horizontal en `375 × 812`, `768 × 1024`, `1024 × 768` y `1440 × 900`, y genera una captura de página completa por tamaño. También comprueba identidad inválida, carga, catálogo por turno/perfil, servicio fuera de turno y de ventana, catálogo vacío, error y recuperación, duplicidad y latencia menor a dos segundos. En móvil el encabezado, controles y columnas se apilan; en tablet las tarjetas se presentan en dos columnas; en laptop y escritorio el panel usa dos regiones y el catálogo cambia el número de tarjetas por fila. La impresión oculta el formulario y produce un comprobante centrado.

La carpeta [`evidencias/entrega-1/`](evidencias/entrega-1/README.md) contiene las capturas y el reporte de la última ejecución. Los viewports son emulación de navegador headless, no pruebas en dispositivos físicos.

## Archivos relevantes

- `frontend/prototipo-eval1.html`
- `frontend/prototipo/eval1.css`
- `frontend/prototipo/eval1.js`
- `frontend/prototipo/server.mjs`
