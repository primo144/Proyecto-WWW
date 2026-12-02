# Entrega 1 · Prototipo frontend responsivo y dinámico

**Proyecto:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)  
**Integrantes:** Cristobal Barahona (202373545-0), Renato Roggia, Isidora Villegas, Rodrigo Ramirez

Esta rama contiene el prototipo web responsivo y la API simulada en memoria para la Evaluación 1. El resto de los archivos heredados de `main` se conservan aparte como base para las entregas siguientes.

## Documentación y archivos de la entrega

- [Informe de Entrega 1 (Frontend y prototipo)](docs/ENTREGA_1_FRONTEND.md)
- [Diseño previo local (equivalente a Figma)](docs/prototipos/entrega-1.html)
- [Evidencias y capturas en 4 viewports](docs/evidencias/entrega-1/README.md)
- [Integración continua (CI)](docs/CI.md)
- [Enunciados del Caso 18 y rúbricas](docs/enunciados/)

## Qué incluye el prototipo

- **Diseño previo (`docs/prototipos/entrega-1.html`):** muestra el flujo de 3 pasos (identificación → servicios del turno → comprobante) y cómo se ordenan los bloques en móvil, tablet y escritorio.
- **Interfaz responsiva (`frontend/prototipo-eval1.html`, `frontend/prototipo/eval1.css`, `frontend/prototipo/eval1.js`):**
  - **Grid System:** grilla de 12 columnas de Bootstrap 5.3 para dividir las vistas y reacomodar las tarjetas por tamaño de pantalla.
  - **Box Model:** espacios, bordes, `box-sizing: border-box` y anchos máximos controlados desde `eval1.css`.
  - **Flexbox:** alineación interna de la cabecera, formularios, tarjetas y botones (apilados en móvil).
  - **JavaScript DOM:** `eval1.js` crea y actualiza tarjetas, estados de carga/vacío/error y comprobantes usando `querySelector`, `createElement`, `append` y `addEventListener`, sin datos escritos a mano en el HTML.
- **API simulada (`frontend/prototipo/server.mjs`):** servidor Node.js sin dependencias que guarda el estado en memoria y cubre:
  - Identificación (`POST /api/demo/session`), con `401` si el código no existe.
  - Consulta de servicios según turno y perfil (`GET /api/demo/services`), con selector visible para probar respuesta normal, catálogo vacío y error `503` con botón de reintento.
  - Emisión de vale (`POST /api/demo/vouchers`), bloqueo de duplicado (`409`) y rechazos `422` (`SERVICIO_FUERA_DE_TURNO` y `SERVICIO_FUERA_DE_HORARIO`).

## Cuentas ficticias del prototipo

En esta etapa no hay contraseñas ni base de datos real; basta ingresar uno de estos códigos de prueba:

| Código | Perfil | Turno de ejemplo |
| --- | --- | --- |
| `EMP001` | Obrero | Turno 1 (`08:00–16:00`) |
| `EMP002` | Administrativo | Turno 2 (`16:00–24:00`) |
| `EMP003` | Jefe | Turno 3 (`00:00–08:00`) |
| `SEC001` | Secretaría de Gerencia | Turno 1 (`08:00–16:00`) |

## Cómo ejecutarlo y probarlo

Requiere Node.js 20 o superior.

1. **Levantar el prototipo manualmente:**
   ```powershell
   npm run prototype
   ```
   Luego abre `http://localhost:8081/prototipo-eval1.html`.

2. **Correr la prueba responsiva automática:**
   ```powershell
   npm ci
   npm run test:prototype
   ```
   Ejecuta el flujo completo en Chromium/Chrome/Edge headless sobre 4 anchos (`375x812`, `768x1024`, `1024x768` y `1440x900`), revisa que no haya desbordamiento horizontal, valida los errores y guarda las capturas junto con `responsive-report.json` en `docs/evidencias/entrega-1/`.

## Integración continua

El workflow en `.github/workflows/ci.yml` valida dependencias, compilación y la prueba responsiva en Chromium en cada push o pull request (más detalles en [`docs/CI.md`](docs/CI.md)).

## Alcance

Esta entrega no usa backend ni base de datos real: los datos viven solo en memoria mientras corre Node y se reinician al detener el servidor. Las capturas corresponden a emulación de viewports en navegador headless.
