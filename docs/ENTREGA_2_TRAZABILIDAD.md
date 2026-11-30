# Entrega 2 — contratos, permisos, datos y supuestos

Este anexo vincula la pauta de Unidad 2 con el backend ejecutable de `Entrega-2`. Los contratos describen la frontera pública de `gateway`; las direcciones de microservicio son privadas. Los ejemplos usan valores ficticios y omiten tokens.

## 1. Registro de supuestos y decisiones

| ID | Supuesto explícito | Consecuencia / cómo se comprueba | Límite pendiente |
| --- | --- | --- | --- |
| A01 | La estimación de 2.000 vales/día proviene del caso y del aumento proyectado de dotación; no hay telemetría productiva entregada. | Se usa como contexto del ADR-001 y no como capacidad medida. | Reemplazar con datos reales al disponer de ellos. |
| A02 | En ausencia de un perfil de concurrencia del curso, se caracteriza el stack con 10 usuarios durante 5 min y una ráfaga de 25 durante 1 min. Alterna catálogo público y resumen GraphQL autenticado con pausas sintéticas de 5 s / 3 s. | `npm run test:oracle:load` informa solicitudes/s, p50/p95/p99/máximo y conteos HTTP; toma CPU/memoria de los contenedores Compose cada 10 s. La última corrida: sostenida 600 solicitudes/2 req/s/p95 41 ms; ráfaga 500/8,31 req/s/p95 41 ms; 0 fallos en ambas. | No representa un modelo estadístico de usuarios reales ni dimensiona producción. |
| A03 | El requisito de emisión <2 s es el umbral funcional existente para una operación normal aislada. No se definió umbral p95 de carga. | El smoke test mide la emisión normal; el informe de carga publica p95 sin convertirlo en SLA. | Acordar SLO con la contraparte antes de afirmar capacidad. |
| A04 | Se usa America/Santiago para turnos, vigencias y notificaciones; CI fija un reloj de prueba a las 21:00 para habilitar CENA1 de turno 2. | El runbook calcula offset DST con la base TZ del runner y revierte servicios a Production al terminar. | Confirmar reglas de calendario/feriados con negocio. |
| A05 | El acceso de funcionarios usa código y contraseña; tarjeta/biometría quedan fuera del alcance actual. | Auth usa PBKDF2, JWT, sesiones persistidas, revocación y rotación de refresh. | El caso no proporcionó un proveedor de identidad corporativo. |
| A06 | El envío de correo se valida en `sandbox`; no se proporcionaron credenciales de proveedor. | El SP PL/SQL genera avisos y el adaptador confirma despacho de prueba. | No se declara entrega SMTP externa ni correo productivo. |
| A07 | Los roles de ejecución son `FUNCIONARIO`, `CAJERO` y `ADMINISTRADOR`; gerencia/contabilidad/auditoría consultan informes institucionales sin cuenta operativa en esta entrega. | Las rutas críticas validan rol dentro del servicio dueño. | Segregación institucional definitiva no fue entregada. |
| A08 | Se permite el catálogo público de productos disponibles y sucursales; el catálogo no incluye datos de personas ni costos de autenticación. | Sólo `GET /api/v1/public/products` y `GET /api/v1/public/branches` son anónimos. | Confirmar si el negocio quiere limitar visibilidad por sucursal. |
| A09 | La pauta no especifica calendario legal de retención ni proceso de borrado. Se conservan los registros de vales, canjes, cierres y auditoría para trazabilidad operativa; no hay purga automática implementada. | La tabla de datos declara retención funcional, no una afirmación legal. Sesiones expiradas dejan de autenticar; su borrado físico no está automatizado. | La organización debe definir plazo, base y proceso de eliminación conforme a sus políticas. |
| A10 | Los datos de pruebas son ficticios; reportes sanitizados no guardan access/refresh tokens ni contraseñas. | Reset Oracle, smoke, browser y carga usan cuentas/productos de seed o identificadores sintéticos. | No usar datos reales en CI/evidencias. |
| A11 | Oracle Free 23c y Docker Compose son la plataforma de demostración local/CI. | Compose valida persistencia y separación por esquemas/usuarios; no configura HA, backup externo ni réplica. | Arquitectura productiva requiere diseño operativo aparte. |
| A12 | Los perfiles de prueba del browser son 1440×900 headless y los tamaños de Entrega 1 son viewport emulado. | Playwright verifica flujo, errores JS y reporta capturas. | No certifica impresora, lector, pantalla táctil ni dispositivo físico. |
| A13 | Los límites actuales GraphQL (profundidad 4, 40 alias, complejidad aproximada 500) son barreras defensivas iniciales. | Pruebas de profundidad y alias verifican respuestas 400. | Ajustar con consultas observadas y presupuesto acordado. |

## 2. Trazabilidad de requisitos y evidencia

| Requisito de la pauta | Diseño / artefacto | Validación reproducible |
| --- | --- | --- |
| M1: servicios derivados de pantallas, entradas/salidas y contratos | Sección 3 de este anexo; DTO en `backend/Libros.Api/Contracts.cs`; ruta externa en `GatewayModule.cs` | `tests/oracle/entrega2-smoke.mjs`; evidencia `summary.json` |
| M2: dominio OO, clases, relaciones y multiplicidades | `INFORME_UNIDAD_2_BACKEND.md`, Módulo 2; justificación abajo | Build .NET + persistencia Oracle; constraints en `db/oracle/01-create-users.sql` |
| M3: sistemas y dependencias/integraciones | Módulo 3 del informe; diagrama de secuencia en sección 5 | Compose, health checks, integración de emisión/canje y GraphQL |
| M4: stakeholders y autorización por operación | Matriz completa en sección 4; rol y titularidad evaluados en los servicios | P02–P06, P22–P31 y pruebas de los roles de browser |
| M5: Gateway, componentes, políticas y frontera de confianza | UML de clases del Gateway en sección 5; configuración en `GatewayModule.cs` | P24–P26, correlation ID, rate limits; prueba de puertos privados |
| M6: credenciales de servicios e integración | Inventario simbólico abajo; variables Compose en `docker-compose.yml` | No se escriben secretos en reportes; `LOCAL/` excluido del contexto Git |
| M7: seguridad y ciclo de vida de datos | Clasificación/retención en sección 6; seguridad del backend en el informe M7 | IDOR, RBAC, cabeceras falsificadas, revocación y replay de refresh |
| M8: GraphQL Gateway conectado a interfaces | Módulo 8 del informe; GraphQL visible en la UI de tótem | P07–P09 y ensayo con GraphQL desde browser/carga |
| M9: decisión razonada sobre big data/gRPC y desempeño | ADR-001 y supuestos A01–A03; perfiles de carga | [`load-report-2026-11-29T22-21-53-482Z.json`](evidencias/entrega-2/load-report-2026-11-29T22-21-53-482Z.json): p95/RPS, errores y CPU/RAM por contenedor |
| M10: backend funcional, persistencia, despliegue y pruebas | `.github/workflows/ci.yml`, Compose, PowerShell runbook | CI compila, levanta Oracle, prueba API/UI, perfila y adjunta evidencias; corrida local consolidada abajo |

## 3. Catálogo de contratos HTTP externos

Todo request JSON usa `Content-Type: application/json`; respuestas JSON incluyen `X-Correlation-ID`. Fechas se serializan como ISO-8601 y montos como CLP entero. Los cambios de precio/estado se resuelven en backend; el browser nunca es fuente de verdad.

| Recurso | Método y ruta | Entrada principal | Respuesta de éxito | Acceso |
| --- | --- | --- | --- | --- |
| Health del Gateway | `GET /health` | — | `200 { status, service }` | Anónimo; sólo estado del Gateway |
| Catálogo | `GET /api/v1/public/products?available=true` | query opcional `available` | `200 { products: [...] }` | Anónimo |
| Sucursales | `GET /api/v1/public/branches` | — | `200 { branches: [...] }` | Anónimo |
| Sesión | `POST /api/v1/auth/login` | `codigoFuncionario`, `password` | `200 { accessToken, refreshToken, expiresIn, user }` | Anónimo |
| Sesión | `POST /api/v1/auth/refresh` | `refreshToken` | nuevos tokens; rota refresh | Anónimo con refresh válido |
| Sesión | `POST /api/v1/auth/logout` | Bearer access | `200 { ok, message }` | Usuario autenticado |
| Funcionario | `GET /api/v1/clients/employees/me` | Bearer | `200 { employee }` | Usuario autenticado; ficha propia |
| Funcionarios | `GET /api/v1/clients/employees?ids=...` | filtro opcional | `200 { employees }` | Admin |
| Funcionarios | `POST /api/v1/clients/employees` | ficha, rol, perfil, turno, password | `201 { employee }`; crea cuenta Auth ligada | Admin |
| Turno | `PUT /api/v1/clients/employees/{id}/shift` | `numeroTurno`, `sucursalCodigo`, año/mes opcional | `200 { shift }` | Admin |
| Perfil | `GET /api/v1/clients/profiles` | — | `200 { profiles }` | Usuario autenticado |
| Perfil | `POST /api/v1/clients/profiles` / `PUT /api/v1/clients/profiles/{id}` | perfil / campos modificables | `201` / `200 { profile }` | Admin |
| Sucursal operativa | `GET /api/v1/clients/branches` | — | `200 { branches }` | Usuario autenticado |
| Productos | `GET /api/v1/inventory/products?available=true` | filtro opcional | `200 { products }` | Usuario autenticado |
| Producto | `POST /api/v1/inventory/products` / `PUT /api/v1/inventory/products/{id}` | código, nombre, categoría, precio, disponibilidad | `201` / `200 { product }` | Admin |
| Servicios | `GET /api/v1/inventory/services?activo=true&turno=2&perfilCodigo=...` | filtros opcionales | `200 { services }` | Usuario autenticado |
| Servicio | `POST /api/v1/inventory/services` / `PUT /api/v1/inventory/services/{id}` | servicio, ventanas y valorizaciones | `201` / `200 { service }` | Admin |
| Valorizaciones | `GET /api/v1/inventory/valuations` / `PUT /api/v1/inventory/valuations` | filtro / perfil, servicio, monto, vigente | `200 { valuations }` / `{ valuation }` | Lectura autenticada; escritura admin |
| Vales propios | `GET /api/v1/orders/vouchers/my?estado=...` | filtro opcional | `200 { vouchers }` | Usuario autenticado; restringe por identidad |
| Vales | `GET /api/v1/orders/vouchers?...` | filtros de estado, servicio, sucursal, persona | `200 { vouchers }` | Admin/cajero |
| Vale individual | `GET /api/v1/orders/vouchers/by-number/{numero}` / `GET /api/v1/orders/vouchers/{id}` | — | `200 { voucher }` | Usuario autenticado; funcionario sólo titular |
| Emisión normal | `POST /api/v1/orders/vouchers/issue` | servicio, sucursal, visita opcional | `201 { voucher, elapsedMs }` | Funcionario; horario/cupo/tarifa validados |
| Emisión adicional | `POST /api/v1/orders/vouchers/additional` | tipo, funcionario/visita, servicio, sucursal, motivo, imprimir | `201 { voucher }` | Admin |
| Impresión | `POST /api/v1/orders/vouchers/{id}/print` | `{}` | `200 { voucher }` | Usuario autenticado; funcionario titular |
| Anulación | `POST /api/v1/orders/vouchers/{id}/cancel` | — | `200 { voucher }` | Admin; sólo estados anulables |
| Canje | `POST /api/v1/orders/vouchers/{numero}/redeem` | casino, items (`productoId`, `cantidad`), medio de pago | `201 { voucher, redemption, paymentTransaction }` | Cajero |
| Auditoría | `GET /api/v1/orders/reports/audit` | — | `200 { summary, byService, byEmployee }` | Admin |
| Pagos | `GET /api/v1/payments/transactions?casinoCodigo=...&valeId=...` | filtros opcionales | `200 { transactions }` | Admin/cajero; cajero ve sus transacciones |
| Rendición | `GET /api/v1/payments/reconciliation` / `POST /api/v1/payments/reconciliation/close` | casino, año, mes para cierre | `200` / `201 { closure }` | Admin |
| Avisos | `POST /api/v1/payments/notifications/weekly/run` / `GET /api/v1/payments/notifications/weekly` | periodo opcional / — | `200` | Admin ejecuta; admin ve todas, funcionario las propias |
| Agregación | `POST /api/v1/graphql` | query GraphQL | `200 { data, errors? }`; errores secundarios aparecen en `partialErrors` del campo | Usuario autenticado; campos aplican rol/titularidad |

### Ejemplos de contrato

Inicio de sesión:

```http
POST /api/v1/auth/login
Content-Type: application/json
```

```json
{"codigoFuncionario":"EMP001","password":"<password de prueba>"}
```

Respuesta ilustrativa (los tokens son valores ficticios):

```json
{"accessToken":"<access-token>","refreshToken":"<refresh-token>","expiresIn":"15m","user":{"id":"<uuid>","codigoFuncionario":"EMP001","role":"FUNCIONARIO"}}
```

Emisión y canje:

```json
{"servicioCodigo":"CENA1","sucursalEmisionCodigo":"CENTRAL","nombreBeneficiarioVisita":null}
```

```json
{"casinoCodigo":"CASINO_CENTRAL_COMEDOR","items":[{"productoId":"<uuid de producto>","cantidad":2}],"metodoPagoDiferencia":"EFECTIVO"}
```

La respuesta de canje contiene la nueva entidad `voucher`, detalle `redemption` con precios cotizados por inventory y `paymentTransaction` liquidada; el cliente no envía precio unitario, descuento ni total calculado.

## 4. Matriz de rutas y permisos

El gateway exige Bearer en todas las rutas salvo las expresamente públicas. Cada servicio vuelve a comprobar la regla de negocio/rol; `x-user-*` del navegador se descarta y reconstruye después de verificar sesión en Auth.

| Ruta / operación | Anónimo | Funcionario | Cajero | Administrador | Control efectivo adicional |
| --- | --- | --- | --- | --- | --- |
| `GET public/products`, `GET public/branches`, `POST auth/login`, `POST auth/refresh` | Sí | Sí | Sí | Sí | Respuesta pública limitada; refresh debe ser válido |
| `POST auth/logout` | No | Sí | Sí | Sí | Revoca sesión persistida |
| Alta de cuenta | No | No | No | Sí, mediante `POST clients/employees` | Clients crea el empleado y solicita a Auth una cuenta interna con el mismo ID; no se publica un alta aislada de usuarios Auth |
| `GET clients/branches`, `GET clients/profiles`, `GET inventory/products/services/valuations` | No | Sí | Sí | Sí | Lectura autenticada |
| `GET clients/employees/me`, `GET clients/employees/{id}` | No | Propia | Propia | Sí | Admin puede consultar fichas; otro funcionario recibe 403 |
| `GET clients/employees` | No | No | No | Sí | `ids` opcional y acotado |
| `POST/PUT clients/profiles`, `POST clients/employees`, `PUT employees/{id}/shift` | No | No | No | Sí | Validación DTO y rol en Clients |
| `POST/PUT inventory/products`, `POST/PUT inventory/services`, `PUT inventory/valuations` | No | No | No | Sí | Precio/catálogo sólo desde Inventory |
| `GET orders/vouchers/my` | No | Sólo propio | Consulta vacía por identidad si no posee ficha | Consulta vacía por identidad si no posee ficha | SQL filtra `EMPLOYEE_ID` del token |
| `GET orders/vouchers` | No | No | Sí | Sí | Filtros opcionales; máximo 200 filas |
| `GET voucher by-number/{n}` / `{id}` | No | Propio | Sí | Sí | Funcionario distinto del titular: 403 |
| `POST vouchers/issue` | No | Sí | No | No | Sólo FUNCIONARIO; valida turno, horario, tarifa y cupo |
| `POST vouchers/additional` | No | No | No | Sí | Tipo, motivo, beneficiario y tarifa validados |
| `POST vouchers/{id}/print` | No | Propio | Sí | Sí | Transición `EMITIDO`→`IMPRESO`; propietario para funcionario |
| `POST vouchers/{id}/cancel` | No | No | No | Sí | Sólo `EMITIDO`/`IMPRESO` |
| `POST vouchers/{n}/redeem` | No | No | Sí | No | Sólo `IMPRESO`; inventario calcula precio y Payments liquida |
| `GET orders/reports/audit` | No | No | No | Sí | Rol comprobado en Orders |
| `GET payments/transactions` | No | No | Sí | Sí | Cajero queda filtrado a `CASHIER_ID` propio |
| `GET reconciliation`, `POST reconciliation/close`, `POST notifications/weekly/run` | No | No | No | Sí | Rol comprobado en Payments |
| `GET notifications/weekly` | No | Sí | Sí | Sí | Funcionario ve su identidad; admin ve todas; otros no tienen ficha de empleado |
| `POST graphql` | No | Sí | Sí | Sí | Query/resolvers autorizan de nuevo por identidad y rol |
| `POST payments/transactions/settle` | No publicada | No publicada | No publicada | No publicada | Sólo Orders→Payments dentro de la red; el Gateway responde 404 para evitar importes/identidades enviados por browser |
| Rutas `/internal/*` y `/health` de servicios internos | No publicadas | No publicadas | No publicadas | No publicadas | Allowlist del Gateway responde 404; red Compose interna |

Los IDs Auth y Clients de un funcionario creado desde Administración se comparten deliberadamente: Auth usa el ID como sujeto de sesión y Clients lo usa como clave de la ficha. La prueba P11/P28 verifica que el nuevo funcionario inicia sesión, carga su resumen GraphQL y puede emitir según su turno/sucursal. El alta de cuentas Auth no se publica por separado, para evitar identidades operativas sin ficha asociada.

**Supuesto/riesgo a revisar:** el código actual deja que cualquier identidad autenticada distinta de `FUNCIONARIO` pase `AuthorizeOwner` en lectura/impresión de vale; el flujo previsto usa Admin/Cajero para operación, pero conviene confirmar si un cajero debe poder consultar o imprimir un vale por ID además de buscarlo para canje.

## 5. UML de Gateway e integración

### Gateway: clases y multiplicidades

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
  ApiGateway "1" --> "1" RouteResolver : allowlist
  RouteResolver "1" --> "0..*" GatewayRoute : resolves
  ApiGateway "1" --> "1" AuthVerifier : every protected request
  AuthVerifier "1" --> "1" AuthService : internal verify
  ApiGateway "1" --> "1" InternalHttpClient : forwards
  InternalHttpClient "1" --> "1" SecretProvider : per-destination token
  InternalHttpClient "1" --> "1..*" UpstreamService : private HTTP
```

El Gateway usa lista de rutas fija, rate limits `auth`/`api`, `UPSTREAM_TIMEOUT_MS`, `X-Correlation-ID`, verificación de token y un token interno distinto por destino. No admite URL upstream aportada por el browser ni publica servicios de dominio. Sólo Nginx `3000` y API Gateway `8080` tienen puertos de host.

| Componente / esquema | Entidades bajo autoridad | Integración principal |
| --- | --- | --- |
| Auth / `AUTH_SVC` | Usuarios, hash de password, sesiones y hash refresh | Firma/verifica token; Orders/Clients no leen su esquema directamente |
| Clients / `CLIENTS_SVC` | Funcionarios, perfiles, sucursales, casinos, turnos | Orders y GraphQL consultan ficha/turno; alta de funcionario solicita creación Auth |
| Inventory / `INVENTORY_SVC` | Productos, servicios, ventanas, valorizaciones | Orders solicita cotización de canje; GraphQL agrega menú/tarifa |
| Orders / `ORDERS_SVC` | Vales, redenciones y líneas de consumo | Consulta Clients/Inventory y solicita liquidación privada a Payments |
| Payments / `PAYMENTS_SVC` | Transacciones, cierres y avisos semanales | Recibe settlement sólo de Orders; SP accede a datos necesarios mediante grants Oracle |
| GraphQL Gateway | Sin entidades persistidas propias | Agrega Clients/Inventory/Orders/Payments por REST privado |
| API Gateway | Sin entidades persistidas propias | Valida Auth y enruta HTTP a servicios autorizados por regla fija |

### Dependencias de componentes y secuencia de canje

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
  GW->>Auth: verifica sesión activa y rol firmado
  Auth-->>GW: UserContext validado
  GW->>Orders: reenvía identidad reconstruida + token interno
  Orders->>DB: consulta vale IMPRESO
  Orders->>Inv: cotiza IDs y cantidades con precios oficiales
  Inv->>DB: lee catálogo disponible
  Inv-->>Orders: detalle cotizado y total
  Orders->>Pay: liquida con llave VOUCHER:{id}
  Pay->>DB: persiste transacción idempotente
  Pay-->>Orders: pago LIQUIDADO
  Orders->>DB: transacción Oracle actualiza vale e inserta canje/items
  Orders-->>GW: vale CANJEADO + detalle + pago
  GW-->>SPA: resultado y X-Correlation-ID
  SPA-->>Cajero: muestra cobertura, diferencia y estado
```

### Motivo de relaciones del dominio (M2)

| Relación | Cardinalidad | Motivo / restricción |
| --- | --- | --- |
| Funcionario–Perfil | muchos a uno | Un funcionario pertenece a un perfil; perfil concentra reglas multi-vale y cupo. |
| Funcionario–TurnoMensual | uno a muchos | La asignación cambia por período; clave única funcionario/año/mes mantiene una asignación vigente por mes. |
| Servicio–Ventana | uno a muchos | Un servicio puede habilitarse en distintos turnos y ventanas. |
| Servicio–Valorización | uno a muchas | Una tarifa vigente depende del perfil comensal. |
| Funcionario–Vale | uno a muchos | Un titular tiene historia; vales de visita admiten titular nulo y nombre beneficiario. |
| Vale–Canje | uno a cero/uno | El vale se consume una vez; `REDEMPTIONS.VOUCHER_ID` es único y la transición exige estado `IMPRESO`. |
| Canje–Ítems | uno a uno o más | Un canje válido incluye líneas de producto, cantidad, precio histórico y subtotal. |
| Canje–Pago | uno a uno | Una llave de idempotencia por vale liga liquidación y resultado financiero. |

## 6. Clasificación, almacenamiento y retención de datos

| Dato | Clasificación | Dueño / acceso | Persistencia y uso | Retención declarada para esta entrega |
| --- | --- | --- | --- | --- |
| Nombre de producto, categoría, disponibilidad, precio de referencia | Público | Inventory; catálogo anónimo sólo expone campos de catálogo | `INVENTORY_SVC.PRODUCTS`; menú/cotización | Mientras el producto exista; no hay borrado automático |
| Nombre de funcionario, código, perfil, sucursal, turno | Interno personal | Clients; titular/admin, datos mínimos en token | `CLIENTS_SVC`; autorización, emisión y turnos | Mientras la ficha sea operativa y para trazabilidad; sin purga automática |
| RUT y correo | Personal restringido | Clients; titular/admin; el correo puede salir sólo por flujo de avisos | `CLIENTS_SVC.EMPLOYEES`; contacto/identificación | Sin plazo entregado; no afirmar borrado ni obligación legal específica |
| Contraseña en claro | Secreto de autenticación | Nunca se almacena ni se devuelve | Entrada TLS/proxy local; PBKDF2-HMAC-SHA256 con salt aleatoria en Auth | No aplica a texto; hash/cuenta conservados hasta desactivación operativa |
| Hash de password / hash refresh / JWT | Credencial | Auth/Gateway sólo; nunca UI/log/evidencia | `AUTH_SVC.USERS`, `AUTH_SVC.SESSIONS`, Bearer en memoria | Access 15 min; refresh 7 días y rotación; filas expiradas/revocadas sin borrado automático |
| Vale, tipo, beneficiario, valor, sucursal, estado | Financiero/operativo personal | Orders; funcionario titular, cajero en operación, admin auditoría | `ORDERS_SVC.VOUCHERS`, transiciones y comprobante | Historial conservado para trazabilidad de vales; plazo organizacional pendiente |
| Detalle de consumo/precio histórico/canje | Financiero | Orders/Payments; cajero dueño de transacción, admin rendición | `REDEMPTIONS`, `REDEMPTION_ITEMS`, `PAYMENTS_SVC.TRANSACTIONS` | Conservado para conciliación; sin purge job |
| Cierres, reportes, avisos semanales | Financiero/operativo; avisos incluyen contacto | Payments; admin global, funcionario sólo sus avisos | `RECONCILIATIONS`, `WEEKLY_NOTICES` y SP | Conservación funcional; sin calendario ni borrado automático |
| `X-Correlation-ID`, métricas de carga, status y latencia | Operativo seudónimo | Gateway/CI; correlación sin token | respuesta/log sanitizado/artefacto; carga alterna rutas y no datos reales | Artefactos CI por 30 días; logs Compose no son almacenamiento de negocio |

La pauta no entregó una política institucional de privacidad/retención; la solución evita inventar un plazo legal. La ausencia de purga automática se declara como brecha de definición, no como política de retención aprobada.

## 7. Inventario de credenciales e integraciones

| Referencia de configuración | Servicio dueño / receptor | Uso y control |
| --- | --- | --- |
| `ORACLE_SYSTEM_PASSWORD` | contenedor Oracle | Inicio de BD; no hay publicación de `1521` al host. |
| `AUTH_DB_PASSWORD`, `CLIENTS_DB_PASSWORD`, `INVENTORY_DB_PASSWORD`, `ORDERS_DB_PASSWORD`, `PAYMENTS_DB_PASSWORD` | servicio/schema correspondiente | Usuarios `*_SVC` con schemas aislados; nunca embebidos en frontend. |
| `JWT_SECRET` | Auth | Firma de access/refresh; sólo Auth. |
| `INTERNAL_TOKEN_AUTH`, `INTERNAL_TOKEN_CLIENTS`, `INTERNAL_TOKEN_INVENTORY`, `INTERNAL_TOKEN_ORDERS`, `INTERNAL_TOKEN_PAYMENTS`, `INTERNAL_TOKEN_GRAPHQL` | Gateway/servicios consumidores | Identidad de servicio por destino; `InternalSecurity` valida comparación segura. |
| `EMAIL_API_URL`, `EMAIL_API_KEY`, `EMAIL_PROVIDER_MODE` | Payments | `sandbox` por defecto; credenciales vacías en plantillas. `http` requiere proveedor acordado. |
| `SERVICE_*_URL`, `UPSTREAM_TIMEOUT_MS` | Gateway/Orders/GraphQL | DNS de red privada Compose y límite de espera; no son secretos. |
| `CORS_ORIGIN`, `RATE_LIMIT_AUTH_MAX`, `RATE_LIMIT_API_MAX` | Gateway | Origen explícito y cuotas por IP/ventana; ajustar por despliegue. |

Los valores de desarrollo proceden de entorno/Compose y `LOCAL/` queda ignorada por Git. Antes de producción, sustituir defaults de demostración por un secret manager y rotación coordinada; no copiar `.env` ni la carpeta `LOCAL/` al repositorio.

## 8. Ejecución y lectura de métricas

La verificación completa se dispara con push o PR en `Entrega-2` mediante [`.github/workflows/ci.yml`](../.github/workflows/ci.yml). Acciones: `npm ci`, build .NET 10, navegador Chromium, regresión del prototipo, Oracle Free/servicios en Compose, chequeo de puertos, reset de base, API+seguridad, UI admin/tótem/caja, y carga. GitHub Actions adjunta reportes y capturas durante 30 días.

El reporte de carga contiene para cada escenario duración real, usuarios configurados, pausas, número de solicitudes, solicitudes/s, latencia p50/p95/p99/máxima, conteo por status y solicitudes fallidas. La sección `dockerResources` informa muestras y máximos CPU/memoria MiB por contenedor. Si las muestras faltan o hay respuesta no-2xx/GraphQL parcial, el runbook falla. Comparar resultados entre commits sólo con runners y condiciones equivalentes; no transformar una corrida de CI en SLA de usuarios finales.
