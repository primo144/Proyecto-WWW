# Anexo de trazabilidad — Unidad 2

Este documento acompaña al [informe de arquitectura](INFORME_UNIDAD_2_BACKEND.md) con el detalle de contratos, permisos, diagramas del Gateway, clasificación de datos, credenciales y pruebas de carga en la rama `Entrega-3`.

## 1. Supuestos principales que tomamos

| ID | Qué asumimos | Cómo lo reflejamos | Qué quedaría pendiente en un entorno real |
| --- | --- | --- | --- |
| A01 | La proyección de 2.000 vales/día sale de duplicar la dotación de 500 a 1.000 personas según el Caso 18. | Lo usamos de base para el ADR-001 (sin Big Data/gRPC). | Ajustar con datos reales de operación cuando exista. |
| A02 | Como el caso no define concurrencia exacta, probamos 10 usuarios por 5 min y una ráfaga de 25 usuarios por 1 min. | El script `npm run test:oracle:load` mide latencia y uso de CPU/RAM en Docker. | Dimensionar carga real con la empresa antes de salir a producción. |
| A03 | El tiempo de emisión `< 2 s` (RF2) aplica a la operación normal del funcionario en el tótem. | Se mide en la prueba funcional y en los ciclos de navegador. | Definir un SLA formal si se despliega en producción. |
| A04 | Usamos la zona horaria `America/Santiago`; en las pruebas fijamos el reloj en 21:00 para probar `CENA1` del turno 2. | Los scripts prenden `DOTNET_ENVIRONMENT=Testing` y al terminar vuelven a `Production`. | Confirmar reglas de feriados con RR.HH. |
| A05 | El ingreso es con código de funcionario y contraseña (biometría y tarjetas quedan para después). | PBKDF2 + JWT + sesiones en Oracle. | Integrar con directorio o lectores físicos en una fase 2. |
| A06 | Los correos semanales se prueban en `sandbox`. | El SP en Oracle arma el resumen y marca `ENVIADO_SANDBOX`. | Conectar credenciales reales de SMTP o API de correo. |
| A07 | Los únicos endpoints anónimos son catálogo público, sucursales, login y refresh. | El resto exige JWT válido y verificación de rol/dueño en el backend. | Confirmar si algún catálogo varía por sucursal. |
| A08 | Los registros de vales, canjes y auditoría no se borran físicamente. | Anular un vale cambia su estado a `ANULADO` para conservar el historial. | Definir con la empresa cuántos años se guardan antes de archivar o purgar. |

## 2. Resumen de cumplimiento (Módulos 1–10)

| Módulo | Dónde está en el proyecto | Cómo se valida |
| --- | --- | --- |
| M1 · Servicios desde pantallas | Tabla abajo + `backend/Libros.Api/Contracts.cs` + `GatewayModule.cs` | `tests/oracle/entrega2-smoke.mjs` |
| M2 · Clases y cardinalidades | Módulo 2 del informe + `db/oracle/01-create-users.sql` | Build .NET + constraints Oracle |
| M3 · Subsistemas e integración | Módulo 3 del informe + diagrama de secuencia abajo | Docker Compose + pruebas E2E |
| M4 · Stakeholders y permisos | Sección 4 de este anexo + chequeos en cada módulo `.cs` | Pruebas de roles, anónimos e IDOR |
| M5 · Gateway y fronteras | Sección 5 de este anexo + `GatewayModule.cs` | Pruebas de rutas bloqueadas y puertos privados |
| M6 · Secretos e integraciones | Sección 7 de este anexo + `.env.example` | `Program.cs` exige secretos >= 32 chars (no placeholder) |
| M7 · Datos sensibles | Sección 6 de este anexo + `Security.cs` | Pruebas de tokens, hash, IDOR y rechazo de precios falsos |
| M8 · GraphQL privado | `backend/Libros.Api/GraphQLModule.cs` + `totemView.js` / `adminView.js` | Pruebas de agregación, `partialErrors` y límites |
| M9 · Analítica, gRPC y carga | ADR-001 del informe + `tests/oracle/load-entrega2.mjs` | [`load-report-2026-11-30T00-18-48-347Z.json`](evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json) |
| M10 · Backend completo | `.github/workflows/ci.yml` + `docker-compose.yml` + scripts en `tests/oracle/` | [`RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json) |

## 3. Catálogo de contratos HTTP externos

Todos los endpoints reciben y devuelven JSON (`Content-Type: application/json`), devuelven `X-Correlation-ID` y manejan los montos como enteros en pesos chilenos (CLP).

| Recurso | Método y ruta | Entrada principal | Respuesta de éxito | Quién entra |
| --- | --- | --- | --- | --- |
| Health | `GET /health` | — | `200 { status, service }` | Anónimo |
| Catálogo | `GET /api/v1/public/products?available=true` | Query `available` opcional | `200 { products: [...] }` | Anónimo |
| Sucursales | `GET /api/v1/public/branches` | — | `200 { branches: [...] }` | Anónimo |
| Login | `POST /api/v1/auth/login` | `codigoFuncionario`, `password` | `200 { accessToken, refreshToken, expiresIn, user }` | Anónimo |
| Refresh | `POST /api/v1/auth/refresh` | `refreshToken` | Nuevos tokens (rota refresh) | Anónimo con refresh válido |
| Logout | `POST /api/v1/auth/logout` | Header `Bearer` | `200 { ok, message }` | Autenticado |
| Mi ficha | `GET /api/v1/clients/employees/me` | Header `Bearer` | `200 { employee }` | Autenticado |
| Funcionarios | `GET /api/v1/clients/employees?ids=...` | Filtro opcional | `200 { employees }` | Admin |
| Alta funcionario | `POST /api/v1/clients/employees` | Ficha, rol, perfil, turno, password | `201 { employee }` (crea cuenta en Auth con el mismo ID) | Admin |
| Asignar turno | `PUT /api/v1/clients/employees/{id}/shift` | `numeroTurno`, `sucursalCodigo`, año/mes opcional | `200 { shift }` | Admin |
| Perfiles | `GET/POST/PUT /api/v1/clients/profiles` | Datos del perfil y multi-vale | `200` / `201 { profile }` | Todos leen; Admin crea/edita |
| Sucursales op. | `GET /api/v1/clients/branches` | — | `200 { branches }` | Autenticado |
| Productos | `GET/POST/PUT /api/v1/inventory/products` | Datos del producto | `200` / `201 { product }` | Todos leen; Admin crea/edita |
| Servicios | `GET/POST/PUT /api/v1/inventory/services` | Servicios, ventanas y valorizaciones | `200` / `201 { service }` | Todos leen; Admin crea/edita |
| Valorizaciones | `GET/PUT /api/v1/inventory/valuations` | Servicio, perfil, monto, vigente | `200 { valuations }` | Todos leen; Admin actualiza |
| Mis vales | `GET /api/v1/orders/vouchers/my?estado=...` | Filtro opcional | `200 { vouchers }` | Autenticado (solo los propios) |
| Listado vales | `GET /api/v1/orders/vouchers?...` | Filtros opcionales | `200 { vouchers }` | Admin y Cajero |
| Ver vale | `GET /api/v1/orders/vouchers/by-number/{numero}` y `/{id}` | — | `200 { voucher }` | Dueño, Cajero o Admin |
| Emitir vale | `POST /api/v1/orders/vouchers/issue` | `servicioCodigo`, `sucursalEmisionCodigo`, visita opcional | `201 { voucher, elapsedMs }` | Funcionario |
| Vale adicional | `POST /api/v1/orders/vouchers/additional` | Tipo, funcionario/visita, servicio, sucursal, motivo | `201 { voucher }` | Admin |
| Imprimir vale | `POST /api/v1/orders/vouchers/{id}/print` | `{}` | `200 { voucher }` | Dueño / Admin / Cajero |
| Anular vale | `POST /api/v1/orders/vouchers/{id}/cancel` | — | `200 { voucher }` | Admin |
| Canjear vale | `POST /api/v1/orders/vouchers/{numero}/redeem` | Casino, items (`productoId`, `cantidad`), medio de pago | `201 { voucher, redemption, paymentTransaction }` | Cajero |
| Auditoría | `GET /api/v1/orders/reports/audit` | — | `200 { summary, byService, byEmployee }` | Admin |
| Pagos | `GET /api/v1/payments/transactions` | Filtros opcionales | `200 { transactions }` | Admin (todas) / Cajero (propias) |
| Rendición | `GET /api/v1/payments/reconciliation` y `POST .../close` | Casino, año y mes | `200` / `201 { closure }` | Admin |
| Avisos | `POST /api/v1/payments/notifications/weekly/run` y `GET .../weekly` | Rango de fechas opcional | `200` | Admin ejecuta; cada uno ve los suyos |
| GraphQL | `POST /api/v1/graphql` | Query GraphQL | `200 { data, errors? }` | Autenticado |

### Ejemplos de payloads (ficticios)

Login:
```json
// POST /api/v1/auth/login
{ "codigoFuncionario": "EMP001", "password": "<password-de-prueba>" }

// Respuesta 200 (valores ficticios)
{
  "accessToken": "<access-token>",
  "refreshToken": "<refresh-token>",
  "expiresIn": "15m",
  "user": { "id": "<uuid>", "codigoFuncionario": "EMP001", "role": "FUNCIONARIO" }
}
```

Emisión y canje:
```json
// POST /api/v1/orders/vouchers/issue
{ "servicioCodigo": "CENA1", "sucursalEmisionCodigo": "CENTRAL", "nombreBeneficiarioVisita": null }

// POST /api/v1/orders/vouchers/{numero}/redeem
{
  "casinoCodigo": "CASINO_CENTRAL_COMEDOR",
  "items": [{ "productoId": "<uuid-producto>", "cantidad": 2 }],
  "metodoPagoDiferencia": "EFECTIVO"
}
```

## 4. Matriz de permisos por ruta y rol

| Ruta / operación | Anónimo | Funcionario | Cajero | Administrador | Validación extra en backend |
| --- | --- | --- | --- | --- | --- |
| `public/products`, `public/branches`, `auth/login`, `auth/refresh` | Sí | Sí | Sí | Sí | Solo datos públicos del catálogo; refresh válido |
| `auth/logout` | No | Sí | Sí | Sí | Revoca la sesión en `AUTH_SVC.SESSIONS` |
| `POST clients/employees` | No | No | No | Sí | Crea ficha en Clients y cuenta ligada en Auth (`/internal/users`) |
| `GET clients/branches`, `profiles`, `inventory/*` | No | Sí | Sí | Sí | Solo lectura con sesión válida |
| `GET clients/employees/me`, `employees/{id}` | No | Propia | Propia | Sí | Si otro funcionario intenta leer un ID ajeno recibe `403` |
| `GET clients/employees` | No | No | No | Sí | Solo Admin |
| `POST/PUT` en `profiles`, `shift`, `products`, `services`, `valuations` | No | No | No | Sí | Verificado por rol en cada servicio |
| `GET orders/vouchers/my` | No | Propios | Propios (vacío si no tiene) | Propios (vacío si no tiene) | Filtra por el `userId` del token |
| `GET orders/vouchers` | No | No | Sí | Sí | Máximo 200 registros |
| `GET vouchers/by-number/{n}` y `/{id}` | No | Propio | Sí | Sí | Funcionario ajeno recibe `403` |
| `POST vouchers/issue` | No | Sí | No | No | Valida turno, ventana horaria, perfil y cupo |
| `POST vouchers/additional`, `POST vouchers/{id}/cancel` | No | No | No | Sí | Solo Admin; anular solo permite `EMITIDO`/`IMPRESO` |
| `POST vouchers/{id}/print` | No | Propio | Sí | Sí | Pasa de `EMITIDO` a `IMPRESO` |
| `POST vouchers/{n}/redeem` | No | No | Sí | No | Solo Cajero y vale `IMPRESO`; calcula total en servidor |
| `GET orders/reports/audit` | No | No | No | Sí | Solo Admin |
| `GET payments/transactions` | No | No | Propios | Sí | Cajero queda filtrado a su `CASHIER_ID` |
| `reconciliation`, `reconciliation/close`, `notifications/weekly/run` | No | No | No | Sí | Solo Admin |
| `GET notifications/weekly` | No | Propios | Propios | Todos | Cada uno ve los propios salvo Admin |
| `POST graphql` | No | Sí | Sí | Sí | Los resolvers revisan rol y dueño de los datos |
| `POST payments/transactions/settle` y `/internal/*` | `404` | `404` | `404` | `404` | Bloqueado en el Gateway; solo se llama dentro de la red privada |

## 5. UML del Gateway y secuencia de canje

### Clases del API Gateway

```mermaid
classDiagram
  class ApiGateway {
    +Forward(request)
    +Resolve(path, method)
    +ApplyRateLimit()
    +PropagateCorrelationId()
  }
  class RouteResolver {
    +Resolve(path, method) GatewayRoute?
    +RejectUnknownRoute() 404
  }
  class GatewayRoute {
    +service: string
    +internalPath: string
    +anonymous: bool
  }
  class AuthVerifier {
    +VerifyAccessToken(token) UserContext
  }
  class InternalHttpClient {
    +Forward(route, identity, correlationId)
    +ApplyTimeout()
    +StripUntrustedHeaders()
  }
  class SecretProvider {
    +GetServiceToken(service) string
  }
  class AuthService
  class UpstreamService {
    +health()
  }
  ApiGateway "1" --> "1" RouteResolver : listaPermitida
  RouteResolver "1" --> "0..*" GatewayRoute : resuelve
  ApiGateway "1" --> "1" AuthVerifier : validaSesion
  AuthVerifier "1" --> "1" AuthService : internalVerify
  ApiGateway "1" --> "1" InternalHttpClient : reenvia
  InternalHttpClient "1" --> "1" SecretProvider : tokenPorDestino
  InternalHttpClient "1" --> "1..*" UpstreamService : httpPrivado
```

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

## 6. Clasificación y resguardo de datos

| Dato | Clasificación | Dónde se guarda | Quién lo ve y cómo se protege |
| --- | --- | --- | --- |
| Nombre, categoría, disponibilidad y precio de producto | Público | `INVENTORY_SVC.PRODUCTS` | Cualquiera en el catálogo público; solo Admin edita |
| Código, nombre, perfil, sucursal y turno | Interno | `CLIENTS_SVC` | Titular y Admin |
| RUT y correo | Personal restringido | `CLIENTS_SVC.EMPLOYEES` | Solo titular y Admin; el correo se usa para avisos; no se guarda en logs |
| Contraseña / hash / refresh / JWT | Credencial | `AUTH_SVC` | Clave con PBKDF2-HMAC-SHA256 + sal; refresh hasheado con SHA-256; nunca vuelve al frontend |
| Vales, consumos, pagos y cierres | Operativo / financiero | `ORDERS_SVC`, `PAYMENTS_SVC` | Titular, Cajero (sus operaciones) y Admin; montos calculados en backend |

No implementamos purga automática de tablas históricas porque los vales y canjes se necesitan para auditoría y conciliación mensual; las sesiones expiradas o revocadas simplemente dejan de validarse.

## 7. Variables de entorno y secretos

| Variable | Consumidor | Restricción |
| --- | --- | --- |
| `ORACLE_SYSTEM_PASSWORD` | Contenedor Oracle / reset | Solo inicialización y reset |
| `AUTH_DB_PASSWORD`, `CLIENTS_DB_PASSWORD`, `INVENTORY_DB_PASSWORD`, `ORDERS_DB_PASSWORD`, `PAYMENTS_DB_PASSWORD` | Cada servicio con su usuario Oracle | Cada esquema tiene usuario propio |
| `JWT_SECRET` | `auth-service` | Solo firma/verifica JWT |
| `INTERNAL_TOKEN_AUTH`, `CLIENTS`, `INVENTORY`, `ORDERS`, `PAYMENTS`, `GRAPHQL` | Gateway y servicios internos | Distintos por destino; se validan en tiempo constante |
| `EMAIL_API_URL`, `EMAIL_API_KEY` | `payments-service` | Vacíos por defecto en `sandbox`; se llenan si se activa modo `http` |

## 8. Resultados de validación de backend y carga en `Entrega-3`

- **Suite de API, seguridad y UI:** [`RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json) → **32 aprobadas, 0 fallidas**.
- **Prueba de carga local:** [`load-report-2026-11-30T00-18-48-347Z.json`](evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json) → 10 usuarios por 5 min (**p95 = 82 ms**) y ráfaga de 25 usuarios por 1 min (**p95 = 45 ms**), **0 errores** y 30 muestras de CPU/memoria por contenedor.
