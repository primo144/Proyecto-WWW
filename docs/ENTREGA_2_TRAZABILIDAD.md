# Anexo de trazabilidad — Unidad 2

Este documento acompaña al [informe de arquitectura](INFORME_UNIDAD_2_BACKEND.md) con el detalle completo de los Módulos 1 al 10 en `Entrega-2`: supuestos, contratos HTTP y ejemplos JSON, registro de stakeholders, matriz de permisos por verbo, UML de API Gateway + GraphQL Gateway, clasificación y recorrido de datos restringidos, inventario de secretos con rotación y contingencia, schema GraphQL SDL y matriz de validación.

## 1. Supuestos principales que tomamos

| ID | Qué asumimos | Cómo lo reflejamos | Qué quedaría pendiente en un entorno real |
| --- | --- | --- | --- |
| A01 | La proyección de 2.000 vales/día sale de duplicar la dotación de 500 a 1.000 personas según el Caso 18. | Base para el ADR-001 (sin Big Data/gRPC). | Ajustar con datos reales de operación. |
| A02 | Como el caso no define concurrencia exacta, probamos 10 usuarios por 5 min y una ráfaga de 25 usuarios por 1 min. | `npm run test:oracle:load` mide latencia y CPU/RAM en Docker (`p95 = 41 ms`, 0 fallos). | Dimensionar carga real con la empresa antes de producción. |
| A03 | El tiempo de emisión `< 2 s` (`RF02`) aplica a la operación normal del funcionario en el tótem. | Medido en pruebas funcionales y de navegador contra Oracle. | Definir un SLA formal en producción. |
| A04 | Usamos la zona horaria `America/Santiago`; en pruebas fijamos el reloj en `21:00` para probar `CENA1` del turno 2. | El script activa `DOTNET_ENVIRONMENT=Testing` y al terminar restaura `Production`. | Confirmar reglas de feriados con RR.HH. |
| A05 | El ingreso es con código de funcionario y contraseña (biometría y tarjetas quedan para fase posterior según `RF10`). | PBKDF2-SHA256 + JWT + sesiones en Oracle. | Integrar con directorio o lectores físicos en fase 2. |
| A06 | Los correos semanales (`RF14`) se prueban en modo `sandbox`. | El SP en Oracle arma el resumen y marca `ENVIADO_SANDBOX`. | Configurar `EMAIL_PROVIDER_MODE=http` con proveedor real. |
| A07 | Los únicos endpoints anónimos son `/health`, catálogo público, sucursales, login y refresh. | El resto exige JWT válido y verificación de rol/propiedad en backend. | Confirmar si algún catálogo varía por sucursal. |
| A08 | Los registros de vales, canjes y auditoría no se borran físicamente. | Anular un vale cambia su estado a `ANULADO` conservando trazabilidad. | Definir política de retención/archivo histórico con la empresa. |

## 2. Resumen de cumplimiento (Módulos 1–10)

| Módulo | Dónde está en el proyecto | Cómo se valida |
| --- | --- | --- |
| M1 · Servicios desde pantallas | Sección 3 de este anexo + `Contracts.cs` + `GatewayModule.cs` | `tests/oracle/entrega2-smoke.mjs` |
| M2 · Clases, `«service»` y cardinalidades | Módulo 2 del informe + Sección 5 de este anexo + `01-create-users.sql` | Build .NET + constraints Oracle |
| M3 · Subsistemas e integración | Módulo 3 del informe + secuencia en Sección 5 | Docker Compose + pruebas E2E |
| M4 · Stakeholders y permisos HTTP | Sección 4 de este anexo + chequeos en cada `*Module.cs` | `P02–P06`, `P22–P31` y pruebas UI |
| M5 · Gateway, GraphQL y fronteras | Sección 5 de este anexo + `GatewayModule.cs` | `P24–P26`, `test:oracle:ports` |
| M6 · Rutas, GraphQL y secretos | Sección 7 de este anexo + `.env.example` | `Program.cs` exige secretos `>= 32` chars; `check-public-ports.mjs` |
| M7 · Datos sensibles y cliente | Sección 6 de este anexo + `Security.cs` | IDOR, RBAC, headers falsos, revocación, refresh y `P17` |
| M8 · Separación privada y GraphQL | Sección 8 de este anexo + `GraphQLModule.cs` + `totemView.js`/`adminView.js` | `P07–P09`, `P19` y pruebas en navegador |
| M9 · Analítica, gRPC y carga | ADR-001 del informe + `tests/oracle/load-entrega2.mjs` | [`load-report-2026-11-29T22-21-53-482Z.json`](evidencias/entrega-2/load-report-2026-11-29T22-21-53-482Z.json) |
| M10 · Backend completo y pruebas | `.github/workflows/ci.yml` + `docker-compose.yml` + Sección 9 | [`RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json) |

## 3. Catálogo de contratos HTTP externos

Todos los endpoints reciben y devuelven JSON (`Content-Type: application/json`), propagan `X-Correlation-ID`, manejan montos como enteros en CLP y rechazan campos extra con `400` (`UnmappedMemberHandling.Disallow`).

| ID | Requisito | Pantalla y acción | Verbo y ruta externa | Entrada principal | Salida y errores clave | Clasificación | Acceso |
| --- | --- | --- | --- | --- | --- | --- | --- |
| S00 | RNF | Monitoreo / arranque | `GET /health` | — | `200 { status, service }` | Público | Anónimo |
| S01 | RF12 | P01 listar catálogo | `GET /api/v1/public/products?available=true` | Query `available` opcional | `200 { products }`; `503` BD | Público | Anónimo |
| S02 | RF11 | P01/P02 listar sucursales | `GET /api/v1/public/branches` | — | `200 { branches }` | Público | Anónimo |
| S03 | RF01, RF10 | P01 iniciar sesión | `POST /api/v1/auth/login` | `codigoFuncionario`, `password` | `200 { accessToken, refreshToken, expiresIn, user }`; `400`, `401` | Credencial | Anónimo |
| S04 | RF01, RNF07 | SPA renovar sesión | `POST /api/v1/auth/refresh` | `refreshToken` | `200` tokens rotados; `401` revocado/expirado | Credencial | Anónimo con refresh |
| S05 | RF01, RNF07 | SPA cerrar sesión | `POST /api/v1/auth/logout` | Header `Bearer` | `200 { ok, message }`; `401` | Credencial | Autenticado |
| S08 | RF01, RF08 | P02 consultar ficha propia | `GET /api/v1/clients/employees/me` | Header `Bearer` | `200 { employee }`; `401`, `404` | Personal restringido | Autenticado |
| S09 | RF06, RF08 | P04 listar funcionarios | `GET /api/v1/clients/employees?ids=...` | Query `ids` opcional | `200 { employees }`; `403` | Personal restringido | Admin |
| S10 | RF01, RF08 | P04 consultar funcionario | `GET /api/v1/clients/employees/{id}` | Path `id` | `200 { employee }`; `403` IDOR, `404` | Personal restringido | Dueño o Admin |
| S11 | RF01, RF06, RF08 | P04 crear funcionario + cuenta | `POST /api/v1/clients/employees` | Ficha, `perfilCodigo`, `sucursalCodigo`, `numeroTurno`, `password` | `201 { employee }` (crea cuenta ligada en Auth); `400`, `403`, `409` | Personal / Credencial | Admin |
| S12 | RF08, RF11 | P04 asignar turno mensual | `PUT /api/v1/clients/employees/{id}/shift` | `numeroTurno`, `sucursalCodigo` opcional (fallback sucursal base), `anio`/`mes` opcionales | `200 { shift }`; `400`, `403`, `404` | Interno | Admin |
| S13–S14 | RF03, RF06 | P04 listar/crear/editar perfiles | `GET/POST /api/v1/clients/profiles`, `PUT /profiles/{id}` | Código, nombre, descripción, `permiteMultiVale`, `maxValesPorHorario` | `200`/`201 { profile }`; `400`, `403`, `404`, `409` | Interno | Lee: todos; Edita: Admin |
| S15 | RF11 | P02/P03 sucursales operativas | `GET /api/v1/clients/branches` | — | `200 { branches }` | Público | Autenticado |
| S16–S19 | RF03, RF09 | P02/P04 servicios alimentación | `GET/POST /api/v1/inventory/services`, `PUT /services/{id}` | Código, nombre, horarios por turno, valorizaciones | `200`/`201 { service }`; `400`, `403`, `404`, `409` | Interno | Lee: todos; Edita: Admin |
| S20–S21 | RF03 | P04 valorizaciones por perfil | `GET/PUT /api/v1/inventory/valuations` | `servicioId`, `perfilCodigo`, `valorClp`, `vigente` | `200 { valuations/valuation }`; `400`, `403` | Interno | Lee: todos; Edita: Admin |
| S22–S23 | RF12 | P03/P04 productos del casino | `GET/POST /api/v1/inventory/products`, `PUT /products/{id}` | Código, nombre, categoría, `precioClp`, `disponible` | `200`/`201 { product }`; `400`, `403`, `404`, `409` | Público | Lee: todos; Edita: Admin |
| S24 | RF07 | P02 listar mis vales | `GET /api/v1/orders/vouchers/my?estado=...` | Query `estado` opcional | `200 { vouchers }` | Operativo | Autenticado (propios) |
| S25 | RF04, RF12 | P03/P04 listar vales | `GET /api/v1/orders/vouchers?...` | Filtros `estado`, `servicioCodigo`, `sucursal`, `funcionarioId` | `200 { vouchers }` (máx. 200); `403` | Operativo | Cajero y Admin |
| S26–S27 | RF07, RF12 | P02/P03 buscar vale | `GET /api/v1/orders/vouchers/by-number/{n}` y `/{id}` | Número o UUID | `200 { voucher }`; `403` ajeno, `404` | Operativo | Dueño, Cajero o Admin |
| S28 | RF02, RF06–08, RF11, RF13 | P02 emitir vale en tótem | `POST /api/v1/orders/vouchers/issue` | `servicioCodigo`, `sucursalEmisionCodigo`, `nombreBeneficiarioVisita` opcional | `201 { voucher, elapsedMs }`; `403`, `409` duplicado, `422` fuera horario | Operativo | Funcionario |
| S29 | RF05 | P04 crear vale adicional | `POST /api/v1/orders/vouchers/additional` | `tipoVale`, beneficiario, `servicioCodigo`, `sucursalEmisionCodigo`, `motivoAdicional` | `201 { voucher }`; `400`, `403`, `404`, `422` | Operativo | Admin |
| S30 | RF05, RF07 | P02 imprimir vale emitido | `POST /api/v1/orders/vouchers/{id}/print` | `{}` | `200 { voucher }` (`EMITIDO → IMPRESO`); `403`, `404`, `409` | Operativo | Dueño, Cajero o Admin |
| S31 | RF04, RF07 | P04 anular vale (lógico) | `POST /api/v1/orders/vouchers/{id}/cancel` | — | `200 { voucher }` (`→ ANULADO`); `403`, `409` | Operativo | Admin |
| S32 | RF07, RF12 | P03 canjear vale en caja | `POST /api/v1/orders/vouchers/{numero}/redeem` | `casinoCodigo`, `items [{ productoId, cantidad }]`, `metodoPagoDiferencia` | `201 { voucher, redemption, paymentTransaction }`; `400`, `403`, `404`, `409`, `503`/`504` | Financiero | Cajero |
| S33 | RF04 | P04 reporte auditoría | `GET /api/v1/orders/reports/audit` | — | `200 { summary, byService, byEmployee }`; `403` | Financiero | Admin |
| S34 | RF04, RF12 | P03/P04 listar liquidaciones | `GET /api/v1/payments/transactions` | Filtros `casinoCodigo`, `valeId` | `200 { transactions }`; `403` | Financiero | Cajero (propias) / Admin |
| S35–S36 | RF04, RF12 | P04 rendición y cierre mensual | `GET /api/v1/payments/reconciliation`, `POST .../close` | `casinoCodigo`, `anio`, `mes` | `200`/`201 { summaryByCasino, closures / closure }`; `400`, `403` | Financiero | Admin |
| S37–S38 | RF14 | P02/P04 avisos semanales | `POST /api/v1/payments/notifications/weekly/run`, `GET .../weekly` | `fechaInicio`, `fechaFin` opcionales | `200 { totalProcesados, dispatchedCount, notifications }` | Personal restringido | Run: Admin; Get: propios o todos (Admin) |
| S39 | RF03, RF04, RF08, RF12 | P02/P04 consultas combinadas | `POST /api/v1/graphql` | `{ query, variables }` | `200 { data, errors? }`; `400` límite excedido, `401` | Compuesto | Autenticado |

### Ejemplos JSON con datos ficticios por grupo de contrato

```json
// S01 — GET /api/v1/public/products?available=true -> 200
{ "products": [{ "id": "50000000-0000-4000-8000-000000000001", "codigo": "PROD-001", "nombre": "Sándwich ave palta", "categoria": "Sándwiches", "precioClp": 6500, "disponible": true }] }

// S03 — POST /api/v1/auth/login -> 200
// Request: { "codigoFuncionario": "EMP001", "password": "<password-de-prueba>" }
{ "accessToken": "<jwt-15m>", "refreshToken": "<jwt-7d>", "expiresIn": "15m", "user": { "id": "30000000-0000-4000-8000-000000000001", "codigoFuncionario": "EMP001", "role": "FUNCIONARIO" } }

// S11 / S12 — POST /api/v1/clients/employees y PUT /api/v1/clients/employees/{id}/shift -> 201 / 200
// Request S12 (sin sucursalCodigo, aplica fallback a sucursal base): { "numeroTurno": 2 }
{ "shift": { "anio": 2026, "mes": 12, "numeroTurno": 2, "sucursalAsignadaCodigo": "CENTRAL" } }

// S17 — POST /api/v1/inventory/services -> 201
{ "codigo": "COLACION_EXTRA", "nombre": "Colación Extra", "descripcion": "Servicio extensible", "esBase": false, "horarios": [{ "numeroTurno": 2, "horaInicio": "20:00", "horaFin": "22:00" }], "valorizaciones": [{ "perfilCodigo": "OBRERO", "valorClp": 5600, "vigente": true }] }

// S28 — POST /api/v1/orders/vouchers/issue -> 201
// Request: { "servicioCodigo": "CENA1", "sucursalEmisionCodigo": "CENTRAL", "nombreBeneficiarioVisita": null }
{ "voucher": { "numeroVale": "VAL-20261129-B45D66", "servicioCodigo": "CENA1", "valorClp": 6500, "estado": "IMPRESO" }, "elapsedMs": 31 }

// S32 — POST /api/v1/orders/vouchers/{numero}/redeem -> 201
// Request: { "casinoCodigo": "CASINO_CENTRAL_COMEDOR", "items": [{ "productoId": "50000000-0000-4000-8000-000000000001", "cantidad": 2 }], "metodoPagoDiferencia": "EFECTIVO" }
{ "voucher": { "numeroVale": "VAL-20261129-B45D66", "estado": "CANJEADO" }, "redemption": { "totalConsumoClp": 13000, "valorValeClp": 6500, "saldoAFavorClp": 0, "diferenciaPagadaClp": 6500 }, "paymentTransaction": { "estado": "LIQUIDADO" } }

// S36 / S37 — POST /api/v1/payments/reconciliation/close y POST /api/v1/payments/notifications/weekly/run -> 201 / 200
{ "casinoCodigo": "CASINO_CENTRAL_COMEDOR", "anio": 2026, "mes": 12 }
```

## 4. Stakeholders y matriz de permisos HTTP

### Registro de stakeholders

| Stakeholder | Interés principal | Rol / identidad asociada | Uso de información y permisos |
| --- | --- | --- | --- |
| Visitante anónimo | Consultar oferta del casino e ingresar | Anónimo | Solo catálogo público, sucursales y autenticación |
| Funcionario de planta | Obtener vales de su turno en `< 2 s` | `FUNCIONARIO` | Consulta ficha/vales/avisos propios y emite/imprime sus vales |
| Secretaría de Gerencia | Emitir vales para visitas y gerencia | `FUNCIONARIO` (perfil `SECRETARIA_GERENCIA`) | Igual que funcionario + emisión multi-vale (`maxValesPorHorario = 10`) |
| Cajero del casino externo | Validar vales y registrar consumos/diferencias | `CAJERO` | Busca vales, canjea y consulta sus propias liquidaciones |
| Administrador del sistema | Configurar turnos, tarifas, productos, adicionales y auditoría | `ADMINISTRADOR` | Gestión completa de maestros, vales adicionales, anulación lógica, auditoría, cierres y avisos |
| Gerencia, Contabilidad y Auditoría interna | Control presupuestario, uso de beneficio y rendición mensual | **Sin permisos operativos** | No tienen cuenta directa de escritura; reciben los reportes de auditoría y cierres generados por el Administrador |
| Identidades técnicas (`gateway`, `orders`, `clients`, `graphql`) | Comunicación privada autorizada entre microservicios | `x-internal-service-token` por destino | Autenticación servicio-a-servicio en `private_net`; nunca expuestas al navegador |

### Matriz de permisos por servicio y verbo HTTP (`P` = Permitido, `D` = Denegado, `N/A` = No aplicable)

| ID | Ruta / recurso | GET | POST | PUT | DELETE | Alcance y condición | Verificación |
| --- | --- | :---: | :---: | :---: | :---: | --- | --- |
| S01–S02 | `/public/products`, `/public/branches` | P (Todos) | N/A | N/A | N/A | Solo campos públicos activos | Gateway + Inventory/Clients |
| S03–S04 | `/auth/login`, `/auth/refresh` | N/A | P (Anónimo/Todos) | N/A | N/A | Credenciales PBKDF2 o refresh no revocado | Auth |
| S05 | `/auth/logout` | N/A | P (Autenticado) | N/A | N/A | Revoca sesión propia en `AUTH_SVC.SESSIONS` | Gateway + Auth |
| S08, S10 | `/clients/employees/me`, `/employees/{id}` | P (Propio / Admin) | N/A | N/A | N/A | Funcionario ajeno recibe `403` (anti-IDOR) | Gateway + Clients |
| S09, S11 | `/clients/employees` | P (Admin) / D (Otros) | P (Admin) / D (Otros) | N/A | N/A | Alta crea ficha y llama `AUTH /internal/users` | Gateway + Clients + Auth |
| S12 | `/clients/employees/{id}/shift` | N/A | N/A | P (Admin) / D (Otros) | N/A | Turno `1..3`; fallback a sucursal base si falta | Gateway + Clients |
| S13–S14 | `/clients/profiles`, `/profiles/{id}` | P (Autenticado) | P (Admin) / D (Otros) | P (Admin) / D (Otros) | N/A | Sin borrado físico para mantener historial | Gateway + Clients |
| S16–S23 | `/inventory/services`, `/valuations`, `/products` | P (Autenticado) | P (Admin) / D (Otros) | P (Admin) / D (Otros) | N/A | Desactivación lógica (`activo`/`disponible`) | Gateway + Inventory |
| S24 | `/orders/vouchers/my` | P (Propio) | N/A | N/A | N/A | Filtra por `user.UserId` del JWT verificado | Gateway + Orders |
| S25 | `/orders/vouchers` | P (Cajero, Admin) / D (Func.) | N/A | N/A | N/A | Máximo 200 registros | Gateway + Orders |
| S26–S27 | `/orders/vouchers/by-number/{n}`, `/{id}` | P (Propio, Cajero, Admin) | N/A | N/A | N/A | Funcionario ajeno recibe `403` | Gateway + Orders |
| S28 | `/orders/vouchers/issue` | N/A | P (Func.) / D (Caj., Admin) | N/A | N/A | Valida turno, ventana horaria, perfil y cupo | Gateway + Orders + Clients + Inventory |
| S29, S31 | `/orders/vouchers/additional`, `/{id}/cancel` | N/A | P (Admin) / D (Otros) | N/A | N/A | Anulación lógica solo en `EMITIDO`/`IMPRESO` (sin `DELETE` físico) | Gateway + Orders |
| S30 | `/orders/vouchers/{id}/print` | N/A | P (Propio, Cajero, Admin) | N/A | N/A | Solo transición `EMITIDO → IMPRESO` | Gateway + Orders |
| S32 | `/orders/vouchers/{numero}/redeem` | N/A | P (Cajero) / D (Otros) | N/A | N/A | Vale `IMPRESO`; total calculado en servidor | Gateway + Orders + Inventory + Payments |
| S33 | `/orders/reports/audit` | P (Admin) / D (Otros) | N/A | N/A | N/A | Resumen agregado sin datos sensibles | Gateway + Orders |
| S34 | `/payments/transactions` | P (Cajero: propias; Admin: todas) | N/A | N/A | N/A | `CASHIER_ID = user.UserId` para Cajero | Gateway + Payments |
| S35–S37 | `/payments/reconciliation*`, `/notifications/weekly/run` | P (Admin) / D (Otros) | P (Admin) / D (Otros) | N/A | N/A | Ejecución SP semanal y cierre mensual | Gateway + Payments |
| S38 | `/payments/notifications/weekly` | P (Propio / Admin todos) | N/A | N/A | N/A | Correo oculto para no-Admin | Gateway + Payments |
| S39 | `/graphql` | N/A | P (Autenticado) | N/A | N/A | RBAC y propiedad por resolver; límites `depth/alias/cost` | Gateway + GraphQL + servicios |
| Internas | `/payments/transactions/settle`, `/internal/*` | D (`404` GW / `401` int.) | D (`404` GW / `401` int.) | D | D | Bloqueadas en allowlist del Gateway; requieren token interno | Gateway + middleware `Program.cs` |

## 5. UML del Gateway, GraphQL y secuencia de canje

### Clases del API Gateway y GraphQL Gateway (Módulo 5)

```mermaid
classDiagram
  class ApiGateway {
    +Forward(HttpContext)
    +ApplyCorsAndRateLimit()
    +PropagateCorrelationId()
  }
  class RouteResolver {
    +Resolve(path, method) GatewayRoute?
    +RejectUnknownRoute() 404
  }
  class GatewayRoute {
    +string service
    +string internalPath
    +bool anonymous
  }
  class AuthenticationPolicy {
    +VerifyBearerToken(token) UserContext
    +StripUntrustedHeaders()
  }
  class AuthorizationPolicy {
    +RequireRole(context, roles)
    +AuthorizeOwner(user, resource)
  }
  class ServiceTarget {
    +string baseUrl
    +int timeoutMs
  }
  class SecretProvider {
    +GetServiceToken(service) string
    +RequireConfiguredSecret(key)
  }
  class GraphQLGateway {
    +EnforceQueryLimits(depth, aliases, complexity)
    +ExecuteGraphQL()
  }
  class GraphQLSchema {
    +miResumenComensal()
    +detalleVale(numeroVale)
    +panelAuditoria()
    +catalogoCasino(soloDisponibles)
  }
  class GraphQueryResolver {
    +ComposeParallelSubsystems()
    +CapturePartialErrors()
  }
  class UpstreamAdapter {
    +GetAsync(service, path, user, cid)
    +PostAsync(service, path, body, user, cid)
  }
  class AuthService
  class PrivateMicroservice

  ApiGateway "1" --> "1" RouteResolver : allowlist
  RouteResolver "1" --> "1..*" GatewayRoute : define
  ApiGateway "1" --> "1" AuthenticationPolicy : validaIdentidad
  AuthenticationPolicy ..> AuthService : POST_internal_verify
  ApiGateway "1" --> "1..*" ServiceTarget : destinosPrivados
  ApiGateway ..> SecretProvider : obtieneTokenPorDestino
  ServiceTarget ..> GraphQLGateway : enrutaGraphQL
  ServiceTarget ..> PrivateMicroservice : enrutaREST
  GraphQLGateway "1" --> "1" GraphQLSchema : expone
  GraphQLSchema "1" --> "1" GraphQueryResolver : resuelve
  GraphQueryResolver ..> AuthorizationPolicy : verificaRol
  GraphQueryResolver "1" --> "1" UpstreamAdapter : consultaServicios
  UpstreamAdapter ..> SecretProvider : tokenInterno
  UpstreamAdapter ..> PrivateMicroservice : httpPrivado
  PrivateMicroservice ..> AuthorizationPolicy : validaReglasYPropiedad
```

**Recorrido autorizado vs. denegado:**
- *Autorizado:* `Browser → Nginx :3000 → Gateway :8080` → `RouteResolver` valida allowlist → `AuthenticationPolicy` verifica `Bearer` contra `auth-service /internal/verify` → Gateway limpia cabeceras del cliente, adjunta `x-internal-service-token`, `x-user-*` y `X-Correlation-ID` → microservicio destino valida token interno + rol/propiedad → responde `200/201`.
- *Denegado:* (a) ruta no listada (`/api/v1/payments/transactions/settle` o `/api/v1/internal/*`) → `404 ROUTE_NOT_FOUND` en el Gateway sin tocar ningún microservicio; (b) sin token o sesión revocada → `401`; (c) rol insuficiente o recurso ajeno (IDOR) → `403 FORBIDDEN` en el microservicio destino; (d) llamada directa dentro de `private_net` sin `x-internal-service-token` válido → `401 INVALID_INTERNAL_IDENTITY`.

### Flujo de canje en caja (secuencia)

```mermaid
sequenceDiagram
  actor Cajero
  participant SPA as Browser / Caja
  participant GW as API Gateway
  participant Auth as Auth Service
  participant Orders as Orders Service
  participant Inv as Inventory Service
  participant Pay as Payments Service
  participant DB as Oracle schemas
  Cajero->>SPA: busca vale, elige productos y casino
  SPA->>GW: POST /orders/vouchers/{n}/redeem + Bearer
  GW->>Auth: verifica sesión activa y rol
  Auth-->>GW: UserContext validado
  GW->>Orders: reenvía identidad + token interno
  Orders->>DB: busca vale en estado IMPRESO
  Orders->>Inv: cotiza productos con precios oficiales
  Inv->>DB: lee catálogo disponible
  Inv-->>Orders: detalle y total
  Orders->>Pay: liquida con llave VOUCHER:{id}
  Pay->>DB: guarda transacción idempotente
  Pay-->>Orders: pago LIQUIDADO
  Orders->>DB: actualiza vale a CANJEADO y guarda items
  Orders-->>GW: vale + detalle + pago
  GW-->>SPA: respuesta + X-Correlation-ID
  SPA-->>Cajero: muestra saldo a favor o diferencia
```

### Justificación de cardinalidades del dominio

| Relación | Cardinalidad | Por qué es así en el caso |
| --- | --- | --- |
| Funcionario – PerfilComensal | `*` a `1` | Cada funcionario tiene un perfil (Obrero, Jefe, Secretaria multi-vale, etc.). |
| Funcionario – TurnoMensual | `1` a `0..*` | El turno se asigna mes a mes (`UNIQUE(EMPLOYEE_ID, SHIFT_YEAR, SHIFT_MONTH)`). |
| Servicio – VentanaServicio | `1` a `0..*` | Un servicio base tiene ventanas por turno (ej. Desayuno en T1 y T3), y un adicional como `REUNION_COFFEE` puede no tener ventana fija. |
| Servicio – ValorizacionPerfil | `1` a `1..*` | Cada servicio activo tiene tarifas positivas por perfil. |
| Funcionario – Vale | `0..1` a `0..*` | Un vale normal tiene titular; uno de visita no personalizada deja `EMPLOYEE_ID` nulo. |
| Vale – Canje | `1` a `0..1` | Un vale se puede canjear máximo una vez (`UNIQUE(VOUCHER_ID)`). |
| Canje – CanjeItem | `1` a `1..*` | Todo canje debe incluir al menos un producto consumido. |
| Canje – TransaccionPago | `1` a `1` | Cada canje queda amarrado a una sola liquidación idempotente. |

## 6. Clasificación, resguardo y recorrido de datos restringidos

| Dato | Finalidad | Clasificación | Sistema custodio | Roles autorizados | Representación en frontend | Protección | Retención |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Nombre, categoría, disponibilidad y precio de producto | Exhibir oferta y cotizar | Público | `INVENTORY_SVC` | Anónimo (lectura); Admin (edición) | Catálogo y Caja | Validación de esquema y precios solo server-side | Historial activo/inactivo |
| Código, nombre, perfil, sucursal y turno | Emitir vales según turno | Interno | `CLIENTS_SVC` | Titular y Admin | Tótem y Admin | JWT + RBAC + anti-IDOR | Activo/inactivo |
| `RUT` y `EMAIL` | Identificación laboral y avisos semanales (`RF14`) | Personal restringido | `CLIENTS_SVC` | Titular y Admin (correo oculto en `notifications/weekly` a no-Admin) | Solo ficha propia / tabla Admin | Acceso restringido por `userId`/rol; excluidos de logs y catálogo | Mientras dure relación laboral / auditoría |
| Contraseña, hash PBKDF2, refresh hash, JWT | Autenticación y control de sesiones | Credencial | `AUTH_SVC` | Solo `auth-service` | Nunca vuelve el hash; SPA guarda tokens en `sessionStorage` | PBKDF2-SHA256 (210k + sal 16B), SHA-256 en sesiones, revocación en logout | Sesiones expiran en 7 días o al revocar |
| Vales, consumos, pagos y cierres | Control financiero y auditoría | Operativo / financiero | `ORDERS_SVC`, `PAYMENTS_SVC` | Titular (vales), Cajero (sus canjes), Admin (todo) | Recibo, Caja y Panel Auditoría | Idempotencia, anulación lógica, `UnmappedMemberHandling.Disallow` | Conservación histórica sin borrado físico |

**Recorrido de un dato restringido (`RUT` y `EMAIL`):**
1. **Captura:** un `ADMINISTRADOR` ingresa `rut` y `email` en `POST /api/v1/clients/employees` (`adminView.js` → `Gateway` → `clients-service`), donde se validan formato y longitudes.
2. **Almacenamiento:** se persiste exclusivamente en `CLIENTS_SVC.EMPLOYEES` (nunca se duplica en `AUTH_SVC` ni en `ORDERS_SVC`).
3. **Consulta controlada:** solo `GET /employees/me` (titular) y `GET /employees` (`ADMINISTRADOR`) incluyen `rut` y `email` en el DTO; otro funcionario que intente consultar un ID ajeno recibe `403 FORBIDDEN` (`P05`).
4. **Uso operativo (`RF14`):** `PAYMENTS_SVC.SP_GENERAR_AVISOS_SEMANALES` lee `EMAIL` con permiso `SELECT` mínimo para poblar `PAYMENTS_SVC.WEEKLY_NOTICES`; los logs solo registran `employeeCode` y `state`, jamás el correo ni el RUT.
5. **Conservación:** no se borra físicamente para preservar auditoría de vales; las bajas se manejan mediante bandera `ACTIVE = 0`.

## 7. Inventario simbólico de secretos, rotación y operaciones GraphQL

### Inventario simbólico de secretos (Módulo 6)

| Referencia | Tipo | Emisor | Consumidor | Finalidad | Ubicación segura | Alcance | Rotación, revocación y contingencia |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `ORACLE_SYSTEM_PASSWORD` | Credencial BD admin | Administrador infra | Contenedor `oracle` | Inicialización de instancia | `.env` local (fuera de Git) / gestor de secretos en prod | Solo administración `oracle` (`private_net`) | Rotar vía `ALTER USER` + actualizar gestor; sin exposición externa |
| `*_DB_PASSWORD` (5 claves) | Credencial esquema BD | Administrador infra | Cada microservicio (`AUTH`, `CLIENTS`, `INVENTORY`, `ORDERS`, `PAYMENTS`) | Acceso exclusivo a su esquema Oracle | `.env` local / gestor de secretos | Mínimo privilegio por esquema | Rotar por servicio sincronizando `01-create-users.sql` o `ALTER USER`; revocar clave anterior |
| `JWT_SECRET` | Secreto simétrico HMAC (`>= 32` chars) | Equipo seguridad | Solo `auth-service` | Firmar y verificar access/refresh JWT | `.env` local / Vault-KMS en prod | Emisión y verificación de sesiones | Rotar periódicamente (invalida tokens previos); ante filtración, rotar y revocar sesiones en `AUTH_SVC.SESSIONS` |
| `INTERNAL_TOKEN_*` (6 tokens distintos) | Token servicio-a-servicio (`>= 32` chars) | Equipo seguridad | Gateway y clientes internos (`clients`, `orders`, `graphql`) | Autenticar llamadas privadas en `private_net` (`FixedTimeEquals`) | `.env` local / Vault-KMS en prod | Un secreto por servicio destino | Rotar por servicio y reiniciar emisor/receptor; ante filtración se revoca solo el token comprometido sin afectar el resto |
| `EMAIL_API_KEY` | API Key externa | Proveedor de correo | Solo `payments-service` | Despacho de avisos en modo `http` | `.env` local / gestor de secretos | Solo envío de correo (`sandbox` por defecto) | Revocar en panel del proveedor; si falta en modo `http`, responde `503 EMAIL_PROVIDER_NOT_CONFIGURED` sin perder registros en `WEEKLY_NOTICES` |

> **Contingencia y transporte (TLS):** `Program.cs` impide arrancar cualquier servicio con secretos faltantes, `< 32` chars o prefijo `CHANGE_ME` (*fail-closed*). En entorno local Docker se usa HTTP sobre `private_net`; en despliegue productivo corresponde terminación TLS (HTTPS) en el reverse proxy público y TLS/mTLS entre Gateway y microservicios privados.

### Matriz de operaciones GraphQL (Módulos 6 y 8)

| Operación | Tipo | Campos autorizados | Resolver | Subsistemas consultados | Control de acceso y límites |
| --- | --- | --- | --- | --- | --- |
| `miResumenComensal` | `Query` | `fechaConsultada`, `horaServidor`, `funcionario` (propio), `sucursales`, `serviciosDelTurno`, `valesDisponiblesParaImprimir`, `valesRecientes` (top 20), `avisosSemanales`, `partialErrors` | `GraphQuery.GetMealSummary` | `clients`, `inventory`, `orders`, `payments` (paralelo) | Sesión verificada (datos filtrados al `userId` del token); `depth <= 4`, `aliases <= 40`, `complexity <= 500` |
| `detalleVale(numeroVale)` | `Query` | Campos de `VoucherDto` | `GraphQuery.GetVoucher` | `orders` | Sesión verificada + verificación de propiedad/rol en `orders` |
| `panelAuditoria` | `Query` | `resumen`, `porServicio`, `rendicionCasinos`, `partialErrors` | `GraphQuery.GetAuditPanel` | `orders`, `payments` | Solo `ADMINISTRADOR` (`RequireRole`) |
| `catalogoCasino(soloDisponibles)` | `Query` | Campos de `ProductDto` | `GraphQuery.GetCatalog` | `inventory` | Sesión verificada |

## 8. Agregaciones GraphQL y clasificación por naturaleza

### Schema GraphQL SDL (`backend/Libros.Api/GraphQLModule.cs`)

```graphql
type Query {
  miResumenComensal: MealSummaryGraph!
  detalleVale(numeroVale: String!): VoucherDto!
  panelAuditoria: AuditPanelGraph!
  catalogoCasino(soloDisponibles: Boolean! = true): [ProductDto!]!
}

type MealSummaryGraph {
  fechaConsultada: String!
  horaServidor: String!
  funcionario: EmployeeSummaryGraph!
  sucursales: [BranchDto!]!
  serviciosDelTurno: [FoodServiceGraph!]!
  valesDisponiblesParaImprimir: [VoucherDto!]!
  valesRecientes: [VoucherDto!]!
  avisosSemanales: [WeeklyNoticeDto!]!
  partialErrors: [PartialErrorGraph!]!
}

type AuditPanelGraph {
  resumen: AuditSummaryGraph!
  porServicio: [AuditServiceGraph!]!
  rendicionCasinos: [CasinoSettlementDto!]!
  partialErrors: [PartialErrorGraph!]!
}

type PartialErrorGraph {
  subsystem: String!
  code: String!
  message: String!
}
```

### Consulta y respuesta ficticia (`miResumenComensal`)

```json
// POST /api/v1/graphql (Authorization: Bearer <token-EMP001>)
// { "query": "query { miResumenComensal { funcionario { codigoFuncionario turnoActual { numeroTurno } } serviciosDelTurno { codigo valorClp habilitadoAhora } partialErrors { subsystem code } } }" }
{
  "data": {
    "miResumenComensal": {
      "funcionario": { "codigoFuncionario": "EMP001", "turnoActual": { "numeroTurno": 1 } },
      "serviciosDelTurno": [
        { "codigo": "DESAYUNO", "valorClp": 3500, "habilitadoAhora": false },
        { "codigo": "ALMUERZO", "valorClp": 6500, "habilitadoAhora": false }
      ],
      "partialErrors": []
    }
  }
}
```

## 9. Matriz de validación requisito → evidencia (Módulo 10)

`summary.json` en esta tabla se refiere al [reporte local de 34 pruebas aprobadas](evidencias/entrega-2/RUN_UNIT2_2026-12-08T17-36-29-594Z/summary.json); los archivos de navegador y carga se documentan en el [índice](evidencias/entrega-2/README.md).

| Requisito / control | Pantalla | Servicio(s) | Prueba(s) | Resultado | Evidencia |
| --- | --- | --- | --- | --- | --- |
| RF01, RF10 · Autenticación, sesiones y revocación | P01 Login | `gateway`, `auth` | `P03`, `P20`, `P21` | Aprobado | `RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json` |
| RF02 · Emisión de vale `< 2 s` | P02 Tótem | `gateway`, `orders`, `clients`, `inventory` | `P15`, `ui-workflows` | Aprobado | `summary.json`, `ui-workflows-report.json` |
| RF03, RF09 · Perfiles, valorizaciones y servicio extensible | P02, P04 Admin | `clients`, `inventory` | `P10`, `P13` | Aprobado | `summary.json` |
| RF04 · Auditoría y rendición mensual | P04 Admin | `orders`, `payments`, `graphql` | `P19`, `P33` | Aprobado | `summary.json`: agregación y totales del cierre mensual cotejados contra transacciones persistidas |
| RF05 · Vales adicionales e impresión | P04 Admin, P02 Tótem | `orders`, `clients`, `inventory` | `ui-workflows` | Aprobado | `ui-workflows-report.json`, `ui-totem-vale-impreso.png` |
| RF06, RF08, RF11 · Turnos, sedes y alta ligada | P02, P04 Admin | `clients`, `auth`, `orders`, `graphql` | `P11`, `P14`, `P28`, `P31`, `P32` | Aprobado | `summary.json`, `ui-admin-report.json` |
| RF07, RF13 · Persistencia, anti-duplicados y horarios | P02 Tótem | `orders`, `inventory` | `P15`, `P31` | Aprobado | `summary.json` |
| RF12 · Canje en caja, diferencia y saldo a favor | P03 Caja | `orders`, `inventory`, `payments` | `P12`, `P16`, `P17`, `P30`, `ui-workflows` | Aprobado | `summary.json`, `ui-caja-vale-canjeado.png`, `ui-caja-saldo-favor.png` |
| RF14 · Avisos semanales PL/SQL | P02, P04 Admin | `payments` (`SP_GENERAR_AVISOS_SEMANALES`) | `P18` | Parcial (`sandbox`) | `summary.json` |
| Seguridad · Anónimos, IDOR, RBAC, headers, rutas internas y límites GraphQL | Todas | `gateway`, `auth`, `graphql`, servicios | `P01`, `P02`, `P04–P09`, `P22–P27`, `P29`, `test:oracle:ports` | Aprobado | `summary.json`, `check-public-ports.mjs` |
| Carga / ADR-001 · Concurrencia 10 y 25 usuarios | P01, P02 | `gateway`, `inventory`, `graphql`, Oracle | `test:oracle:load` | Aprobado (`p95 = 41 ms`, 0 fallos) | [`load-report-2026-11-29T22-21-53-482Z.json`](evidencias/entrega-2/load-report-2026-11-29T22-21-53-482Z.json) |
