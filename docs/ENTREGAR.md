# Cómo entregar la Unidad 1 · Prototipo frontend

1. Abre la rama pública [`Entrega-1`](https://github.com/primo144/Proyecto-WWW/tree/Entrega-1) y comprueba que el encabezado de GitHub indica `Entrega-1`.
2. Si la plataforma de la asignatura pide una URL, pega ese enlace en la actividad **Unidad 1**. Si pide un archivo, usa **Code → Download ZIP** desde esa rama o descarga [`Entrega-1.zip`](https://github.com/primo144/Proyecto-WWW/archive/refs/heads/Entrega-1.zip). El archivo incluye el código, el diseño y las evidencias. Si el profesor solicita un enlace de diseño aparte, añade el [wireframe HTML navegable](https://github.com/primo144/Proyecto-WWW/blob/Entrega-1/docs/prototipos/entrega-1.html) y señala cómo abrirlo.
3. Verifica que el enlace o archivo corresponda a la Unidad 1 antes de confirmar el envío.

## Ruta de evaluación

| Pauta | Qué revisar |
| --- | --- |
| Caso, actor, flujo, requisitos y decisiones (C1) | [README](../README.md#caso-actor-y-flujo) |
| Diseño previo y coherencia (C2, C6) | [Wireframe navegable](prototipos/entrega-1.html); descárgalo o abre el archivo dentro del ZIP en tu navegador. Incluye tres pasos y variantes móvil, tablet y escritorio. |
| Grilla, Box Model y Flexbox (C3–C5) | [Grilla documentada](../README.md#prototipo-e-implementación) y [CSS](../frontend/prototipo/eval1.css) |
| Modificaciones del DOM, servicios dummy y validación (C7–C9) | [JS](../frontend/prototipo/eval1.js), [API simulada](../frontend/prototipo/server.mjs) e [índice con las cuatro capturas](evidencias/entrega-1/README.md) |

Para demostrarlo, desde la carpeta extraída o clonada ejecuta `npm run prototype` con Node.js 20+ y abre <http://localhost:8081/prototipo-eval1.html>. Ingresa `EMP001`, consulta los servicios, emite un vale y muestra los escenarios de vacío y error con reintento. Para repetir la validación automática: `npm ci` seguido de `npm run test:prototype` con Chrome/Edge o Chromium disponible.
