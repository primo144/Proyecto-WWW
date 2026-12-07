# Entrega 1 — Prototipo frontend responsivo y dinámico

## 1. Caso, actor y flujo elegido

- **Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.).
- **Actor principal:** Funcionario de planta que trabaja en modalidad de tres turnos rotativos (24/7).
- **Objetivo:** Identificarse, ver los servicios de alimentación disponibles para su turno y emitir el comprobante imprimible de su vale.
- **Flujo:** Ingresar código de funcionario → consultar servicios del turno → elegir un servicio disponible → emitir y ver el comprobante imprimible.
- **Requisitos cubiertos en el prototipo:** identificación demostrativa por código, tiempo de respuesta menor a 2 segundos (RF2), valorización diferenciada por perfil y ventana horaria del turno (RF3/RF8/RF13), y registro simulado del vale con bloqueo de duplicados (RF7).

## 2. Architectural concerns del front-end y trade-off principal (C1)

- **Usabilidad y responsividad:** el flujo completo funciona en móvil y escritorio; en móvil se apilan identificación y catálogo en una columna (`12/12`), y en escritorio aparecen en dos regiones (`7/12` + `5/12`).
- **Rendimiento (`< 2 s`):** CSR ligero con HTML semántico + Bootstrap 5.3 CSS + ES modules nativos (`eval1.js`) sin bundler ni framework pesado; evita peso inicial innecesario y mantiene consulta y emisión bajo `1 s`.
- **Resiliencia y degradación:** estados explícitos de **carga**, **catálogo vacío**, **error (`401`, `409`, `422`, `503`)** y botón de **reintento** que conserva el código ingresado.
- **Accesibilidad y sistema visual:** etiquetas explícitas, `role="status"` / `role="alert"`, `aria-live="polite"`, paleta de papel cálido, tinta carbón y verde imprenta con iconos/franjas por servicio (`☀`, `◉`, `☕`, `☾`), tema nocturno automático para el Turno 3 (`body.night-shift`) y estilos `@media print`.
- **Seguridad y observabilidad:** construcción DOM segura sin `innerHTML` (prevención XSS) y propagación visible de `X-Correlation-ID`.
- **Trade-off asumido:** se eligió HTML/CSS/JS DOM nativo en vez de un framework SPA o SSR, sacrificando reactividad declarativa a cambio de cero paso de compilación, menor peso y cumplimiento holgado de `< 2 s`.

## 3. Diseño previo navegable, grilla de 12 columnas y coherencia (C2–C6)

El diseño previo navegable está en [`docs/prototipos/entrega-1.html`](prototipos/entrega-1.html): permite recorrer los **3 pasos del flujo**, alternar los **estados operacionales** (Turno 1, Turno 2 fuera de horario, Turno 3 nocturno, carga, vacío y error `503`) y filtrar las vistas de **Móvil (`375 px`)**, **Tablet (`768 px`)** y **Escritorio (`1440 px`)**.

### Conversión a grilla de 12 columnas (`c = 12 × w / W`)
Sobre el contenedor `container-xl` (`W ≈ 1320 px` útiles en escritorio de `1440 px`, considerando gutters `g-4` / `g-3` de Bootstrap 5.3):

| Región / componente | Proporción (`w / W`) | Columnas (`12 × w / W`) | Clases Bootstrap | Comportamiento por breakpoint |
| --- | :---: | :---: | --- | --- |
| Zona consulta + catálogo | `58,3 %` | **7 cols** | `col-12 col-lg-7` | `12/12` en `< 992 px`; `7/12` desde `992 px` |
| Zona comprobante imprimible | `41,7 %` | **5 cols** | `col-12 col-lg-5` | `12/12` debajo en `< 992 px`; `5/12` lateral desde `992 px` |
| Tarjetas de servicios (2 por turno) | `50,0 %` | **6 cols** | `col-12 col-sm-6` | `12/12` (1 por fila) en `< 576 px`; `6/12` (2 simétricas) desde `576 px` |

El prototipo funcional vive en [`frontend/prototipo-eval1.html`](../frontend/prototipo-eval1.html), [`frontend/prototipo/eval1.css`](../frontend/prototipo/eval1.css) y [`frontend/prototipo/eval1.js`](../frontend/prototipo/eval1.js):
- **Grid System:** macroestructura `7/5` en escritorio y tarjetas simétricas `col-12 col-sm-6`.
- **Box Model:** `box-sizing: border-box`, `max-width`, `min-height`, `min-width: 0`, `clamp()` y bordes consistentes.
- **Flexbox:** cabecera, panel de escenario, formularios, interior de tarjetas, recibo y apilado móvil (`@media max-width: 575.98px`).
- **JavaScript DOM:** todo el catálogo, estados y comprobante se construyen en runtime con `querySelector`, `createElement`, `textContent`, `replaceChildren`, `append` y `addEventListener`.
- **Diferencias técnicas justificadas respecto del wireframe:** el prototipo ejecutable agrega el selector **Escenario de demostración** (para probar vacío y error `503` sin tocar código), la nota **Entorno académico**, la franja **Decisiones de diseño** y el indicador `CID`.

## 4. API simulada (C8)

Servidor Node.js sin dependencias en [`frontend/prototipo/server.mjs`](../frontend/prototipo/server.mjs) (estado en memoria, latencia simulada de `240 ms`, `X-Correlation-ID`):

| Operación | Endpoint simulado | Qué responde |
| --- | --- | --- |
| Salud | `GET /api/demo/health` | `200 { status: "ok" }`; si falla, actualiza indicador sin romper el DOM |
| Identificación | `POST /api/demo/session` `{ "codigoFuncionario": "EMP001" }` | `200` con perfil y turno de prueba; `401` si el código no existe |
| Consulta normal | `GET /api/demo/services?scenario=success&codigoFuncionario=EMP001` | `200` con los 2 servicios del turno, horarios y valor CLP según perfil |
| Catálogo vacío | `GET /api/demo/services?scenario=empty&codigoFuncionario=EMP001` | `200` con `services: []` para estado vacío |
| Error con reintento | `GET /api/demo/services?scenario=error&codigoFuncionario=EMP001` | Primer intento `503` con botón de reintento; al reintentar devuelve `200` |
| Emitir vale | `POST /api/demo/vouchers` | `201` con comprobante; `409` duplicado; `422` fuera de turno o fuera de ventana |

### Supuestos del prototipo
- Cuentas ficticias: `EMP001` (Obrero, T1), `EMP002` (Administrativo, T2), `EMP003` (Jefe, T3, activa tema nocturno) y `SEC001` (Secretaría de Gerencia, T1).
- Los datos viven en memoria mientras corre Node; caja, administración, correos e impresión física quedan fuera de esta primera entrega.

## 5. Cómo ejecutarlo y evidencias (C9)

```powershell
# Levantar el prototipo manualmente
npm run prototype
# Abrir http://localhost:8081/prototipo-eval1.html

# Correr las pruebas responsivas automatizadas y regenerar capturas
npm ci
npm run test:prototype
```

El detalle de los 4 viewports (`375x812`, `768x1024`, `1024x768` nocturno y `1440x900` simétrico) clasificando qué **escala**, **refluye** y **se transforma** está en [`docs/evidencias/entrega-1/README.md`](evidencias/entrega-1/README.md).
