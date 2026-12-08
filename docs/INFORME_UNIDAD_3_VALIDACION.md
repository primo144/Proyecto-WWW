# Informe de integración y validación · Unidad 3

**Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)  
**Integrantes:** Cristobal Barahona (`202373545-0`), Renato Roggia (`202204594-9`), Isidora Villegas (`202203026-7`), Rodrigo Ramirez (`202273526-0`)\
**Evolución de versiones:** `6f640fb` (base) → `73b638d` (Entrega 1) → `1bc3226`/`0a1ce4b`/`1485899`/`827d7b2` (Entrega 2) → `10d44e3`/`6c0b75f` (Entrega 3 inicial) → `155cf67` (integración mejoras E1) → `3572d0f` (integración mejoras E2, 33/33) → **`Entrega-3` final** (el commit exacto probado queda registrado en `codeCommit` de `RUN17/summary.json` y `RUN18/summary.json` con `sourceWorktreeClean: true`).

En este informe demostramos la integración de extremo a extremo del frontend responsivo con el backend en .NET 10 + Oracle Database Free 23, siguiendo estrictamente la cadena: **Requisito → criterio de aceptación → prueba → ejecución → evidencia → conclusión**.

---

## Etapa 1 — Línea base y alcance

### Ficha del entorno y versiones

| Componente | Tecnología / versión | Rol en la integración |
| --- | --- | --- |
| Frontend (SPA) | HTML5, CSS3, Bootstrap 5.3 y JS modular sobre Nginx (`:3000`) | Interfaz responsiva real (`P01` Login, `P02` Tótem, `P03` Caja, `P04` Admin) |
| API Gateway | ASP.NET Core 10 Minimal API (`:8080`, `public_net`) | Único puerto backend expuesto al host; CORS, rate limiting, verificación JWT y propagación de `X-Correlation-ID` |
| Microservicios privados | `auth` (`:4001`), `clients` (`:4002`), `inventory` (`:4003`), `orders` (`:4004`), `payments` (`:4005`) | Ejecución real aislada en `private_net` con validación de `x-internal-service-token` |
| GraphQL Gateway | ASP.NET Core 10 + Hot Chocolate (`:4006`, `private_net`) | Agregación real de 4 servicios (`miResumenComensal`, `detalleVale`), límites de consulta y `partialErrors` |
| Base de datos | Oracle Database Free `23.26.4` (`oracle:1521/FREEPDB1`) | 5 esquemas/usuarios separados (`AUTH_SVC`, `CLIENTS_SVC`, `INVENTORY_SVC`, `ORDERS_SVC`, `PAYMENTS_SVC`) |
| Secretos | Archivo `.env` local (fuera de Git) / variables efímeras en CI | `JWT_SECRET`, `INTERNAL_TOKEN_*` (≥ 32 caracteres) y credenciales de Oracle |
| Navegador de pruebas | Chrome/Chromium headless vía `playwright-core` | Emulación explícita de 4 viewports (`375x812`, `768x1024`, `1024x768`, `1440x900`); no equivale a dispositivos físicos |
| Datos y restauración | `db-seed` y `db-reset` (perfil Docker `tools`) | 7 cuentas ficticias por rol (`EMP001`, `EMP002`, `EMP003`, `SEC001`, `CAJ001`, `ADM001`, etc.); restauración determinista |

**Inicio y restauración reproducible:**
1. Copiar `.env.example` a `.env` y configurar secretos aleatorios de ≥ 32 caracteres para `JWT_SECRET` e `INTERNAL_TOKEN_*`.
2. Construir la imagen compartida y levantar la pila: `docker compose build gateway` y luego `docker compose up -d`.
3. Restaurar Oracle a estado inicial limpio: `docker compose --profile tools run --rm db-reset`.

### Clasificación de dependencias y decisiones condicionales

| Componente / dependencia | Clasificación | Estado y alcance de conclusiones |
| --- | --- | --- |
| SPA Nginx, API Gateway, GraphQL Gateway, `auth`, `clients`, `inventory`, `orders`, `payments` | **Real (propio)** | Ejecutados en contenedores reales con tráfico HTTP/JSON y ODP.NET reales |
| Oracle Database Free 23 (5 esquemas + `SP_GENERAR_AVISOS_SEMANALES`) | **Real (local/CI)** | Persistencia transaccional verificada con lecturas independientes y recargas |
| Proveedor de correo semanal (`RF14`) | **Sandbox (`EMAIL_PROVIDER_MODE=sandbox`)** | El SP PL/SQL genera los resúmenes y registra `ENVIADO_SANDBOX`; **no acredita entrega SMTP real** |
| Analítica masiva / Big Data y gRPC | **No aplica (ADR-001)** | Descartados formalmente en ADR-001 de [`INFORME_UNIDAD_2_BACKEND.md`](INFORME_UNIDAD_2_BACKEND.md) por volumen acotado del caso y suficiencia de REST + GraphQL + PL/SQL |

### Diagrama actualizado del recorrido de solicitudes y modelo C4

El modelo arquitectónico completo en **Structurizr DSL** (vistas `C1_Contexto`, `C2_Contenedores`, recortes `C2_Totem_Emision` y `C2_Caja_Canje`, componentes `C3` de API Gateway, GraphQL, Auth y Orders, 6 vistas dinámicas y 2 vistas de despliegue) se encuentra en [`docs/arquitectura/libros-impresos-c4.dsl`](arquitectura/libros-impresos-c4.dsl).

```mermaid
flowchart LR
    subgraph Cliente["Navegador / Dispositivo (4 viewports)"]
        UI["SPA Web Responsiva<br/>P01 Login · P02 Tótem · P03 Caja · P04 Admin"]
    end

    subgraph PublicNet["public_net (únicos puertos publicados)"]
        NGX["Nginx :3000<br/>Activos estáticos"]
        GW["API Gateway :8080<br/>CORS · RateLimit · JWT · X-Correlation-ID"]
    end

    subgraph PrivateNet["private_net (sin puertos publicados · x-internal-service-token)"]
        AUTH["auth-service :4001<br/>PBKDF2 · JWT · Sessions"]
        CLI["clients-service :4002<br/>Empleados · Perfiles · Turnos"]
        INV["inventory-service :4003<br/>Servicios · Tarifas · Cotización"]
        ORD["orders-service :4004<br/>Vales · Idempotencia · Canjes"]
        PAY["payments-service :4005<br/>Liquidación · SP Avisos"]
        GQL["graphql-gateway :4006<br/>Hot Chocolate · Límites · partialErrors"]
        ORA[("Oracle Free 23 :1521<br/>5 esquemas aislados")]
    end

    MAIL["Servicio de Correo<br/>(Modo Sandbox RF14)"]

    UI -->|HTTP :3000| NGX
    UI -->|HTTP/JSON + Bearer JWT + X-Correlation-ID| GW
    GW -->|/internal/verify| AUTH
    GW -->|/api/v1/clients/*| CLI
    GW -->|/api/v1/inventory/*| INV
    GW -->|/api/v1/orders/*| ORD
    GW -->|/api/v1/payments/* sin /settle| PAY
    GW -->|/api/v1/graphql| GQL
    CLI -->|/internal/users| AUTH
    ORD --> CLI
    ORD --> INV
    ORD -->|/transactions/settle| PAY
    GQL --> CLI
    GQL --> INV
    GQL --> ORD
    GQL --> PAY
    AUTH & CLI & INV & ORD & PAY -->|ODP.NET| ORA
    PAY -->|Sandbox| MAIL
```

### Inventario completo de flujos del caso (12 campos de pauta)

| ID | Requisito | Objetivo del usuario | Rol | Pantalla | Servicios y protocolos | Datos afectados | Criticidad y justificación | Estado inicial (línea base) | Responsable | Dependencia externa y tipo | Criterio asociado |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `F01` | `RF01`, `RF10` | Iniciar sesión, renovar token rotado y cerrar sesión de forma segura | Todos | `P01` Login | SPA → Gateway → `auth` (HTTP/JSON + JWT HS256) | `AUTH_SVC.USERS`, `AUTH_SVC.SESSIONS` | **Alto:** compromete acceso e identidad de todo el sistema | Integrado en API; validado con `sessionStorage` en SPA | Equipo (Renato / Rodrigo) | Ninguna (propio real) | `CA01` |
| `F02` | `RF01`, `RF03`, `RF08` | Consultar ficha, turno vigente, horarios, tarifas y vales en una sola vista | Funcionario | `P02` Tótem | SPA → Gateway → `graphql` → `clients`, `inventory`, `orders`, `payments` (HTTP/GraphQL + JSON) | Lectura en 4 esquemas Oracle | **Alto:** punto de entrada diario del tótem en horas punta | Faltaba campo `canjeadoEn` en DTO GraphQL (`RUN01`) | Equipo (Renato / Isidora) | Ninguna (propio real) | `CA04` |
| `F03` | `RF02`, `RF07`, `RF08`, `RF13` | Emitir e imprimir un vale en `< 2 s` dentro de su turno sin duplicados | Funcionario | `P02` Tótem | SPA → Gateway → `orders` → `clients`, `inventory` (HTTP/JSON) | `ORDERS_SVC.VOUCHERS` | **Crítico:** núcleo transaccional de beneficio y control de fraude | Integrado en backend; faltaba prueba E2E de recarga e impresión | Equipo (Renato / Rodrigo) | Impresora térmica (emulada vía `window.print()` y `@media print`) | `CA03`, `CA05`, `CA06` |
| `F04` | `RF04`, `RF12` | Buscar vale impreso, cotizar consumo y liquidar diferencia o saldo a favor | Cajero | `P03` Caja | SPA → Gateway → `orders` → `inventory`, `payments` (HTTP/JSON) | `ORDERS_SVC.VOUCHERS`, `REDEMPTIONS`, `REDEMPTION_ITEMS`, `PAYMENTS_SVC.PAYMENT_TRANSACTIONS` | **Crítico:** impacto financiero directo y riesgo de doble cobro | Integrado en API; faltaba validación de caída/recuperación UI | Equipo (Renato / Cristobal) | Ninguna (propio real) | `CA07`, `CA08` |
| `F05` | `RF05` | Emitir vale adicional por reunión/visita e imprimirlo por el titular | Admin / Funcionario | `P04` Admin y `P02` Tótem | SPA → Gateway → `orders` → `clients`, `inventory` (HTTP/JSON) | `ORDERS_SVC.VOUCHERS` (`EMITIDO` → `IMPRESO`) | **Medio:** excepción operativa con control de rol y motivo | Existía en API; bug de selector beneficiario en runner (`RUN07`) | Equipo (Renato / Cristobal) | Ninguna (propio real) | `CA09` |
| `F06` | `RF03`, `RF09` | Crear o actualizar servicios extensibles, horarios y valorizaciones por perfil | Administrador | `P04` Admin | SPA → Gateway → `inventory` (HTTP/JSON) | `INVENTORY_SVC.FOOD_SERVICES`, `SERVICE_WINDOWS`, `VALUATIONS` | **Medio:** permite crecer sin cambiar código ni esquema | Disponible en API y vista Admin | Equipo (Isidora / Rodrigo) | Ninguna (propio real) | `CA05` (+ `P13` E2) |
| `F07` | `RF06`, `RF11` | Emitir múltiples vales para visitas en sucursales `CENTRAL` y `NORTE` | Funcionario multi-vale (`SEC001`) | `P02` Tótem | SPA → Gateway → `orders` → `clients`, `inventory` (HTTP/JSON) | `ORDERS_SVC.VOUCHERS`, `CLIENTS_SVC.SHIFTS` | **Alto:** valida multi-sucursal y tope de repetición por beneficiario | Reglas en backend; faltaba verificación combinada de 2 sedes | Equipo (Renato / Rodrigo) | Red WAN entre sedes (simulada en Docker local) | `CA02` |
| `F08` | `RF04`, `RF14` | Revisar auditoría de vales y despachar resúmenes semanales de consumo | Administrador | `P04` Admin | SPA → Gateway → `orders`, `payments` (HTTP/JSON + PL/SQL) | `ORDERS_SVC.VOUCHERS`, `PAYMENTS_SVC.WEEKLY_NOTICES` | **Medio:** trazabilidad administrativa y comunicación semanal | Auditoría y SP operativos; correo externo en `sandbox` | Equipo (Cristobal / Rodrigo) | Correo externo (**Sandbox** `EMAIL_PROVIDER_MODE=sandbox`) | `CA10` (+ `P18`/`P19` E2) |
| `F09` | `RF01`, `RF10` | Bloquear accesos sin sesión, IDOR, escalamiento de rol y caídas de red | Todos | `P01`–`P04` | SPA → Gateway → `auth`, `clients`, `orders`, `payments`, `graphql` | Ninguna modificación permitida en rechazos | **Crítico:** seguridad de datos personales y consistencia en fallos | Controles en backend; faltaba validación de caída UI y propagación de `X-Correlation-ID` en `orders` | Equipo (Renato / Rodrigo) | Ninguna (propio real) | `CA01`, `CA06`, `CA07` |

### Los 3 recorridos críticos seleccionados

1. **Recorrido 1 — Lectura agregada y permisos (`F01`, `F02`, `F09`):** iniciar sesión → cargar `miResumenComensal` por GraphQL agregando 4 microservicios (`clients`, `inventory`, `orders`, `payments`) en 4 viewports → comprobar rechazo anónimo (`401`), consulta de ficha ajena (`403` IDOR) y ruta de auditoría con rol funcionario (`403`).
2. **Recorrido 2 — Cambio de estado persistente completo (`F03`, `F04`, `F05`, `F07`):** emitir un vale `CENA1` en el Tótem (`< 2000 ms`) → imprimir y recargar la página comprobando persistencia real en Oracle → canjearlo en Caja cotizando productos en `inventory` y liquidando en `payments` → comprobar auditoría y flujo adicional Admin → Tótem.
3. **Recorrido 3 — Fallo controlado y recuperación (`F04`, `F09`):** detener realmente el contenedor `payments-service` antes de confirmar una venta → comprobar que Caja muestra un error claro con `X-Correlation-ID`, REST devuelve `504`, GraphQL informa `partialErrors` y el vale permanece `IMPRESO` → levantar `payments-service` → reintentar el mismo carrito una vez y verificar un único pago `LIQUIDADO` y estado `CANJEADO`.

### Limitaciones iniciales declaradas en la línea base
- El envío de correos semanales (`RF14`) opera sobre un adaptador `sandbox` sin servidor SMTP productivo.
- La línea base se ejecuta en Docker Desktop local con 7 cuentas ficticias y viewports emulados (sin tótem físico, impresora térmica real ni red WAN entre sucursales).
- En `10d44e3` se detectó posteriormente un bug latente de SQL en `ClientsModule.cs` al asignar turno sin sucursal explícita (corregido en `3572d0f`) y pérdida de propagación de `X-Correlation-ID` en 6 llamadas internas de `OrdersModule.cs` (corregido en la versión final de `Entrega-3`).

---

## Etapa 2 — Criterios de aceptación y protocolos de prueba

### Control de versión del protocolo de pruebas

| Versión | Fecha | Motivo del cambio | Pruebas afectadas / repetidas |
| --- | --- | --- | --- |
| `v1.0` | 2026-11-28 | Protocolo inicial de 10 pruebas E2E (`P01`–`P10`) en `entrega3-browser-e2e.mjs` y suite API de 32 pruebas | Ejecución inicial `RUN01`–`RUN07` |
| `v1.1` | 2026-11-29 | Ajuste de selector UI (`.state-error` en `P07`) y lectura dinámica del beneficiario en `P09`, sin relajar criterios funcionales; adición de verificación de recarga en `P05` y dos corridas con viewports invertidos | Regresión completa `RUN17` y `RUN18` (`10d44e3`) |
| `v1.2` | 2026-12-07 | Adición de `P32` en suite E2 (fallback de turno en `ClientsModule.cs`), registro explícito de `executor`, zona horaria `America/Santiago`, IDs `E01`–`E10`, conteos `blocked`/`notExecuted` y captura automática de `backend-logs.txt` por `X-Correlation-ID` | Regresión E2 (`33/33`) + re-ejecución final `RUN17` y `RUN18` sobre `HEAD` |
| `v1.3` | 2026-12-08 | `P02` prueba el cupo configurado; `P10` coteja el total de auditoría antes/después del canje y contra la SPA; `P33` de E2 coteja el cierre mensual. | `RUN17` y `RUN18`: 10/10 sobre `cd19cb2` · [Regresión API local: 34/34](evidencias/entrega-2/RUN_UNIT2_2026-12-08T17-24-06-147Z/summary.json) en corrida separada. |

### Matriz de escenarios por recorrido crítico

| Recorrido crítico | Escenario exitoso | Escenario de rechazo o fallo | Escenario de límite o recuperación | Justificación del riesgo |
| --- | --- | --- | --- | --- |
| **R1 — Lectura y permisos** | `P04`: carga GraphQL en 4 viewports sin overflow | `P01` (`401` anónimo), `P06` (`403` IDOR y rol) | Límites GraphQL profundidad `> 4` / alias `> 40` (`P22` E2) + `partialErrors` (`P07`) | Evita fuga de datos personales (RUT, correos, vales) y denegación de servicio por consultas abusivas |
| **R2 — Cambio de estado** | `P05` (emisión `< 2 s` + recarga), `P08` (canje), `P09` (adicional) | `P03` (`422 FUERA_DE_HORARIO`), `P06` (`409` duplicado) | `P02` (multi-vale `CENTRAL`/`NORTE` + `409` al repetir visita) y `P30` (saldo a favor) | Previene emisión fuera de turno, cobros erróneos en cliente y doble uso de vales |
| **R3 — Fallo y recuperación** | `P08`: reintento tras restaurar `payments-service` | `P07`: `payments-service` detenido (`504`, `.state-error`, `partialErrors`) | `P08` + `P10`: 1 sola transacción `LIQUIDADO` y retorno limpio al panel de auditoría | Impide marcar un vale como canjeado sin cobro o duplicar liquidaciones al reintentar |

### Objetivos de rendimiento previos a la ejecución
- **Emisión unitaria (`RF02`):** umbral `< 2000 ms` medido desde el clic en `Emitir e Imprimir Vale (<2s)` hasta el renderizado de `.voucher-receipt` en `P05` (entorno Docker local, muestra de 2 ejecuciones independientes `RUN17` y `RUN18`).
- **Carga sintética complementaria:** validada por separado en [`docs/evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json`](evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json). Se declara explícitamente que estas mediciones locales **no acreditan SLA productivo ni concurrencia masiva**.

### Criterios de aceptación observables (`CA01`–`CA10`)

| Criterio | Comportamiento observable requerido (UI, contrato y datos) | Prueba E3 | Pruebas complementarias E2 |
| --- | --- | --- | --- |
| `CA01` acceso público y rechazo | `/health` responde `200`; consultar `/api/v1/orders/vouchers/my` sin token responde `401` | `P01` | `P03`, `P20`, `P21` |
| `CA02` multi-vale y sucursales | `SEC001` emite en `CENTRAL` y `NORTE`; alcanza 10 folios distintos (`201`). Repetir beneficiario o exceder el cupo responde `409`. | `P02` | `P14`, `P28`, `P32` |
| `CA03` horario del turno | `EMP001` (turno 1) solicita `CENA1` a las 21:00 (turno 2) y recibe `422 FUERA_DE_HORARIO` sin crear registro | `P03` | `P15` |
| `CA04` responsividad y GraphQL | `EMP002` carga `miResumenComensal` en `375x812`, `768x1024`, `1024x768` y `1440x900` con `scrollWidth <= clientWidth` | `P04` | `P22`, `eval1-responsive` |
| `CA05` emisión RF02 y persistencia | Emitir `CENA1` desde Tótem genera vale `IMPRESO` en `< 2000 ms`, dispara `window.print()`, oculta `.no-print` en `@media print` y persiste tras recarga y lectura API | `P05` | `P13`, `P15` |
| `CA06` controles negativos | Duplicar `CENA1` da `409`; consultar ficha ajena da `403` (IDOR); consultar `/reports/audit` como funcionario da `403` | `P06` | `P23`, `P24`, `P25` |
| `CA07` caída de `payments` | Con `payments-service` detenido: REST da `504`, GraphQL incluye `partialErrors` para `payments`, Caja muestra `.state-error` con `UPSTREAM_UNAVAILABLE` y `X-Correlation-ID`, y el vale sigue `IMPRESO` | `P07` | `check-public-ports` |
| `CA08` recuperación sin duplicado | Al iniciar `payments-service`, confirmar el mismo carrito una vez cambia el vale a `CANJEADO` y registra exactamente 1 transacción `LIQUIDADO` | `P08` | `P16`, `P30` |
| `CA09` vale adicional Admin → Tótem | `ADM001` crea vale adicional (`EMITIDO`, `201`) desde UI; el beneficiario inicia sesión en Tótem, lo imprime (`200`) y pasa a `IMPRESO` | `P09` | `ui-admin-report` |
| `CA10` retorno a auditoría | Tras el canje, la auditoría autorizada aumenta exactamente en uno y el indicador del panel muestra el mismo total, con `0` errores JS. | `P10` | `P19`, `P33` |

### Fichas de prueba de 6 campos (`P01`–`P10`)

Todas las fichas comparten la **Restauración estándar** ejecutada antes y después de cada ciclo completo por `bash tests/oracle/run-entrega3-cycle.sh` (Git Bash/Linux/macOS) o `.\tests\oracle\run-entrega3-cycle.ps1` (PowerShell): `docker compose --profile tools run --rm db-reset` + reinicio normal de `orders-service`, `graphql-gateway` y `payments-service` sin variables de reloj de prueba. Los resultados nuevos se escriben en `docs/evidencias/RUNS_ENTREGA_3/`.

| Ficha | Identificación | Precondiciones | Procedimiento | Resultado esperado | Verificación | Restauración |
| --- | --- | --- | --- | --- | --- | --- |
| **P01** | `P01` · `F01`/`F09` · `RF01`/`RF10` · `CA01` | Pila Docker levantada en versión `HEAD`, Oracle recién reseteado (`db-reset`), sin sesión activa | 1) `GET /health` al Gateway `:8080`. 2) `GET /api/v1/orders/vouchers/my` sin header `Authorization`, enviando `X-Correlation-ID`. | `/health` retorna `200 { status: "ok" }`; consulta anónima retorna `401 UNAUTHENTICATED` sin exponer datos ni modificar tablas. | Registro `E01` en `summary.json` con `httpHealth`, `anonymousStatus` y `correlationIds` cruzados en `backend-logs.txt`. | Sin cambios en BD; estado limpio. |
| **P02** | `P02` · `F07` · `RF06`/`RF08`/`RF11` · `CA02` | Reloj `Testing` fijado a `21:00` Santiago; `ADM001` y `SEC001` cargados en seed | 1) Asignar turno 2 a `SEC001`. 2) Emitir `CENA1` para dos visitas distintas en `CENTRAL` y `NORTE`. 3) Repetir la primera visita. 4) Emitir ocho más y solicitar una undécima para un beneficiario diferente. | Diez altas `201` con folios distintos. Duplicado y exceso de cupo `409`; exceso con `MULTIPLE_SERVICES_IN_WINDOW`. | `E02` en `summary.json` (`emitted: 10`, `branches`, `duplicateStatus`, `limitStatus`) y trazas correlacionadas. | `db-reset` al finalizar. |
| **P03** | `P03` · `F03` · `RF13` · `CA03` | Reloj `Testing` a `21:00` Santiago; `EMP001` asignado a Turno 1 | 1) Autenticar como `EMP001`. 2) Enviar `POST /api/v1/orders/vouchers/issue` para `CENA1` en `CENTRAL`. | Respuesta HTTP `422` con código `FUERA_DE_HORARIO`; no se crea ningún vale en `ORDERS_SVC.VOUCHERS`. | Registro `E03` en `summary.json` (`status: 422`, `errorCode: "FUERA_DE_HORARIO"`) y línea correspondiente en `backend-logs.txt`. | Sin escritura en BD. |
| **P04** | `P04` · `F02` · `RF01`/`RF03`/`RF08` · `CA04` | SPA en `:3000`, `EMP002` en Turno 2, 4 viewports configurados en Playwright | 1) Abrir `:3000` e iniciar sesión como `EMP002`. 2) Esperar encabezado `Tótem` y tarjeta `Cena 1` cargados desde GraphQL. 3) Redimensionar a `375x812`, `768x1024`, `1024x768`, `1440x900` y medir `scrollWidth <= clientWidth`. | La vista carga resumen del titular desde 4 servicios sin desbordamiento horizontal en ninguno de los 4 viewports. | Registro `E04` en `summary.json` + 4 capturas `totem-{W}x{H}.png` por corrida. | Mantener sesión `EMP002` para `P05`. |
| **P05** | `P05` · `F03` · `RF02`/`RF07`/`RF08` · `CA05` | Sesión `EMP002` abierta en viewport de emisión (`375x812` en `RUN17`, `1440x900` en `RUN18`) | 1) Medir tiempo y hacer clic en `Emitir e Imprimir Vale (<2s)` en `Cena 1`. 2) Capturar número de vale en `.voucher-receipt`. 3) Consultar `/vouchers/by-number/{num}` y `/vouchers/{id}`. 4) Pulsar `Imprimir Comprobante` y emular `@media print`. 5) Recargar la página (`page.reload()`). | Emisión `< 2000 ms`, estado `IMPRESO` y `valorClp > 0` verificados por API independiente, `window.print()` invocado, `.no-print` oculto en impresión y vale visible tras recarga. | Registro `E05` en `summary.json` (`voucherNumber`, `issueDurationMs`, `correlationIds`), captura `totem-issued-*.png` y trazas en `backend-logs.txt`. | `db-reset` al finalizar la corrida. |
| **P06** | `P06` · `F09` · `RF01`/`RF10`/`RF13` · `CA06` | `EMP002` con `CENA1` ya emitido en `P05` | 1) Reintentar `POST /api/v1/orders/vouchers/issue` para `CENA1`. 2) Solicitar `GET /api/v1/clients/employees/30000000-...-0001` (ficha ajena). 3) Solicitar `GET /api/v1/orders/reports/audit` como funcionario. | Respuestas `409` (duplicado), `403` (IDOR) y `403` (RBAC), sin exponer registros ni modificar estado. | Registro `E06` en `summary.json` (`duplicateStatus`, `idorStatus`, `adminRouteStatus`, `correlationIds`) y `backend-logs.txt`. | Sin cambios en BD; cerrar sesión `EMP002`. |
| **P07** | `P07` · `F04`/`F09` · `RF12`/`RF10` · `CA07` | Vale `IMPRESO` de `P05`, sesión `CAJ001` en viewport de caja (`1440x900` en `RUN17`, `375x812` en `RUN18`), carrito con 2 unidades | 1) Detener contenedor `payments-service` (`docker compose stop payments-service`). 2) Consultar REST `/payments/transactions` y GraphQL `miResumenComensal`. 3) Pulsar `Confirmar Venta y Canjear Vale (CU5)` en Caja. 4) Consultar estado del vale por API. | REST responde `504`, GraphQL devuelve `partialErrors` (`payments`), UI muestra `.state-error` con `UPSTREAM_UNAVAILABLE` y `X-Correlation-ID`, y el vale permanece `IMPRESO`. | Registro `E07` en `summary.json`, captura `cashier-failure-*.png` (verificando coincidencia visual de `X-Correlation-ID`) y `backend-logs.txt`. | Levantar `payments-service` en `P08` (y en bloque `finally` ante fallo). |
| **P08** | `P08` · `F04` · `RF07`/`RF12` · `CA08` | Carrito abierto en Caja tras `P07`, vale aún en `IMPRESO` | 1) Ejecutar `docker compose start payments-service` y esperar HTTP `200` en `/payments/transactions`. 2) Hacer clic nuevamente en `Confirmar Venta y Canjear Vale (CU5)` sin rehacer carrito. 3) Consultar `/payments/transactions?valeId=...` y `/orders/vouchers/{id}`. | UI muestra `Canje registrado y liquidado`; Oracle persiste `CANJEADO` y exactamente `1` transacción en estado `LIQUIDADO`. | Registro `E08` en `summary.json`, captura `cashier-recovered-*.png` y trazas coincidentes en `backend-logs.txt`. | `db-reset` al finalizar la corrida. |
| **P09** | `P09` · `F05` · `RF05` · `CA09` | Sesión cerrada tras `P08`; `ADM001` y cuenta beneficiaria disponibles | 1) Autenticar como `ADM001` en `P04`, seleccionar `REUNION_COFFEE` y emitir vale adicional (`CU7`). 2) Cerrar sesión y entrar al Tótem con el `codigoFuncionario` devuelto por la API. 3) Pulsar `Imprimir en Totem` y verificar por API. | Creación retorna `201` con estado `EMITIDO`; impresión por titular retorna `200`, muestra comprobante y cambia estado a `IMPRESO` en Oracle. | Registro `E09` en `summary.json`, capturas `admin-extra-voucher-*.png` y `employee-extra-print-*.png`, y `backend-logs.txt`. | `db-reset` al finalizar la corrida. |
| **P10** | `P10` · `F08` · `RF04` · `CA10` | Conteo de auditoría registrado antes de `P07`; `payments-service` recuperado; canje persistido de `P08` | 1) Como `ADM001`, volver a `P04` Admin. 2) Leer auditoría vía API y el indicador de vales canjeados en la SPA. 3) Cotejar con la lectura previa y revisar `pageErrors`. | El conteo aumenta una unidad y coincide con el indicador del panel, sin errores JS. | `E10` en `summary.json` (`redeemedBefore`, `redeemedAfter`, `displayedCount`), PNG y logs. | Restauración estándar. |

---

## Etapa 3 — Integración incremental y bitácora de cambios

| Incremento | Fecha | Commit | Flujo | Diferencia de contrato / problema encontrado | Cambio realizado | Prueba asociada | Estado | Siguiente acción |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `BASE` | 2026-11-27 | `1bc3226` | `F01`–`F09` | Prototipo E1 usaba API simulada local; se necesitaba backend real .NET 10 + Oracle (5 esquemas) | Implementación de API Gateway, Auth, Clients, Inventory, Orders, Payments y GraphQL con `UnmappedMemberHandling.Disallow` y cálculos server-side | Suite E2 inicial | Integrado | Endurecer sesiones y contratos |
| `INT-01` | 2026-11-28 | `0a1ce4b` | `F01`, `F04`, `F09` | Necesidad de rotación persistida de refresh token en `sessionStorage` y clasificación de fallos `503`/`504` entre `orders` y `payments` | Rotación de refresh token en `AuthModule` + SPA; manejo explícito de timeouts y caídas sin mutar estado del vale | `P20`, `P21`, `P07`, `P08` | Integrado | Validar consulta GraphQL del Tótem |
| `INT-02` | 2026-11-28 | `1485899` | `F02`, `F03` | El Tótem pedía el campo `canjeadoEn` en GraphQL y faltaba en el DTO del backend (`RUN01` falló con HTTP 400) | Se incorporó `canjeadoEn` en `Contracts.cs` y `OrdersModule.cs` + verificación en `entrega2-smoke.mjs` | `P04`, `P05` (`RUN01` → verde) | Corregido y probado | Conectar prueba E2E de caída UI |
| `INT-03` | 2026-11-28 | `12dbceb` | `F04`, `F09` | El runner buscaba `[role="alert"]` al simular caída de `payments`, pero la SPA renderizaba `.state-error` (`RUN02`) | Ajuste del selector en `entrega3-browser-e2e.mjs` manteniendo intacto el criterio `UPSTREAM_UNAVAILABLE` + `X-Correlation-ID` | `P07`, `P08` (`RUN02` → verde) | Corregido y probado | Probar vale adicional E2E |
| `INT-04` | 2026-11-29 | `2ce39f9` | `F01`, `F06`, `F07` | Alta de empleado requería vincular cuenta en `auth` con el mismo ID y faltaba ventana de desayuno del Turno 3 (`04:00–08:00`) | `ClientsModule` invoca `/internal/users` en `auth` con rollback compensatorio; `SeedRunner` agrega desayuno Turno 3 | `P28`, `P31` (E2) | Verificado | Estabilizar runner E3 y vales adicionales |
| `INT-05` | 2026-11-29 | `10d44e3` / `f29d680` | `F05`, `F03` | En `RUN07` el formulario dejaba seleccionado `SEC001` pero el test iniciaba sesión como `EMP001`; además `P25` falló con contenedor `gateway` antiguo (`RUN_UNIT2_23-44`) | Runner lee beneficiario real devuelto por API, agrega `page.reload()` en `P05` y reconstruye `gateway` antes de E2 | `RUN17`, `RUN18` (10/10), `RUN_UNIT2` (32/32) | Verificado | Estabilizar CI en Linux |
| `INT-06` | 2026-11-29 | `be8d09a` / `c2ac2a7` | `F02`–`F09` | Detección de Chromium y tiempos de arranque diferían entre Windows y `ubuntu-latest` en GitHub Actions | Detección multiplataforma de Chromium y espera de `/health` en CI | Workflow `.github/workflows/ci.yml` | Verificado | Integrar mejoras de E1 y E2 en `main` |
| `INT-07` | 2026-12-07 | `155cf67` / `3572d0f` | `F02`, `F07` | En `ClientsModule.cs` (`PUT /employees/{id}/shift` sin `sucursalCodigo`), el fallback consultaba columna inexistente `BASE_BRANCH_CODE`; además se limpió bloque `/graphql` sin uso en `nginx.conf` | `JOIN` explícito con `CLIENTS_SVC.BRANCHES` en `ClientsModule.cs`, prueba `P32` y sonda `private_net` en `check-public-ports.mjs` | `RUN_UNIT2_2026-12-07T15-53-08-349Z` (**33/33**) + E1 (`4/4`) | Corregido y probado | Corregir trazabilidad de `X-Correlation-ID` y re-ejecutar E3 |
| `INT-08` | 2026-12-07 | `Entrega-3` final | `F03`, `F04`, `F05`, `F09` | `OrdersModule.cs` propagaba `context.TraceIdentifier` en lugar de `X-Correlation-ID` hacia `clients`/`inventory`/`payments`, y faltaban logs HTTP depurados por correlación | Propagación consistente de `InternalSecurity.CorrelationId(context)` en `OrdersModule.cs`, log HTTP sanitizado en `Program.cs` y captura automática de `backend-logs.txt` en `run-entrega3-cycle.ps1` | Re-ejecución final `RUN17` + `RUN18` sobre `HEAD` | Implementado (validar en Docker local) | Ejecutar `.\tests\oracle\run-entrega3-cycle.ps1` sobre el commit final |
| `INT-09` | 2026-12-08 | `cd19cb2` | `F04`, `F07`, `F08` | La evidencia anterior no agotaba el cupo, no cotejaba el indicador de auditoría y no verificaba el cierre mensual. | Ampliación de `P02`/`P10` y nuevo `P33`; directorio separado para reproducir sin sobrescribir evidencias. | `RUN17`, `RUN18` y `E13` | Verificado en Docker/Oracle local | Conservar las corridas por separado en el expediente. |

---

## Etapa 4 — Ejecución y evidencias trazables

### Ficha de ejecución (6 campos de la pauta)

Las dos corridas de entrega corresponden a `cd19cb29d475840f81de71f5dc039ce1c129d020`. En ambas, `P02` registra 10 emisiones y rechazo `409` del undécimo vale; `P10` registra el cambio de 0 a 1 y el mismo valor en la SPA. Los archivos de cada ejecución están juntos y los anteriores quedan en el [histórico](evidencias/entrega-3/README.md#corridas-previas-de-depuración-guardadas-para-trazabilidad).

| Campo | Corrida independiente 1 (`RUN17`) | Corrida independiente 2 (`RUN18`) |
| --- | --- | --- |
| **Contexto** | `RUN17` · Pruebas `P01`–`P10` (`CA01`–`CA10`) · Commit registrado en `RUN17/summary.json` (`sourceWorktreeClean: true`) · Fecha/hora UTC y `America/Santiago` · Ejecutor registrado en `executor` · Docker Desktop local + Chrome headless · Emisión `375x812` / Canje `1440x900` | `RUN18` · Pruebas `P01`–`P10` (`CA01`–`CA10`) · Commit registrado en `RUN18/summary.json` (`sourceWorktreeClean: true`) · Fecha/hora UTC y `America/Santiago` · Ejecutor registrado en `executor` · Docker Desktop local + Chrome headless · Emisión `1440x900` / Canje `375x812` |
| **Preparación** | `db-reset` previo sobre los 5 esquemas Oracle; 7 cuentas ficticias (`EMP001`, `EMP002`, `SEC001`, `CAJ001`, `ADM001`); reloj `Testing` fijado a `21:00` Santiago; todos los contenedores saludables antes de `P01` | Nuevo `db-reset` independiente antes de iniciar `RUN18`; mismas 7 cuentas ficticias y reloj `Testing` `21:00` Santiago; `payments-service` restaurado y saludable |
| **Observación** | Esperado: 10/10 criterios cumplidos · Observado: **10 aprobadas, 0 fallidas, 0 bloqueadas, 0 no ejecutadas** | Esperado: 10/10 criterios cumplidos · Observado: **10 aprobadas, 0 fallidas, 0 bloqueadas, 0 no ejecutadas** |
| **Fuentes** | [`RUN17/summary.json`](evidencias/entrega-3/RUN17/summary.json), 10 capturas PNG (`E04`, `E05`, `E07`, `E08`, `E09`, `E10`) y [`RUN17/backend-logs.txt`](evidencias/entrega-3/RUN17/backend-logs.txt) (generado en la corrida final) | [`RUN18/summary.json`](evidencias/entrega-3/RUN18/summary.json), 10 capturas PNG (`E04`, `E05`, `E07`, `E08`, `E09`, `E10`) y [`RUN18/backend-logs.txt`](evidencias/entrega-3/RUN18/backend-logs.txt) (generado en la corrida final) |
| **Vinculación** | `X-Correlation-ID` por operación y `voucherNumber` enlazando captura UI, JSON de respuesta y líneas de `backend-logs.txt` | `X-Correlation-ID` por operación y `voucherNumber` enlazando captura UI, JSON de respuesta y líneas de `backend-logs.txt` |
| **Seguimiento** | Sin fallos abiertos en la suite E3; sujeto a limitaciones de entorno local, emulación de viewports y `RF14` en `sandbox` | Confirma repetibilidad básica invirtiendo móvil y escritorio; no acredita disponibilidad productiva |

### Cobertura de los 7 ámbitos mínimos

| Ámbito mínimo | Comprobación ejecutada y evidencia asociada |
| --- | --- |
| **1. Funcionalidad y datos** | Emisión (`P05`), recarga de página con lectura desde Oracle, canje con total server-side (`P08`) y vale adicional (`P09`) — `E05`, `E08`, `E09` |
| **2. Reglas del negocio** | Fuera de horario `422 FUERA_DE_HORARIO` (`P03`), duplicado `409` (`P06`), multi-vale con tope (`P02`), saldo a favor (`P30` E2) — `E02`, `E03`, `E06`, `E11` |
| **3. Identidad y permisos** | Anónimo `401` (`P01`), IDOR `403` y rol insuficiente `403` (`P06`), PBKDF2 + refresh rotado + logout (`P03`/`P20`/`P21` E2) — `E01`, `E06`, `E11` |
| **4. Fallo y recuperación** | Parada real de `payments-service` (`P07`: `504`, `.state-error`, `X-Correlation-ID`, vale `IMPRESO`) y reintento único al levantar (`P08`: `CANJEADO` + 1 pago `LIQUIDADO`) — `E07`, `E08` |
| **5. GraphQL** | Agregación real de 4 servicios en `miResumenComensal` (`P04`), `partialErrors` al caer `payments` (`P07`) y bloqueo por profundidad/alias (`P22` E2) — `E04`, `E07`, `E11` |
| **6. Servicios condicionales** | Analítica/Big Data y gRPC descartados justificadamente en ADR-001 ([`INFORME_UNIDAD_2_BACKEND.md`](INFORME_UNIDAD_2_BACKEND.md)) |
| **7. Frontend responsivo** | 4 viewports (`375x812`, `768x1024`, `1024x768`, `1440x900`) sin scroll horizontal (`P04`), emisión/canje cruzando móvil y escritorio entre `RUN17` y `RUN18` (emulación declarada) — `E04`, `E05`, `E07`, `E08`, `E12` |

### Paquete de evidencias numeradas (`E01`–`E12`)

| ID | Contenido | Ubicación verificable |
| --- | --- | --- |
| `E01` | Salud del Gateway (`200`) y rechazo anónimo (`401`) | `CA01/P01` en `RUN17/summary.json`, `RUN18/summary.json` y `backend-logs.txt` |
| `E02` | Emisión multi-vale `SEC001` en `CENTRAL`/`NORTE` + rechazo duplicado (`409`) | `CA02/P02` en `RUN17/summary.json`, `RUN18/summary.json` y `backend-logs.txt` |
| `E03` | Rechazo fuera de turno (`422 FUERA_DE_HORARIO`) | `CA03/P03` en `RUN17/summary.json`, `RUN18/summary.json` y `backend-logs.txt` |
| `E04` | Tótem GraphQL responsivo en 4 viewports sin desbordamiento | `CA04/P04` + `totem-{375x812,768x1024,1024x768,1440x900}.png` en `RUN17/` y `RUN18/` |
| `E05` | Emisión `< 2000 ms`, impresión `@media print` y persistencia tras recarga | `CA05/P05` + `totem-issued-*.png` + `backend-logs.txt` en `RUN17/` y `RUN18/` |
| `E06` | Controles negativos: duplicado `409`, IDOR `403`, RBAC `403` | `CA06/P06` en `RUN17/summary.json`, `RUN18/summary.json` y `backend-logs.txt` |
| `E07` | Caída real de `payments-service`: UI `.state-error`, `504`, `partialErrors`, vale `IMPRESO` | `CA07/P07` + `cashier-failure-*.png` + `backend-logs.txt` en `RUN17/` y `RUN18/` |
| `E08` | Recuperación de `payments-service`: canje único `CANJEADO` + 1 pago `LIQUIDADO` | `CA08/P08` + `cashier-recovered-*.png` + `backend-logs.txt` en `RUN17/` y `RUN18/` |
| `E09` | Vale adicional emitido en Admin e impreso en Tótem por el titular | `CA09/P09` + `admin-extra-voucher-*.png` + `employee-extra-print-*.png` en `RUN17/` y `RUN18/` |
| `E10` | Retorno a panel de auditoría Admin con `0` errores JS | `CA10/P10` + `admin-audit-*.png` en `RUN17/` y `RUN18/` |
| `E11` | Regresión completa de Unidad 2 (`33/33`, incl. `P32`, PL/SQL `RF14`, límites GraphQL, puertos privados y carga sintética) | [`RUN_UNIT2_2026-12-07T15-53-08-349Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-12-07T15-53-08-349Z/summary.json) y [`load-report-2026-11-30T00-18-48-347Z.json`](evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json) |
| `E12` | Regresión responsiva del prototipo E1 (`4/4` viewports) y corridas fallidas preservadas | [`entrega-1/responsive-report.json`](evidencias/entrega-1/responsive-report.json) + [`RUN01/`](evidencias/entrega-3/RUN01/), [`RUN02/`](evidencias/entrega-3/RUN02/), [`RUN07/`](evidencias/entrega-3/RUN07/) |
| `E13` | Regresión API local **34/34**, incluido cierre mensual (`P33`) | [Resumen de la ejecución separada](evidencias/entrega-2/RUN_UNIT2_2026-12-08T17-24-06-147Z/summary.json) |

El índice detallado de archivos está en [`docs/evidencias/entrega-3/README.md`](evidencias/entrega-3/README.md) y la matriz editable en [`TRAZABILIDAD_UNIDAD_3.csv`](TRAZABILIDAD_UNIDAD_3.csv). Todos los reportes, capturas y logs excluyen contraseñas, tokens y secretos.

---

## Etapa 5 — Incidencias y regresión

### Incidencias resueltas (evidencia previa preservada)

| ID | Prioridad / impacto | Ejecución y evidencia de origen | Causa confirmada vs. hipótesis | Corrección y commit | Nueva ejecución y regresión | Estado final |
| --- | --- | --- | --- | --- | --- | --- |
| `INC-01` | **Alta** (bloqueaba carga del Tótem `F02`) | [`RUN01/summary.json`](evidencias/entrega-3/RUN01/summary.json) y `RUN01/failure-state.png` | **Confirmada:** GraphQL respondía HTTP 400 porque la consulta del Tótem pedía `canjeadoEn` y el DTO backend no lo exponía | Se agregó `canjeadoEn` a `Contracts.cs` y `OrdersModule.cs` (`1485899`) | `P04`/`P05` aprobadas en `RUN17` y `RUN18` (`RUN01/` conservado) | **Cerrada** |
| `INC-02` | **Media** (falso negativo en verificación UI de `F04`) | [`RUN02/summary.json`](evidencias/entrega-3/RUN02/summary.json) y `RUN02/failure-state.png` | **Confirmada:** el error sí aparecía en Caja, pero el script buscaba `[role="alert"]` en lugar de `.state-error` | Se corrigió el selector en `entrega3-browser-e2e.mjs` sin alterar el criterio (`12dbceb`) | `P07` aprobada en `RUN17` y `RUN18` (`RUN02/` conservado) | **Cerrada** |
| `INC-03` | **Media** (fallo en flujo de impresión adicional `F05`) | [`RUN07/`](evidencias/entrega-3/RUN07/) (capturas hasta `admin-extra-voucher-1440x900.png`) | **Confirmada:** el formulario preseleccionaba `SEC001`, pero el runner iniciaba sesión como `EMP001` para imprimir el vale | El runner ahora toma el `codigoFuncionario` real devuelto por la API (`be38052`/`10d44e3`) | `P09` aprobada en `RUN17` y `RUN18` (`RUN07/` conservado) | **Cerrada** |
| `INC-04` | **Media** (desfase de imagen en regresión de seguridad `P25`) | `RUN_UNIT2_2026-11-29T23-44-46-834Z` y `23-45` | **Confirmada:** `P25` devolvió `403` en vez de `404` por ejecutarse contra un contenedor antiguo de `gateway` | `run-entrega2-tests.ps1` reconstruye/actualiza `gateway` antes de correr la suite (`10d44e3`) | `RUN_UNIT2_2026-11-30T00-18-36-378Z` (32/32) y `RUN_UNIT2_2026-12-07T15-53-08-349Z` (33/33) | **Cerrada** |
| `INC-05` | **Alta** (fallo SQL en asignación de turno sin sucursal explícita `F07`/`RF08`) | Inspección técnica de `ClientsModule.cs:117` previa a entrega final | **Confirmada:** cuando `sucursalCodigo` se omitía en `PUT /employees/{id}/shift`, la consulta referenciaba `BASE_BRANCH_CODE` inexistente en `CLIENTS_SVC.EMPLOYEES` | `JOIN` a `CLIENTS_SVC.BRANCHES` por `BASE_BRANCH_ID` + prueba automatizada `P32` (`3572d0f`) | `RUN_UNIT2_2026-12-07T15-53-08-349Z/summary.json` (**33/33**, incl. `P32`) | **Cerrada** |
| `INC-06` | **Media** (pérdida de trazabilidad `X-Correlation-ID` entre `orders` y servicios privados) | Revisión de `OrdersModule.cs` y `Program.cs` para paquete de evidencias de Etapa 4 | **Confirmada:** `OrdersModule.cs` pasaba `context.TraceIdentifier` (no GUID) en 6 llamadas a `clients`/`inventory`/`payments`, generando nuevos GUIDs en destino, y no se emitía log HTTP estructurado por solicitud | Se reemplazó por `InternalSecurity.CorrelationId(context)` en las 6 llamadas, se añadió log HTTP sanitizado en `Program.cs` y captura automática `backend-logs.txt` en `run-entrega3-cycle.ps1` (`Entrega-3` final) | Verificado en re-ejecución final `RUN17` y `RUN18` + `backend-logs.txt` | **Cerrada (validar corrida final)** |

### Incidencias abiertas declaradas

| ID | Prioridad / impacto | Descripción y alcance | Impacto en las conclusiones | Acción pendiente |
| --- | --- | --- | --- | --- |
| `INC-AB-01` | **Media** (`RF14` parcial) | El despacho semanal de correos opera en modo `sandbox` (`EMAIL_PROVIDER_MODE=sandbox`) sin integración con servidor SMTP o API de correo externa real | Impide declarar `RF14` como completamente demostrado; reduce el indicador **Logro demostrado** a **92,9 % (13/14)** | Configurar credenciales y endpoint SMTP/API reales en entorno de preproducción y validar entrega efectiva |

Las corridas históricas (`RUN01`–`RUN16`) se preservan intactas como evidencia de depuración y aprendizaje, pero **no se suman** con los resultados finales de `RUN17` y `RUN18`.

---

## Etapa 6 — Indicadores, conclusiones y limitaciones

### Conteos de ejecución y regla ante resultados intermitentes

- **Suite navegador Entrega 3 (`P01`–`P10`, versión final):** **10 aprobadas · 0 fallidas · 0 bloqueadas · 0 no ejecutadas** (10 pruebas distintas). En 2 corridas independientes con viewports invertidos (`RUN17` y `RUN18`): **20 aprobadas / 20 repeticiones**.
- **Regresiones complementarias separadas:** Unidad 2 **34 aprobadas, 0 fallidas** (`E13`, incl. `P33`); validación anterior con 33 casos y puertos (`E11`); prototipo E1 (`E12`, `4/4`). Estos conteos no se suman a las 20 observaciones de navegador.
- **Regla para resultados intermitentes:** si una misma prueba aprueba en una corrida y falla en otra sobre la misma versión, se contabiliza como **no aprobada (intermitente)**, obliga a abrir incidencia en Etapa 5 y exige corregir y obtener 2 corridas independientes consecutivas en verde sobre el nuevo commit limpio antes de cerrar la validación.
- **Evolución respecto a la línea base (sin mezclar versiones):** `RUN01`/`RUN02`/`RUN07` (fallos de integración documentados) → `10d44e3` (`RUN17`/`RUN18` iniciales 10/10) → `3572d0f` (corrección `ClientsModule.cs` + regresión 33/33) → `Entrega-3` final (propagación `X-Correlation-ID` + logs sanitizados + re-ejecución final sobre `HEAD`).

### Indicadores exigidos en la pauta (alcance `RF01`–`RF14`)

| Indicador | Fórmula aplicada | Resultado | Interpretación prudente |
| --- | --- | ---: | --- |
| **Cobertura del diseño** | 14 requisitos con criterio y prueba / 14 en alcance | **100 %** | Mide planificación completa, no logro funcional |
| **Ejecución del plan** | 10 pruebas distintas ejecutadas (`P01`–`P10`) / 10 planificadas (0 bloqueadas, 0 no ejecutadas) | **100 %** | Todo el protocolo diseñado se ejecutó sin exclusiones |
| **Aprobación observada** | 10 pruebas distintas aprobadas / 10 ejecutadas (20/20 en `RUN17`+`RUN18`; 33/33 en regresión E2) | **100 %** | Acredita funcionamiento en el entorno evaluado, no probabilidad de éxito en producción |
| **Logro demostrado** | 13 requisitos demostrados por completo / 14 en alcance | **92,9 %** | `RF14` se contabiliza como **parcial** por operar en `sandbox` |

### Matriz de conclusiones (8 columnas de pauta)

| Requisito / flujo | Afirmación sustentada | Criterio | Ejecuciones y evidencias | Resultado | Límite de validez | Riesgo pendiente | Próxima acción |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `RF01`, `RF10` · `F01`/`F09` | Autenticación PBKDF2-SHA256, rotación de refresh token, revocación y rechazo sin sesión/IDOR/RBAC operan de extremo a extremo | `CA01`, `CA06` | `RUN17`/`RUN18` (`E01`, `E06`), `RUN_UNIT2_2026-12-07` (`E11`) | **Demostrado en entorno evaluado** | Clave local; biometría queda fuera de alcance; secretos vía `.env` local | Gestión manual de `.env` y ausencia de TLS extremo a extremo local | Migrar secretos a KMS/Vault y habilitar HTTPS en despliegue productivo |
| `RF02`, `RF07`, `RF13` · `F03` | El Tótem emite `CENA1` en `< 2000 ms`, bloquea duplicados (`409`) y fuera de turno (`422`), activa vista de impresión y persiste tras recarga | `CA03`, `CA05`, `CA06` | `RUN17`/`RUN18` (`E03`, `E05`, `E06`, `backend-logs.txt`), `E11` | **Demostrado en entorno evaluado** | Transacción aislada en Docker local con reloj `Testing`; impresión validada vía `@media print` | Comportamiento con impresora térmica física y concurrencia alta de fin de turno | Probar en hardware de tótem con impresora real y carga sostenida |
| `RF03`, `RF09` · `F02`/`F06` | GraphQL agrega 4 servicios en 4 viewports sin overflow; los servicios extensibles, horarios y tarifas por perfil se gestionan vía API/Admin | `CA04`, `CA05` | `RUN17`/`RUN18` (`E04`), `RUN_UNIT2_2026-12-07` (`P13`, `P22`, `E11`) | **Demostrado en entorno evaluado** | Viewports emulados en Chrome headless; catálogo reducido de prueba | Validación ergonómica en pantallas táctiles y celulares físicos | Ejecutar protocolo manual responsive con dispositivos físicos |
| `RF04` · `F08` | El panel de auditoría refleja estados reales persistidos (`EMITIDO`, `IMPRESO`, `CANJEADO`) tras emisión y recuperación sin errores JS | `CA10` | `RUN17`/`RUN18` (`E10`), `RUN_UNIT2_2026-12-07` (`P19`, `E11`) | **Demostrado en entorno evaluado** | Volumen pequeño de vales en entorno local | Rendimiento de reportes agregados con históricos anuales | Evaluar índices y paginación en `ORDERS_SVC.VOUCHERS` con datos de volumen |
| `RF05` · `F05` | Admin emite vales adicionales desde la UI (`EMITIDO`) y el beneficiario los imprime en el Tótem (`IMPRESO`) | `CA09` | `RUN17`/`RUN18` (`E09`) | **Demostrado en entorno evaluado** | Flujo probado con cuentas de prueba en entorno local | Control operativo de topes mensuales de vales de reunión | Definir política de presupuesto/aprobación de adicionales con RR.HH. |
| `RF06`, `RF08`, `RF11` · `F07`/`F02` | `SEC001` emite en `CENTRAL` y `NORTE`, bloquea duplicados y no supera 10 vales; la asignación de turno (con y sin sucursal explícita) opera correctamente. | `CA02`, `CA05` | `RUN17`/`RUN18` (`E02`), `P14`, `P28`, `P32` (`E11`) | **Demostrado en entorno evaluado** | Dos sedes en red Docker local; cupo probado con emisiones consecutivas. | Latencia entre sedes reales y concurrencia en el límite. | Medir escenarios WAN y ejecuciones paralelas. |
| `RF12` · `F04` | Caja cotiza precios en servidor, calcula diferencia y saldo a favor, protege el vale `IMPRESO` ante caída de `payments` y liquida una sola vez al recuperar | `CA07`, `CA08` | `RUN17`/`RUN18` (`E07`, `E08`, `backend-logs.txt`), `E11` (`P16`, `P30`) | **Demostrado en entorno evaluado** | Caída simulada con `docker compose stop`; sin pasarela POS física | Timeout parcial si `payments` responde después de cancelar en red real | Mantener clave de idempotencia `VOUCHER:{id}` y conciliar pendientes |
| `RF14` · `F08` | El procedimiento PL/SQL `SP_GENERAR_AVISOS_SEMANALES` genera resúmenes semanales y el adaptador registra `ENVIADO_SANDBOX` | `CA10` | `RUN_UNIT2_2026-12-07` (`P18`, `E11`) | **Parcialmente demostrado** | Modo `sandbox` únicamente; no valida entrega real SMTP/API | Correos no llegan a casillas reales hasta configurar proveedor externo | Conectar proveedor SMTP/API real y ejecutar prueba de entrega controlada (`INC-AB-01`) |

### Limitaciones (amenazas a la validez)

1. **Muestra reducida y datos sintéticos:** se validó con 7 cuentas ficticias y catálogo acotado, no con 500–1.000 trabajadores concurrentes.
2. **Entorno local contenedorizado:** todo corrió en Docker Desktop local (y runner CI); no se midió latencia WAN/VPN entre sucursales reales.
3. **Emulación de dispositivos e impresora:** los 4 viewports se verificaron en Chrome headless y la impresión con `window.print()` + `@media print`, sin teléfonos reales ni impresora térmica física.
4. **Fallo inducido de forma controlada:** la indisponibilidad de `payments-service` se provocó con `docker compose stop`, que no reproduce todos los modos de fallo de red (paquetes perdidos o particiones asimétricas).
5. **Correo externo en sandbox (`RF14`):** demuestra generación PL/SQL y contrato del adaptador, pero no entrega SMTP real.
6. **Sesgo del implementador:** las suites automatizadas fueron escritas por el mismo equipo desarrollador, mitigado al validar contra respuestas reales de Oracle y no contra mocks.
7. **Secretos locales y usabilidad con usuarios reales:** los secretos residen en `.env` local (no en gestor productivo) y no se ejecutaron pruebas de campo para medir curva de aprendizaje (`< 4 h`) o tasa de error humana (`< 1 %`).

---

## Etapa 7 — Reproducibilidad, aportes del equipo y guion de defensa

### Protocolo manual breve de validación responsiva

Para complementar la verificación automática de Playwright en `P04`, cualquier evaluador puede comprobar la interfaz manualmente en Chrome/Edge DevTools (`Ctrl+Shift+M`) o en dispositivos físicos:

1. Levantar la pila (`docker compose up -d`) y abrir `http://localhost:3000`.
2. Iniciar sesión con `EMP002` / `Libros2026!` en `P02` Tótem y verificar en **4 viewports**: móvil (`375x812`), tablet (`768x1024`), escritorio compacto (`1024x768`) y escritorio amplio (`1440x900`).
3. Confirmar en cada tamaño: (a) ausencia de barra de desplazamiento horizontal, (b) botones de emisión y navegación legibles sin superposición de texto, (c) reflujo ordenado de tarjetas de servicio y vales recientes.
4. Emitir un vale o abrir uno existente y abrir la vista previa de impresión (`Ctrl+P`) verificando que las acciones con clase `.no-print` desaparecen y el comprobante térmico queda legible.
5. Repetir con `CAJ001` en `P03` Caja (`375x812` y `1440x900`) verificando búsqueda de vale, botones `Agregar` del catálogo y visibilidad del mensaje de error con `X-Correlation-ID` si `payments-service` está detenido.
6. Repetir con `ADM001` en `P04` Admin verificando que las tablas y formularios de vales adicionales y auditoría permanecen navegables (`F05`, `F08`).

### Aportes individuales por integrante (Entregable 6)

> Los commits identifican aportes verificables. La última columna indica el tema asignado para la defensa.

| Integrante | Aportes verificables en repositorio (`git log` / archivos) | Aportes complementarios y rol en la defensa |
| --- | --- | --- |
| **Renato Roggia** (`Renato-Roggia`) | Implementación base del prototipo E1 (`73b638d`, `b155ee2`), arquitectura backend .NET 10 + Oracle (`1bc3226`, `0a1ce4b`, `1485899`, `827d7b2`, `2ce39f9`), suite E2E de Entrega 3 (`12dbceb`, `be38052`, `10d44e3`, `f29d680`) y estabilización de CI (`be8d09a`, `c2ac2a7`, `ac40786`, `3b292fc`) | Backend, GraphQL y fallo/recuperación |
| **Isidora Villegas** (`isidora`) | Integración continua en GitHub Actions y credenciales de CI (`df4062a`, `402bd34`, `f883c83`, `eea492f`), pulido visual/tema cálido, modo nocturno Turno 3 y documentación unificada en `Entrega-1` (`6522ba5`) | Diseño navegable, UI responsiva y CI |
| **Cristobal Barahona** (`202373545-0`, `Cristobal`) | Estructura inicial del repositorio (`6f640fb`), actualización de `README.md` y consolidación/redacción de informes de Unidades 1, 2 y 3 (`782b304`, `e6ad308`, `e294b64`, `6c0b75f`) | Caso, documentación y trazabilidad |
| **Rodrigo Ramirez** (`Rodrigo Ramirez`) | Alineación de grilla 12 columnas, wireframe navegable y evidencias E1 (`3a1b243`, `155cf67`), corrección de `ClientsModule.cs` + `P32` + documentación UML M1–M10 y validación 33/33 en E2 (`731397b`, `3572d0f`), modelo C4 `.dsl`, trazabilidad `X-Correlation-ID` en `OrdersModule.cs`/`Program.cs` y cierre de expediente E3 (`Entrega-3`) | `Arquitectura C4, auditoría de evidencias y defensa integral` |

### Guion de la defensa (alineado a la pauta)

1. **Versión, entorno y alcance:** mostrar `git rev-parse --short HEAD`, `docker compose ps` y `Invoke-RestMethod http://localhost:8080/health`, explicando que solo `:3000` y `:8080` son públicos, por qué `RF14` opera en `sandbox` y por qué ADR-001 descarta Big Data y gRPC.
2. **Flujo crítico exitoso (a elección del docente):** entrar al Tótem en vista móvil, mostrar carga GraphQL `miResumenComensal`, emitir `CENA1`, recargar la página y corroborar la fila persistida en Oracle / API.
3. **Escenario de rechazo o fallo controlado y recuperación:** en Caja, detener `payments-service` antes de confirmar, mostrar el error con `X-Correlation-ID`, `504` en REST, `partialErrors` en GraphQL y que el vale sigue `IMPRESO`; levantar `payments-service`, reintentar el mismo carrito y mostrar 1 solo pago `LIQUIDADO` y estado `CANJEADO`.
4. **Reconstrucción de cadena probatoria:** elegir una fila de [`TRAZABILIDAD_UNIDAD_3.csv`](TRAZABILIDAD_UNIDAD_3.csv) y navegar desde el requisito hasta `summary.json`, captura PNG y línea coincidente de `backend-logs.txt` en `docs/evidencias/entrega-3/`.
5. **Explicación de corrección y regresión:** mostrar `INC-01` (`RUN01/`), `INC-05` (`ClientsModule.cs` + `P32`) o `INC-06` (propagación de `X-Correlation-ID`) junto con la evidencia posterior que valida la corrección.
6. **Cierre y aportes individuales:** cada integrante explica su bloque y las limitaciones declaradas sin alterar retroactivamente los resultados entregados.

### Control final del equipo

- [x] **¿Se puede iniciar el sistema con las instrucciones entregadas?** Sí (`docker compose build gateway && docker compose up -d` con `.env` configurado según `.env.example`).
- [x] **¿Los servicios propios operan realmente?** Sí (Oracle Free 23 + 7 servicios ASP.NET Core 10 + Nginx).
- [x] **¿Cada conclusión tiene pruebas y evidencias localizables?** Sí (`E01`–`E12` y `TRAZABILIDAD_UNIDAD_3.csv`).
- [x] **¿Se conservaron fallos y limitaciones?** Sí (`RUN01`, `RUN02`, `RUN07`, `RUN_UNIT2_23-44/45`, `INC-AB-01` y 7 amenazas a la validez).
- [x] **¿La matriz cubre todos los requisitos?** Sí (`RF01`–`RF14`).
- [x] **¿Las capturas y logs están libres de credenciales?** Sí (sanitización automática en `backend-logs.txt` y exclusión de secretos en reportes).
- [x] **¿Los resultados corresponden a la versión final declarada?** **Ejecutar `bash tests/oracle/run-entrega3-cycle.sh` (Git Bash/Linux/macOS) o `.\tests\oracle\run-entrega3-cycle.ps1` (PowerShell) sobre el commit final limpio de `Entrega-3`** para regenerar `RUN17` y `RUN18` (incluyendo `backend-logs.txt`) con `codeCommit = HEAD` y `sourceWorktreeClean = true`, y luego marcar esta casilla como `[x]`.

Además, el repositorio incluye el workflow de GitHub Actions ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) que compila todo y ejecuta las suites E1, E2 y E3 en cada push a `Entrega-3` o pull request hacia `main`/`Entrega-3`.
