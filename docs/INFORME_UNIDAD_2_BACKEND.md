# Informe de arquitectura y backend · Unidad 2

**Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)  
**Integrantes:** Cristobal Barahona (202373545-0), Renato Roggia (202204594-9), Isidora Villegas (202203026-7), Rodrigo Ramirez\
**Stack usado:** .NET 10 (C#, ASP.NET Core), Oracle Database Free 23.26.4, Hot Chocolate GraphQL y Docker Compose.

Este informe documenta el diseño e implementación del backend seguro en `Entrega-2` con Oracle y .NET (siguiendo los requisitos funcionales `RF01–RF14` y no funcionales `RNF01–RNF16` del Caso 18). El detalle completo de contratos JSON, matriz de verbos por rol, UML del Gateway y GraphQL, clasificación de datos, recorrido de dato restringido, schema SDL, inventario de secretos y matriz de validación está en [`ENTREGA_2_TRAZABILIDAD.md`](ENTREGA_2_TRAZABILIDAD.md). Las evidencias de ejecución están en [`evidencias/entrega-2/`](evidencias/entrega-2/).

> En `Entrega-1` quedó el prototipo previo con API simulada; a partir de la Entrega 2 implementamos el backend completo en .NET 10 y Oracle Database Free para cumplir con `RNF03` y `RNF04` del caso.

## Módulo 1 — Servicios derivados del frontend

Todos los endpoints externos se publican a través del API Gateway bajo `/api/v1` para que el navegador nunca invoque directamente a los microservicios privados. El backend valida los datos de entrada (`UnmappedMemberHandling.Disallow`), calcula precios y totales en servidor y controla turnos, ventanas horarias, permisos y transiciones de estado.

| ID | Requisitos | Pantalla / uso | Endpoint principal | Clasificación de datos | Regla clave |
| --- | --- | --- | --- | --- | --- |
| S01 | RF12 | P01 catálogo público | `GET /api/v1/public/products?available=true` | Público | Anónimo; solo campos del catálogo disponible |
| S02 | RF11 | P01 / P02 sucursales | `GET /api/v1/public/branches` | Público | Anónimo; sucursales y casinos activos |
| S03–S05 | RF01, RF10 | P01 sesión | `POST /api/v1/auth/login`, `/refresh`, `/logout` | Credencial | PBKDF2-SHA256; refresh rotado y revocable en BD |
| S08–S15 | RF03, RF06, RF08 | P02 / P04 funcionarios, turnos y perfiles | `GET /clients/employees/me`, `GET/POST /employees`, `PUT /employees/{id}/shift`, `GET/POST/PUT /profiles` | Interno / Personal restringido | Titular solo lee su ficha; Admin gestiona altas ligadas a Auth y turnos |
| S16–S23 | RF03, RF09, RF12 | P02 / P03 / P04 inventario | `GET/POST/PUT /inventory/services`, `/valuations`, `/products` | Público / Interno | Autenticados leen; solo Admin crea o modifica |
| S24–S31 | RF05, RF07, RF08 | P02 / P04 vales | `GET /orders/vouchers/my`, listados, adicionales, imprimir y anular | Operativo | Control de propiedad, estado y anulación lógica |
| S28 | RF02, RF06, RF07, RF08, RF11, RF13 | P02 emisión en tótem | `POST /api/v1/orders/vouchers/issue` | Operativo | Solo Funcionario; valida turno, ventana, cupo y `< 2 s` |
| S32 | RF07, RF12 | P03 canje en caja | `POST /api/v1/orders/vouchers/{numero}/redeem` | Operativo / Financiero | Solo Cajero; `orders` cotiza en `inventory` y liquida en `payments` |
| S33–S38 | RF04, RF14 | P03 / P04 auditoría, pagos y avisos | `GET /orders/reports/audit`, `/payments/transactions`, `/reconciliation`; `POST /reconciliation/close`, `/notifications/weekly/run`; `GET /notifications/weekly` | Financiero / Personal restringido | Auditoría, cierre y ejecución semanal solo Admin; Cajero ve sus propios canjes |
| S39 | RF03, RF04, RF08, RF12 | P02 / P04 consultas combinadas | `POST /api/v1/graphql` | Compuesto (controlado por rol) | Sesión verificada, RBAC, `partialErrors` y límites de profundidad/costo |

El catálogo desagregado operación por operación y los ejemplos JSON ficticios se encuentran en [`ENTREGA_2_TRAZABILIDAD.md` §3](ENTREGA_2_TRAZABILIDAD.md#3-catálogo-de-contratos-http-externos).

## Módulo 2 — Clases del dominio, servicios públicos y cardinalidades

```mermaid
classDiagram
  class Funcionario {
    +string id
    +string codigo
    +string rut
    +string email
    +string nombreCompleto
    +string rol
    +bool activo
  }
  class PerfilComensal {
    +string id
    +string codigo
    +bool permiteMultiVale
    +int maxValesPorHorario
  }
  class TurnoMensual {
    +string id
    +int anio
    +int mes
    +int numeroTurno
    +string sucursalCodigo
  }
  class ServicioAlimentacion {
    +string id
    +string codigo
    +string nombre
    +bool esBase
    +bool activo
  }
  class VentanaServicio {
    +int numeroTurno
    +string horaInicio
    +string horaFin
  }
  class ValorizacionPerfil {
    +string perfilCodigo
    +int valorClp
    +bool vigente
  }
  class Vale {
    +string id
    +string numeroVale
    +string idempotencyKey
    +string estado
    +int valorClp
    +date fechaVigencia
  }
  class Canje {
    +string id
    +string casinoCodigo
    +int totalConsumoClp
    +int diferenciaClp
    +int saldoFavorClp
  }
  class CanjeItem {
    +string productoId
    +int cantidad
    +int precioUnitarioClp
    +int subtotalClp
  }
  class TransaccionPago {
    +string id
    +string idempotencyKey
    +string estado
    +int montoCubiertoClp
  }

  class AuthService {
    <<service>>
    +login(S03)
    +refresh(S04)
    +logout(S05)
  }
  class ClientsService {
    <<service>>
    +publicBranches(S02)
    +me(S08)
    +manageEmployees(S09_S11)
    +manageProfiles(S12_S15)
  }
  class InventoryService {
    <<service>>
    +publicProducts(S01)
    +manageServices(S16_S19)
    +manageValuations(S20_S21)
    +manageProducts(S22_S23)
  }
  class OrdersService {
    <<service>>
    +queryVouchers(S24_S27)
    +issueVoucher(S28)
    +manageAdditionalAndState(S29_S31)
    +redeemVoucher(S32)
    +auditReport(S33)
  }
  class PaymentsService {
    <<service>>
    +transactions(S34)
    +reconciliation(S35_S36)
    +weeklyNotices(S37_S38)
  }
  class PublicDtos {
    <<dto>>
    EmployeeDto
    FoodServiceDto
    VoucherDto
    PaymentTransactionDto
  }

  Funcionario "*" --> "1" PerfilComensal : pertenece
  Funcionario "1" --> "0..*" TurnoMensual : asignadoPorMes
  Funcionario "0..1" --> "0..*" Vale : titularOpcional
  ServicioAlimentacion "1" --> "0..*" VentanaServicio : habilita
  ServicioAlimentacion "1" --> "1..*" ValorizacionPerfil : valoriza
  Vale "1" --> "0..1" Canje : canjeUnico
  Canje "1" *-- "1..*" CanjeItem : contiene
  Canje "1" --> "1" TransaccionPago : liquidacionIdempotente

  ClientsService ..> Funcionario : administra
  ClientsService ..> PublicDtos : expone
  InventoryService ..> ServicioAlimentacion : administra
  InventoryService ..> PublicDtos : expone
  OrdersService ..> Vale : gestionaCiclo
  OrdersService ..> Canje : registra
  OrdersService ..> PublicDtos : expone
  PaymentsService ..> TransaccionPago : liquida
  PaymentsService ..> PublicDtos : expone
  AuthService ..> Funcionario : autenticaIdentidad
```

**Leyenda UML:** `-->` asociación dirigida con multiplicidades en ambos extremos (`1`, `0..1`, `0..*`, `1..*`); `*--` composición (los ítems de canje no existen fuera de un `Canje`); `..>` dependencia de uso entre servicios (`«service»`) y entidades o contratos (`«dto»`), sin implicar propiedad de registros. El modelo interno de Oracle nunca se expone completo: las respuestas se proyectan mediante DTOs en `backend/Libros.Api/Contracts.cs`.

Las invariantes están reforzadas en Oracle (`db/oracle/01-create-users.sql`): `REDEMPTIONS.VOUCHER_ID` es único para impedir canjes dobles, `VOUCHERS.IDEMPOTENCY_KEY` evita duplicar emisiones en la misma ventana y los vales de visita no personalizados conservan `EMPLOYEE_ID` nulo. La justificación de cada cardinalidad figura en [`ENTREGA_2_TRAZABILIDAD.md` §5](ENTREGA_2_TRAZABILIDAD.md#justificación-de-cardinalidades-del-dominio).

## Módulo 3 — Subsistemas, separación privada e integraciones

| Servicio | Naturaleza | Esquema Oracle | Responsabilidad principal | Dependencias | Respuesta ante fallos |
| --- | --- | --- | --- | --- | --- |
| `gateway` | Frontera / enrutamiento | Sin tablas | Allowlist pública, CORS, rate limit, limpieza de cabeceras, validación JWT y propagación `X-Correlation-ID` | `auth-service` y todos los servicios privados | `401` sesión inválida, `404` ruta no publicada, `429` rate limit, `503`/`504` si un upstream falla o supera `4 s` |
| `auth-service` | Transaccional (identidad) | `AUTH_SVC` | Login PBKDF2, emisión/rotación JWT, sesiones revocables, `/internal/verify`, `/internal/users` | Oracle (`AUTH_SVC`) | `401` credenciales/sesión inválidas; `503` si Oracle no responde |
| `clients-service` | Transaccional (maestros) | `CLIENTS_SVC` | Sucursales, casinos, perfiles, fichas de funcionarios y turnos mensuales | Oracle (`CLIENTS_SVC`) y `auth-service` al dar de alta empleados | Si falla `/internal/users` en `auth-service`, compensa eliminando `SHIFTS` y `EMPLOYEES` recién creados |
| `inventory-service` | Transaccional (catálogo) | `INVENTORY_SVC` | Servicios de alimentación, ventanas por turno, valorizaciones, productos y cotización `/internal/products/quote` | Oracle (`INVENTORY_SVC`) | `409 PRODUCT_UNAVAILABLE` si un producto no está disponible; `400` en datos inválidos |
| `orders-service` | Transaccional (core negocio) | `ORDERS_SVC` | Emisión de vales, adicionales, impresión, anulación lógica, canje en caja y reporte de auditoría | Oracle (`ORDERS_SVC`), `clients`, `inventory`, `payments` | En canje, liquida primero en `payments` con `IdempotencyKey = VOUCHER:{id}` antes de pasar a `CANJEADO`; si `payments` falla, el vale queda `IMPRESO` y el reintento posterior es idempotente |
| `payments-service` | Transaccional + batch semanal | `PAYMENTS_SVC` | Liquidaciones idempotentes, conciliación mensual por casino y avisos semanales (`SP_GENERAR_AVISOS_SEMANALES` + `WeeklyNoticeWorker`) | Oracle (`PAYMENTS_SVC`, con `GRANT SELECT` puntual a `CLIENTS_SVC.EMPLOYEES` y `ORDERS_SVC.VOUCHERS`) y proveedor de correo (`sandbox`/`http`) | Reproducción segura ante reintento (`idempotentReplay: true`) o `409 IDEMPOTENCY_KEY_REUSED` si cambian los montos; worker reintenta en el siguiente ciclo ante fallo transitorio |
| `graphql-gateway` | Agregación privada | Sin tablas | Compone lecturas multi-servicio (`miResumenComensal`, `detalleVale`, `panelAuditoria`, `catalogoCasino`) sin acceso directo a BD | `clients`, `inventory`, `orders`, `payments` | Aísla fallos de dependencias secundarias devolviendo datos disponibles + `partialErrors` explícito; rechaza consultas excesivas con `400` |

> **Justificación del acceso de lectura del procedimiento semanal (`RNF04`):** `PAYMENTS_SVC` no modifica tablas ajenas; únicamente posee `GRANT SELECT` explícito sobre `CLIENTS_SVC.EMPLOYEES` y `ORDERS_SVC.VOUCHERS` para ejecutar el procedimiento almacenado exigido por `RNF04` del Caso 18 (`PAYMENTS_SVC.SP_GENERAR_AVISOS_SEMANALES`), manteniendo las escrituras estrictamente confinadas a `PAYMENTS_SVC.WEEKLY_NOTICES`.

Todos los procesos provienen de la misma imagen .NET (`SERVICE_KIND`), ejecutados en contenedores separados con credenciales Oracle y tokens internos distintos dentro de `private_net` (`internal: true`). Solo Nginx (`3000`) y el Gateway (`8080`) publican puertos en el host.

```mermaid
flowchart LR
  B[Browser] --> F[Nginx :3000]
  F --> G[API Gateway :8080]
  G --> A[Auth :4001]
  G --> C[Clients :4002]
  G --> I[Inventory :4003]
  G --> O[Orders :4004]
  G --> P[Payments :4005]
  G --> Q[GraphQL :4006]
  O --> C
  O --> I
  O --> P
  Q --> C
  Q --> I
  Q --> O
  Q --> P
  A --> DA[(AUTH_SVC)]
  C --> DC[(CLIENTS_SVC)]
  I --> DI[(INVENTORY_SVC)]
  O --> DO[(ORDERS_SVC)]
  P --> DP[(PAYMENTS_SVC)]
```

## Módulo 4 — Stakeholders y permisos HTTP

- **Visitante anónimo:** catálogo público, sucursales y login/refresh.
- **Funcionario (y Secretaria multi-vale):** Tótem, ficha propia, vales propios, avisos propios y emisión/impresión según turno y perfil.
- **Cajero:** Caja Casino, consulta de vale por número y canje; solo consulta sus propias transacciones.
- **Administrador:** perfiles, funcionarios, servicios, tarifas, productos, vales adicionales, anulación lógica (sin borrado físico) y auditoría/rendiciones/avisos.
- **Gerencia, Contabilidad y Auditoría interna:** **sin permisos operativos**; consumen los informes y cierres mensuales generados por el Administrador.

El Gateway descarta cualquier cabecera `x-user-id`, `x-user-code`, `x-user-role` o `x-internal-service-token` enviada desde el navegador, valida el token con `auth-service` y reconstruye el contexto verificado. Cada microservicio exige además `x-internal-service-token` válido y revalida rol y propiedad del recurso. El registro formal de stakeholders y la matriz desglosada por verbo (`GET / POST / PUT / DELETE`) figuran en [`ENTREGA_2_TRAZABILIDAD.md` §4](ENTREGA_2_TRAZABILIDAD.md#4-stakeholders-y-matriz-de-permisos-http).

## Módulo 5 — API Gateway y fronteras de confianza

Se adopta **un único API Gateway público** (`:8080`) y **un GraphQL Gateway privado** (`:4006`). Centralizar la frontera externa en `backend/Libros.Api/GatewayModule.cs` simplifica el mantenimiento de la allowlist, rate limiting, CORS, timeouts (`4 s`), propagación de `X-Correlation-ID` y rechazo de rutas no publicadas (`/internal/*`, `/api/v1/payments/transactions/settle` → `404 ROUTE_NOT_FOUND`), evitando duplicar políticas de borde para una sola aplicación web. El UML completo del Gateway + GraphQL Gateway y los recorridos autorizado/denegado están en [`ENTREGA_2_TRAZABILIDAD.md` §5](ENTREGA_2_TRAZABILIDAD.md#5-uml-del-gateway-graphql-y-secuencia-de-canje).

## Módulo 6 — Secretos e integración

En el repositorio solo existen referencias simbólicas (`.env.example`); los valores locales residen en `.env` (excluido por `.gitignore`). Al iniciar, `Program.cs` aborta el arranque si `JWT_SECRET` o algún `INTERNAL_TOKEN*` está vacío, mide `< 32` caracteres o comienza con `CHANGE_ME`. El inventario completo de secretos (con emisor, consumidor, rotación, contingencia ante filtración/caída y estrategia TLS) y la matriz de operaciones GraphQL están en [`ENTREGA_2_TRAZABILIDAD.md` §7](ENTREGA_2_TRAZABILIDAD.md#7-inventario-simbólico-de-secretos-rotación-y-operaciones-graphql).

## Módulo 7 — Datos personales y seguridad en el cliente

- **Decisión explícita sobre secretos del cliente:** **no** se custodian secretos compartidos ni tokens internos en el navegador. La SPA almacena en `sessionStorage` únicamente el `accessToken` y `refreshToken` emitidos para la sesión del usuario autenticado.
- **Datos personales (`RUT`, correo):** restringidos en `CLIENTS_SVC`; visibles solo para el titular y Administradores, excluidos de logs y del catálogo público.
- **Contraseñas y sesiones:** hash adaptativo PBKDF2-HMAC-SHA256 (210.000 iteraciones + sal de 16 bytes); access token de 15 minutos y refresh de 7 días (hash SHA-256 persistido en `AUTH_SVC.SESSIONS`), rotado en cada refresh y revocable en logout.
- **Integridad de montos:** `UnmappedMemberHandling.Disallow` rechaza con `400` cualquier precio o campo extra inyectado desde el cliente (`P17`).
- La matriz de clasificación y el **recorrido completo de un dato restringido (`RUT` / `EMAIL`)** figuran en [`ENTREGA_2_TRAZABILIDAD.md` §6](ENTREGA_2_TRAZABILIDAD.md#6-clasificación-resguardo-y-recorrido-de-datos-restringidos).

## Módulo 8 — Microservicios privados y agregaciones GraphQL

El `graphql-gateway` (`:4006`, no expuesto al host) resuelve `miResumenComensal` (4 subsistemas en paralelo), `panelAuditoria` (2 subsistemas, solo Admin), `detalleVale` y `catalogoCasino` mediante llamadas HTTP internas autorizadas (sin acceso directo a Oracle). Si una dependencia secundaria como `payments` falla, devuelve los datos restantes junto con `partialErrors` explícito. Además aplica límites de profundidad (`<= 4`), alias (`<= 40`), complejidad (`<= 500`) e `IncludeExceptionDetails = false`. El mapa de naturaleza, schema SDL y consulta/respuesta ficticia figuran en [`ENTREGA_2_TRAZABILIDAD.md` §8](ENTREGA_2_TRAZABILIDAD.md#8-agregaciones-graphql-y-clasificación-por-naturaleza).

## Módulo 9 — Analítica y comunicación gRPC: ADR-001 y caracterización de carga

### Matriz de necesidades del Caso 18

| Dimensión | Valor proyectado / medido | Implicancia arquitectónica |
| --- | --- | --- |
| Dotación y volumen diario | 500 → 1.000 funcionarios tras expansión (`~2.000` vales/día, `~60.000` vales/mes) | Volumen OLTP bajo; Oracle indexado cubre consultas y auditoría sin motor analítico separado |
| Concurrencia pico | Ráfagas en cambios de turno (modeladas con 10 usuarios sostenidos y 25 concurrentes) | HTTP/1.1 JSON + connection pooling en Oracle resuelven holgadamente |
| Tamaño de mensajes | Payloads JSON pequeños (`0,3–4 KB` por respuesta REST/GraphQL) | Sobrecosto de serialización JSON despreciable frente al umbral `< 2 s` |
| Frecuencia de reportes | Auditoría a demanda y aviso semanal batch (lunes `01:00` vía `SP_GENERAR_AVISOS_SEMANALES`) | Cumple `RNF04` directamente en Oracle sin pipeline Big Data / OLAP |
| Latencia esperada | Emisión `< 2.000 ms` (`RF02`) | Medido en carga: `p95 = 41 ms` (margen > 45×) |
| Necesidad de streaming | **No aplica** (operaciones puntuales solicitud/respuesta; sin telemetría continua ni sensores) | No justifica gRPC streaming ni broker de eventos |

### ADR-001: No adoptar subsistema de Big Data separado ni comunicación interna gRPC

- **Estado:** Aceptado (Unidad 2).
- **Contexto:** el Caso 18 requiere emitir/canjear vales en 2 sucursales con hasta 1.000 funcionarios y generar reportes de auditoría y avisos semanales mediante procedimiento almacenado en Oracle (`RNF04`).
- **Alternativas evaluadas:**
  1. *Incorporar pipeline analítico separado + comunicación interna gRPC (.proto)*: útil para millones de eventos diarios o streaming bidireccional, pero añade infraestructura, generación de contratos duplicados y complejidad operativa sin beneficio medible para `~2.000` vales/día.
  2. *Oracle relacional indexado + `SP_GENERAR_AVISOS_SEMANALES` + HTTP/JSON interno + GraphQL Gateway (elegida)*: cumple todos los requisitos funcionales y no funcionales del caso con baja complejidad y trazabilidad directa por `X-Correlation-ID`.
- **Decisión:** no implementar subsistema Big Data ni gRPC en esta versión; mantener Oracle + PL/SQL + HTTP/JSON + GraphQL.
- **Consecuencias y criterio de reversión:** menor costo operacional y de mantenimiento; si en una fase futura la dotación creciera en órdenes de magnitud o se integraran lectores biométricos con streaming en tiempo real (`RF10`), se reevaluaría gRPC y una réplica analítica dedicada.
- **Evidencia reproducible de carga ([`load-report-2026-11-29T22-21-53-482Z.json`](evidencias/entrega-2/load-report-2026-11-29T22-21-53-482Z.json)):**
  - Escenario sostenido (10 usuarios, 5 min, 600 requests, `2 req/s`): **p95 = 41 ms**, 0 fallos.
  - Escenario ráfaga (25 usuarios, 1 min, 500 requests, `8,31 req/s`): **p95 = 41 ms**, 0 fallos.
  - Muestreo de CPU y RAM capturado para los 9 contenedores Docker (30 muestras cada uno).

## Módulo 10 — Compilación, pruebas y limitaciones

- Compila con `dotnet build backend/LibrosBackend.slnx --configuration Release` y valida Compose con `docker compose config --quiet`.
- `.\tests\oracle\run-entrega2-tests.ps1` ejecutó la corrida [`RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json) con **32/32 pruebas aprobadas** (contratos, seguridad, IDOR, GraphQL, alta ligada de empleado, turno 3, emisión, canje con diferencia y saldo a favor, y PL/SQL). Además se añadieron la verificación `P32` (fallback de sucursal base en `PUT /employees/{id}/shift`) y la sonda directa de rechazo `401` sin `x-internal-service-token` en `tests/oracle/check-public-ports.mjs` para la siguiente ejecución de la suite/CI.
- También quedaron guardados los flujos en navegador [`ui-admin-report.json`](evidencias/entrega-2/ui-admin-report.json) y [`ui-workflows-report.json`](evidencias/entrega-2/ui-workflows-report.json).
- La matriz completa `requisito | pantalla | servicio | prueba | resultado | evidencia` figura en [`ENTREGA_2_TRAZABILIDAD.md` §9](ENTREGA_2_TRAZABILIDAD.md#9-matriz-de-validación-requisito--evidencia-módulo-10), y el manual de uso en [`MANUAL_USUARIO.md`](MANUAL_USUARIO.md).

**Limitaciones del proyecto:**
1. El envío de correos semanales (`RF14`) funciona en modo `sandbox` (el adaptador HTTP está implementado, pero sin cuenta SMTP/API externa conectada en pruebas locales).
2. La autenticación usa código y contraseña (biometría y tarjetas quedan para fase posterior según `RF10`).
3. Las pruebas corrieron en Docker local con datos ficticios y navegadores headless; no se midió red WAN entre sucursales físicas ni impresoras térmicas reales.
4. Los microservicios comparten la misma imagen .NET controlada por `SERVICE_KIND`, aunque cada uno corre aislado en su contenedor, con su usuario Oracle y su token interno.
5. Los secretos en entorno local se administran vía `.env` (fuera de Git); en producción deben inyectarse desde un gestor dedicado (ej. HashiCorp Vault / KMS) con terminación TLS.
