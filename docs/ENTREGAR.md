# Cómo entregar la Unidad 2 · Backend seguro

1. Abre la rama pública [`Entrega-2`](https://github.com/primo144/Proyecto-WWW/tree/Entrega-2).
2. Si la plataforma pide una URL, pega ese enlace en la actividad **Unidad 2**. Si pide un archivo, usa **Code → Download ZIP** desde esa rama o descarga [`Entrega-2.zip`](https://github.com/primo144/Proyecto-WWW/archive/refs/heads/Entrega-2.zip). Incluye el código, el informe, el manual, los diagramas Mermaid editables y la evidencia. Si el profesor pide el informe aparte, adjunta el formato que indique, conservando el código fuente de los diagramas en el ZIP o repositorio.
3. Verifica el envío en la actividad **Unidad 2**. El README de la rama funciona como índice para quien evalúa.

## Ruta de evaluación

- [Informe principal](INFORME_UNIDAD_2_BACKEND.md): portada y módulos 1–10; UML del dominio y servicios públicos, mapa de componentes, seguridad, persistencia, GraphQL y ADR de aplicabilidad de gRPC/analítica.
- [Anexo editable](ENTREGA_2_TRAZABILIDAD.md): contratos, ejemplos, permisos, diagramas del gateway, datos, secretos, SDL GraphQL y matriz requisito–prueba–evidencia.
- [Índice de pruebas](evidencias/entrega-2/README.md): API, interfaz, carga y cierre mensual. [Manual de usuario](MANUAL_USUARIO.md).
- [Inicio reproducible](../README.md#inicio): Docker Desktop/Compose, configuración local desde `.env.example` y cuentas ficticias. Deja las contraseñas Oracle de la plantilla para la prueba local; solo reemplaza `JWT_SECRET` y los seis `INTERNAL_TOKEN_*` por valores distintos de 32 caracteres o más. Mantén `.env` fuera de la entrega. Valida la SPA en `http://localhost:3000` y ejecuta `npm ci` y `./tests/oracle/run-entrega2-tests.ps1` en PowerShell.

**Alcance comprobado:** laboratorio local o CI con Oracle y datos ficticios. El correo está en `sandbox`. La estrategia TLS y de gestión de secretos de producción se documenta; no se presenta como un despliegue probado.
