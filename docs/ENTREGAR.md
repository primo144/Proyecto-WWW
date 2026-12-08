# Cómo entregar la Unidad 3 · Integración y validación

1. Abre la rama pública [`Entrega-3`](https://github.com/primo144/Proyecto-WWW/tree/Entrega-3).
2. Si la plataforma pide una URL, pega ese enlace en la actividad **Unidad 3**. Si pide un archivo, usa **Code → Download ZIP** desde esa rama o descarga [`Entrega-3.zip`](https://github.com/primo144/Proyecto-WWW/archive/refs/heads/Entrega-3.zip). El ZIP contiene la aplicación, el expediente, las capturas, los logs y las pruebas. Si piden el informe por separado, adjunta el formato indicado y el enlace o ZIP que conserva los archivos de evidencia.
3. Verifica el envío. Para la defensa, deja abierta la rama y el [índice de evidencias](evidencias/entrega-3/README.md). Los resultados entregados se pueden revisar directamente en GitHub sin descargar artefactos de Actions.

## Ruta de evaluación

1. [README](../README.md#inicio): arranque con .NET/Oracle, configuración local, cuentas ficticias y comandos. Para preparar el laboratorio deja las contraseñas Oracle de la plantilla y reemplaza `JWT_SECRET` y los seis `INTERNAL_TOKEN_*` por valores distintos de 32 caracteres o más. Instala las dependencias con `npm ci`.
2. [Informe](INFORME_UNIDAD_3_VALIDACION.md): etapas 1–7, línea base, tres recorridos críticos, protocolos, resultados, incidencias, métricas, limitaciones, aportes y guion de defensa.
3. [Matriz editable](TRAZABILIDAD_UNIDAD_3.csv) y [modelo C4](arquitectura/libros-impresos-c4.dsl).
4. [RUN17](evidencias/entrega-3/RUN17/summary.json) y [RUN18](evidencias/entrega-3/RUN18/summary.json): dos restauraciones independientes, 10/10 cada una, con móvil/escritorio invertidos. El índice conecta los resultados con capturas y logs depurados mediante `X-Correlation-ID`.
5. Repite los ciclos desde una base de pruebas con `./tests/oracle/run-entrega3-cycle.ps1` (PowerShell) o `bash tests/oracle/run-entrega3-cycle.sh`. Los archivos nuevos van a `docs/evidencias/RUNS_ENTREGA_3/`. Si trabajas desde un ZIP, es posible ejecutar las pruebas; para verificar automáticamente el commit y la limpieza del árbol, usa el clon Git de esta rama.

### Defensa: orden sugerido

1. Muestra la versión y los componentes del despliegue.
2. Inicia desde la SPA: carga el resumen GraphQL, emite un vale y muestra que permanece tras recargar.
3. En Caja, muestra el fallo controlado de `payments`, el reintento y su única liquidación. Relaciona una captura y el log con el folio o `X-Correlation-ID`.
4. Muestra el cambio en el panel de auditoría y explica una incidencia, su corrección y la regresión. Declara el alcance local, los viewports emulados y el correo en `sandbox`.
