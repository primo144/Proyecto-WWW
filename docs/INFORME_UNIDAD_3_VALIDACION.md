# Informe de integración y validación · Unidad 3

**Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)  
**Integrantes:** Cristobal Barahona (202373545-0), Renato Roggia, Isidora Villegas, Rodrigo Ramirez  
**Evolución de versiones:** `6f640fb` (base) → `73b638d` (Entrega 1) → `1bc3226`/`0a1ce4b`/`1485899`/`827d7b2` (Entrega 2) → `Entrega-3` (el commit probado queda guardado en `RUN17/summary.json` y `RUN18/summary.json`).

En este informe mostramos cómo integramos el frontend responsivo con el backend en .NET/Oracle y cómo validamos cada flujo siguiendo la cadena **Requisito → criterio de aceptación → prueba → ejecución → evidencia → conclusión**.

## Etapa 1 — Línea base y alcance

### Entorno que usamos

| Componente | Detalle |
| --- | --- |
| Frontend | HTML5, CSS3, Bootstrap 5.3 y JS modular servido por Nginx en `:3000` |
| API Gateway | ASP.NET Core 10 en `:8080` (único puerto backend abierto al host) |
| Microservicios | `auth`, `clients`, `inventory`, `orders` y `payments` corriendo en red privada `private_net` |
| GraphQL Gateway | Hot Chocolate en `:4006` dentro de `private_net` |
| Base de datos | Oracle Database Free 23.26.4 con 5 esquemas/usuarios separados |
| Navegador de pruebas | Chrome headless `158.0.8127.37` (emulando 4 tamaños de pantalla) |
| Cuentas y correo | Datos ficticios cargados con `db-seed` y `db-reset`; correo en modo `sandbox` |
| Analítica y gRPC | No aplican según el ADR-001 de la Unidad 2 |

Para dejar la base de datos en su estado inicial usamos: `docker compose --profile tools run --build --rm db-reset`. El archivo `.env` queda solo en local y fuera de Git.

### Inventario de flujos del caso

| Flujo | Requisitos | Rol / pantalla | Qué datos toca | Riesgo y estado final |
| --- | --- | --- | --- | --- |
| F01 autenticar | RF01, RF10 | Todos · P01 Login | Cuenta y sesión | Alto · login, refresh rotado, logout y rechazo sin sesión probados |
| F02 resumen de turno | RF01, RF03, RF08 | Funcionario · P02 Tótem | Ficha, turno, horarios, tarifas y vales | Alto · GraphQL real entre 4 servicios y manejo de error parcial probados |
| F03 emitir/imprimir vale | RF02, RF07, RF08, RF13 | Funcionario · P02 Tótem | `ORDERS_SVC.VOUCHERS` | Crítico · emisión desde UI, persistencia en BD, bloqueo de duplicados y fuera de horario |
| F04 canjear en caja | RF12, RF04 | Cajero · P03 Caja | Vale, canje, items y pago | Crítico · UI, precios desde `inventory`, pago en `payments` y auditoría |
| F05 vales adicionales | RF05 | Admin y funcionario · P04/P02 | Vales adicionales | Medio · creación en Admin e impresión en Tótem probados desde UI |
| F06 servicio extensible | RF03, RF09 | Admin · P04 | Servicio, ventanas y tarifas | Medio · probado en API y disponible en Admin |
| F07 multi-vale y sucursales | RF06, RF11 | Secretaria · P02 | Vales en `CENTRAL` y `NORTE` | Alto · dos beneficiarios distintos, límite de repetición y sucursal `NORTE` |
| F08 auditoría y avisos | RF04, RF14 | Admin · P04 | Auditoría y notificaciones | Medio · auditoría/GraphQL/SP probados; envío SMTP real queda en sandbox |
| F09 permisos y fallos | RF01, RF10 | Todos · P01–P04 | Sesión y datos privados | Crítico · IDOR, roles, acceso anónimo y caída controlada de `payments` |

### Los 3 recorridos críticos que probamos a fondo

1. **Lectura y permisos:** iniciar sesión → cargar `miResumenComensal` por GraphQL → revisar sucursales, tarifas y vales → comprobar que se rechacen accesos sin sesión, consultas ajenas (IDOR) y rutas de otro rol.
2. **Cambio de estado completo:** emitir un vale en el Tótem → verificar en otra lectura que quedó guardado en Oracle → buscarlo en Caja → cotizar productos desde `inventory` → liquidar en `payments` → comprobar el canje y el registro en auditoría.
3. **Fallo y recuperación:** detener `payments-service` justo antes de confirmar una venta → verificar que Caja muestre un error entendible con su ID de correlación, que REST devuelva `504`, GraphQL devuelva `partialErrors` y el vale siga `IMPRESO` → volver a levantar `payments-service` → reintentar el mismo carrito y confirmar que se guarda un único pago.

## Etapa 2 — Criterios de aceptación y pruebas

Antes de correr las pruebas finales definimos qué resultado concreto debía dar cada caso (`P01`–`P10` en el runner de navegador de Entrega 3, además de las 32 pruebas de API de Entrega 2):

| Criterio | Qué tiene que pasar | Prueba en RUN17/RUN18 |
| --- | --- | --- |
| CA01 acceso público y rechazo | `/health` responde `200`; consultar órdenes sin sesión devuelve `401` | P01 |
| CA02 multi-vale y sucursales | `SEC001` emite 2 vales para visitas distintas en `CENTRAL` y `NORTE`; repetir el mismo beneficiario da `409` | P02 |
| CA03 horario del turno | Funcionario de turno 1 intenta emitir `CENA1` a las 21:00 (turno 2) y recibe `422` | P03 |
| CA04 responsividad y GraphQL | El Tótem muestra el resumen del titular en `375x812`, `768x1024`, `1024x768` y `1440x900` sin scroll horizontal | P04 |
| CA05 emisión RF2 y persistencia | Emitir en el Tótem genera vale `IMPRESO`, vista de impresión y registro real en Oracle en `< 2000 ms` | P05 |
| CA06 controles negativos | Vale duplicado da `409`, ficha ajena da `403` y auditoría con rol funcionario da `403` | P06 |
| CA07 caída de `payments` | Gateway responde `504`, Caja muestra `UPSTREAM_UNAVAILABLE`, GraphQL avisa en `partialErrors` y el vale no cambia | P07 |
| CA08 recuperación | Al levantar `payments`, el mismo carrito se reintenta una vez, el vale pasa a `CANJEADO` y queda 1 pago `LIQUIDADO` | P08 |
| CA09 vale adicional | Admin crea un vale adicional desde la UI y el beneficiario lo imprime en el Tótem | P09 |
| CA10 vuelta al panel | Admin vuelve al panel de auditoría tras la recuperación sin errores JS en consola | P10 |

Cada prueba guarda capturas de pantalla y `X-Correlation-ID`. Además, en Entrega 2 dejamos las 32 pruebas de API (`RUN_UNIT2_2026-11-30T00-18-36-378Z`) cubriendo creación ligada de empleados, desayuno del turno 3, saldo a favor, procedimiento PL/SQL y prueba de carga.

## Etapa 3 — Integración incremental y cambios hechos

Durante la integración fuimos anotando cada problema que apareció al conectar la SPA real con el backend y cómo lo arreglamos:

| Paso | Qué conectamos | Qué problema salió / qué ajustamos | Estado |
| --- | --- | --- | --- |
| BASE | Contratos .NET y Oracle | Propagamos `X-Correlation-ID`, bloqueamos campos extra en JSON y dejamos todos los cálculos en servidor | Listo |
| INT-01 | Tótem ↔ GraphQL | El Tótem pedía el campo `canjeadoEn` y faltaba en el DTO de GraphQL (`RUN01`); lo agregamos | Corregido y probado |
| INT-02 | Test de error en UI | El test buscaba un atributo `role="alert"` pero la UI mostraba `.state-error` (`RUN02`); corregimos el selector del test | Corregido y probado |
| INT-03 | Vale adicional (`CU7`) | El formulario dejaba preseleccionado `SEC001` pero el test intentaba imprimir como `EMP001` (`RUN07`); ajustamos el test para leer el beneficiario real | Corregido y probado |
| INT-04 | `orders` → `payments` | Clasificamos timeouts (`504`) y servicio caído (`503`) para no marcar el vale como canjeado si falla el pago | Verificado en P07/P08 |
| INT-05 | Refresh de sesión | La SPA guarda el refresh token rotado en `sessionStorage` | Verificado en Entrega 2 |
| INT-06 | Alta Admin (`Clients` → `Auth`) | `clients` crea la ficha y llama internamente a `auth` para usar el mismo ID; no dejamos alta suelta sin ficha | Verificado en Entrega 2 |
| INT-07 | Desayuno turno 3 | Agregamos en `SeedRunner` la ventana `04:00–08:00` para el desayuno del turno 3 | Verificado en E1 y E2 |
| INT-08 | Recarga tras emitir | Probamos recargar el navegador después de emitir el vale para confirmar que sigue apareciendo desde Oracle | Verificado en RUN17/RUN18 |

## Etapa 4 — Ejecución y evidencias

El script `.\tests\oracle\run-entrega3-cycle.ps1` resetea Oracle, pone `orders` y `graphql` en modo `Testing` con reloj simulado a las `21:00` de Santiago y corre dos ciclos completos independientes:

- **`RUN17`:** Emisión en Tótem con pantalla móvil (`375x812`) y canje en Caja en escritorio (`1440x900`) → **10/10 aprobadas** ([`RUN17/summary.json`](evidencias/entrega-3/RUN17/summary.json)).
- **`RUN18`:** Emisión en escritorio (`1440x900`) y canje en móvil (`375x812`) → **10/10 aprobadas** ([`RUN18/summary.json`](evidencias/entrega-3/RUN18/summary.json)).

El índice de capturas y corridas está en [`docs/evidencias/entrega-3/README.md`](evidencias/entrega-3/README.md), y la matriz completa en [`TRAZABILIDAD_UNIDAD_3.csv`](TRAZABILIDAD_UNIDAD_3.csv). No guardamos contraseñas ni tokens en los reportes.

## Etapa 5 — Incidencias y regresión

| Incidencia | Dónde apareció | Qué pasó y por qué | Qué cambiamos | Validación posterior |
| --- | --- | --- | --- | --- |
| `INC-01` | `RUN01/` | GraphQL devolvía HTTP 400 porque el Tótem pedía `canjeadoEn` y el DTO no lo traía | Agregamos `canjeadoEn` al DTO en backend | `P04`/`P05` en `RUN17` y `RUN18` (`RUN01/` se dejó guardado) |
| `INC-02` | `RUN02/` | El mensaje de error sí salía en Caja, pero el script buscaba `[role="alert"]` en vez de `.state-error` | Corregimos el selector en el test sin cambiar el criterio funcional | `P07` en `RUN17` y `RUN18` (`RUN02/` guardado) |
| `INC-03` | `RUN07/` | El test intentaba imprimir como `EMP001` un vale emitido para `SEC001` | El test ahora lee el beneficiario devuelto por la API | `P09` en `RUN17` y `RUN18` (`RUN07/` guardado) |
| `INC-04` | `RUN_UNIT2_23-44` / `23-45` | `P25` dio `403` en vez de `404` porque había quedado un contenedor viejo de `gateway` corriendo | Actualizamos `run-entrega2-tests.ps1` para reconstruir `gateway` antes de probar | `RUN_UNIT2_2026-11-30T00-18-36-378Z` (32/32 aprobadas) |

Las corridas previas (`RUN01`–`RUN16`) se conservan como registro de desarrollo, pero las métricas finales se calculan solo sobre `RUN17` y `RUN18`.

## Etapa 6 — Indicadores, conclusiones y limitaciones

### Indicadores pedidos en la pauta (alcance RF01–RF14)

| Indicador | Cómo se calcula | Resultado | Qué significa |
| --- | --- | ---: | --- |
| Cobertura del diseño | 14 requisitos con criterio y prueba / 14 totales | **100 %** | Todos los requisitos del caso tienen prueba definida |
| Ejecución del plan | 10 pruebas distintas ejecutadas (P01–P10) / 10 planificadas | **100 %** | No quedó ninguna prueba sin correr ni bloqueada |
| Aprobación observada | 10 pruebas distintas aprobadas / 10 ejecutadas | **100 %** | Tanto `RUN17` como `RUN18` pasaron 10/10 (20/20 en total) |
| Logro demostrado | 13 requisitos demostrados por completo / 14 en alcance | **92,9 %** | `RF14` queda como parcial porque los correos corren en `sandbox` |

### Conclusiones por flujo

- **Tótem:** La carga por GraphQL, la ficha/turno del trabajador, el bloqueo por horario o duplicado, la emisión en `< 2 s` y la persistencia al recargar la página funcionan de punta a punta.
- **Caja:** El cajero busca el vale, arma el carrito con precios que calcula el servidor, ve diferencia o saldo a favor, recibe un error claro si `payments` se cae y puede reintentar sin duplicar cobros cuando vuelve.
- **Adicionales y multi-vale:** Admin puede crear vales adicionales y el titular imprimirlos en el tótem; `SEC001` puede emitir para distintas visitas y sucursales (`CENTRAL` y `NORTE`).
- **Seguridad y GraphQL:** Se probó el rechazo sin token, con rol insuficiente, intentos de ver datos ajenos (IDOR) y consultas GraphQL muy profundas o con demasiados alias.
- **Avisos semanales (`RF14`):** El procedimiento PL/SQL en Oracle genera los resúmenes semanales y el adaptador los marca como `ENVIADO_SANDBOX`, pero falta conectarlo a un servidor de correo real.

### Limitaciones (amenazas a la validez)

1. Probamos con 7 cuentas y pocos datos de ejemplo, no con 500 o 1.000 usuarios reales al mismo tiempo.
2. Todo corrió en Docker Desktop en local; no medimos latencia real entre dos sucursales por internet/VPN.
3. Los 4 tamaños de pantalla se probaron emulándolos en Chrome headless, no en celulares reales ni en un tótem físico con impresora térmica (el botón de imprimir prueba `window.print()` y el CSS `@media print`).
4. La caída de `payments` se simuló parando su contenedor con Docker.
5. Los correos están en modo `sandbox`, así que no probamos entrega SMTP real.
6. Las pruebas las armamos nosotros mismos (el mismo equipo que programó el sistema), aunque todas validan contra respuestas reales de Oracle y no contra mocks.
7. Los secretos locales se pasan por `.env` y no con un gestor de secretos productivo, y tampoco hicimos pruebas con usuarios finales reales para medir los tiempos de aprendizaje (`< 4 h`) o tasa de error (`< 1 %`).

## Etapa 7 — Guion para la defensa

Orden sugerido para mostrar el sistema funcionando:

1. Mostrar los contenedores con `docker compose ps` y `Invoke-RestMethod http://localhost:8080/health`, explicando que solo el frontend (`3000`) y el gateway (`8080`) están abiertos.
2. Entrar al Tótem en vista móvil, mostrar cómo carga `miResumenComensal` por GraphQL y emitir un vale, luego recargar y verificar que sigue ahí.
3. Ir a Caja, agregar productos, detener `payments-service` antes de confirmar, mostrar el mensaje de error con su `X-Correlation-ID` y que el vale sigue `IMPRESO`.
4. Volver a levantar `payments-service`, apretar confirmar con el mismo carrito y mostrar que quedó un solo pago `LIQUIDADO` y se refleja en el panel de Auditoría.
5. Mostrar el caso multi-vale de `SEC001` entre sucursales y un vale adicional creado desde Admin, explicando cómo se evita emitir o canjear dos veces.
6. Tomar una fila de [`TRAZABILIDAD_UNIDAD_3.csv`](TRAZABILIDAD_UNIDAD_3.csv) y recorrer desde el requisito hasta el archivo JSON/captura en `docs/evidencias/`, mostrando también una de las incidencias guardadas (`RUN01` o `RUN02`).
7. Comentar honestamente las limitaciones (correo sandbox, datos de prueba, Docker local) y por qué elegimos no usar Big Data ni gRPC.

Además, el repositorio incluye el workflow de GitHub Actions ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) que compila todo y vuelve a ejecutar las suites en cada cambio a `Entrega-3`.
