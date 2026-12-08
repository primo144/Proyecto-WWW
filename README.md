# Entrega 1 — Levantamiento inicial y prototipo frontend

**Proyecto:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)

## Integrantes

- Cristobal Barahona — ROL USM `202373545-0`
- Renato Roggia — ROL USM `202204594-9`
- Isidora Villegas — ROL USM `202203026-7`
- Rodrigo Ramirez — ROL USM `202273526-0`

Este README reúne el levantamiento inicial, el alcance, las decisiones de interfaz, los servicios simulados, las instrucciones de ejecución y las evidencias de la Entrega 1. El prototipo representa una primera solución frontend acotada al caso; no pretende implementar el sistema completo.

**Para entregar o evaluar:** [guía de envío y mapa de la rúbrica](docs/ENTREGAR.md).

**Informe en PDF:** [Informe-Entrega-1.pdf](Informe-Entrega-1.pdf).

## Caso, actor y flujo

- **Caso:** Sistema de Emisión y Control de Vales de Alimentación para Libros Impresos S.A.
- **Actor principal:** funcionario de planta que trabaja por turnos.
- **Objetivo:** identificar sus servicios de alimentación disponibles y obtener el comprobante del vale.
- **Flujo:** ingresar código de funcionario → consultar servicios del turno → elegir un servicio disponible → emitir y visualizar el comprobante imprimible.
- **Requisitos abordados:** identificación demostrativa, catálogo personalizado por perfil y turno, horario y monto informados, emisión simulada, prevención de duplicados y bloqueo de servicios fuera de turno o ventana.

## Levantamiento inicial y decisiones de frontend

El alcance se limita al recorrido del funcionario para obtener un vale. Se identificaron estos concerns para orientar el prototipo:

- **Usabilidad y responsividad:** el recorrido debe poder completarse en móvil y escritorio. En móvil se priorizan la identificación y el catálogo en una columna; en escritorio, el catálogo y el comprobante aparecen en dos regiones.
- **Rendimiento:** la consulta y la emisión deben responder en menos de dos segundos en la demostración; el catálogo muestra únicamente los servicios asociados al turno.
- **Accesibilidad:** los campos tienen etiquetas, los mensajes usan regiones de estado o alerta y las acciones son controles HTML nativos.
- **Resiliencia:** la interfaz comunica carga, catálogo vacío y errores de servicio, y permite reintentar la consulta.
- **Integridad del vale:** la interfaz deshabilita servicios fuera de ventana y el servidor simulado vuelve a validar turno, horario y duplicados al emitir.

La decisión principal equilibra rapidez de uso con la prevención de vales inválidos: se muestran primero las opciones del turno, se informa cuándo no se puede emitir y la API simulada verifica de nuevo las reglas al procesar la acción.

## Diseño previo

**Herramienta de diseño previa (similar a Figma):** wireframe HTML navegable creado para este proyecto, disponible en [`docs/prototipos/entrega-1.html`](docs/prototipos/entrega-1.html). Permite navegar los 3 pasos del flujo, previsualizar los estados operacionales (normal, carga, vacío, error `503`, fuera de horario y tema nocturno de turno 3) y filtrar las vistas de móvil (`375 px`), tablet (`768 px`) y escritorio (`1440 px`) antes de la implementación funcional. El artefacto entregado es este HTML; no se usó ni se incluye un enlace a un archivo externo de Figma.

## Prototipo e implementación

- **Interfaz:** [`frontend/prototipo-eval1.html`](frontend/prototipo-eval1.html).
- **Estilos:** [`frontend/prototipo/eval1.css`](frontend/prototipo/eval1.css).
- **Lógica de interacción:** [`frontend/prototipo/eval1.js`](frontend/prototipo/eval1.js).
- **Servidor simulado:** [`frontend/prototipo/server.mjs`](frontend/prototipo/server.mjs).

La interfaz usa Bootstrap 5.3 y CSS propio:

- **Grid System:** grilla de 12 columnas; las regiones principales pasan de apiladas (`col-12`) a dos columnas (`col-lg-7` + `col-lg-5` desde `992 px`) y las tarjetas se redistribuyen en 2 columnas simétricas (`col-12 col-sm-6` desde `576 px`).
- **Box Model:** `box-sizing: border-box`, padding, bordes y límites de ancho para controlar dimensiones y evitar desbordes.
- **Flexbox:** alinea cabecera, formularios, tarjetas y acciones; algunos grupos se apilan en móvil (`@media max-width: 575.98px`).
- **JavaScript DOM:** consulta nodos, crea y actualiza tarjetas, estados y comprobantes durante la ejecución sin `innerHTML`. El contenido principal se genera a partir de las respuestas del servicio simulado.
- **Sistema visual:** papel cálido, tinta carbón y verde imprenta; los controles llevan bordes reforzados, éxito/error tienen icono y texto, y cada servicio suma icono y franja propia. El turno 3 activa un tema oscuro para uso nocturno.

### Conversión a grilla de 12 columnas (`c = 12 × w / W`) y coherencia con el diseño previo

Sobre un contenedor útil `container-xl` (`W ≈ 1320 px` en escritorio de `1440 px`, considerando gutters `g-4` / `g-3` de Bootstrap 5.3):

| Región / componente | Proporción (`w / W`) | Columnas (`12 × w / W`) | Clases Bootstrap | Comportamiento por breakpoint |
| --- | :---: | :---: | --- | --- |
| Zona consulta + catálogo | `58,3 %` | **7 cols** | `col-12 col-lg-7` | `12/12` en `< 992 px`; `7/12` desde `992 px` |
| Zona comprobante imprimible | `41,7 %` | **5 cols** | `col-12 col-lg-5` | `12/12` debajo en `< 992 px`; `5/12` lateral desde `992 px` |
| Tarjetas de servicios (2 por turno) | `50,0 %` | **6 cols** | `col-12 col-sm-6` | `12/12` (1 por fila) en `< 576 px`; `6/12` (2 simétricas) desde `576 px` |

El prototipo funcional agrega únicamente controles técnicos necesarios para evaluación que no alteran la jerarquía del diseño previo: el selector **Escenario de demostración** (para disparar catálogo vacío y error `503` sin tocar código), la nota **Entorno académico** (volatilidad en memoria), la franja **Decisiones de diseño** y el indicador **`CID`** (`X-Correlation-ID`) en el pie.

## Servicios simulados y estados

El servidor Node.js no requiere dependencias propias y mantiene los datos solo en memoria. Se reinician al detener el proceso. Las solicitudes incluyen `X-Correlation-ID`.

| Operación | Endpoint | Resultado relevante |
| --- | --- | --- |
| Identificación | `POST /api/demo/session` con `codigoFuncionario` | `200` para códigos de demostración; `401` para uno desconocido. |
| Consulta de servicios | `GET /api/demo/services` | Servicios y montos según turno y perfil; el selector permite escenario normal, vacío o error recuperable `503`. |
| Emisión | `POST /api/demo/vouchers` | `201` con comprobante; `409` si el mismo servicio ya fue emitido; `422` si no corresponde al turno o está fuera de ventana. |

La interfaz presenta carga, éxito, catálogo vacío y error con reintento. El bloqueo de emisión se representa en la UI y se valida también en el servidor simulado.

## Cuentas ficticias

No hay contraseñas ni base de datos real. Se pueden ingresar estos códigos de demostración:

| Código | Perfil | Turno de ejemplo |
| --- | --- | --- |
| `EMP001` | Obrero | Turno 1 (`08:00–16:00`) |
| `EMP002` | Administrativo | Turno 2 (`16:00–24:00`) |
| `EMP003` | Jefe | Turno 3 (`00:00–08:00`) |
| `SEC001` | Secretaría de Gerencia | Turno 1 (`08:00–16:00`) |

Los montos, horarios, perfiles e identidades son datos de demostración. No representan datos productivos ni reglas confirmadas con la empresa.

## Ejecución y validación

Requisitos: Node.js 20 o superior. Para levantar la demostración:

```bash
npm run prototype
```

Abre <http://localhost:8081/prototipo-eval1.html>.

Para ejecutar la prueba automatizada de navegador y regenerar las capturas y el reporte:

```bash
npm ci
npm run test:prototype
```

La suite recorre el flujo en Chromium/Chrome/Edge headless con viewports `375x812`, `768x1024`, `1024x768` y `1440x900`. Comprueba el desbordamiento horizontal, estados, emisión y tiempos de respuesta, y guarda las capturas y `responsive-report.json` en [`docs/evidencias/entrega-1/`](docs/evidencias/entrega-1/README.md).

El reporte ya incluido registra cuatro viewports aprobados y tiempos de consulta y emisión inferiores a dos segundos. La suite requiere que Chrome o Edge esté instalado; se puede indicar la ruta con `BROWSER_EXECUTABLE_PATH`.

## Alcance y límites

Esta Entrega 1 es un prototipo frontend con API simulada. No incluye autenticación real, backend de negocio, persistencia, integración productiva ni despliegue en infraestructura cloud. Al cerrar Node.js, el estado en memoria se descarta.
