# Informe de arquitectura y backend · Unidad 2

**Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)  
**Integrantes:** Cristobal Barahona (202373545-0), Renato Roggia, Isidora Villegas, Rodrigo Ramirez  
**Stack usado:** .NET 10 (C#, ASP.NET Core), Oracle Database Free 23.26.4, Hot Chocolate GraphQL y Docker Compose.

Este informe resume cómo diseñamos y armamos el backend seguro en `Entrega-2` con Oracle y .NET (siguiendo los requisitos no funcionales del Caso 18). El detalle completo de contratos JSON, permisos por ruta, UML del Gateway, secuencia de canje y supuestos está en [`ENTREGA_2_TRAZABILIDAD.md`](ENTREGA_2_TRAZABILIDAD.md). Las evidencias de ejecución están en [`evidencias/entrega-2/`](evidencias/entrega-2/).

> En `main` y `Entrega-1` quedó el prototipo previo en Node.js/PostgreSQL; para la Entrega 2 pasamos todo a .NET y Oracle para cumplir con el stack del caso.

## Módulo 1 — Servicios derivados del frontend

Todos los endpoints externos salen por el Gateway bajo `/api/v1` para que el navegador nunca llame directo a los microservicios internos. El backend valida los datos de entrada, calcula los precios y controla los horarios, permisos y estados.

| ID | Pantalla / uso | Endpoint principal | Qué recibe / devuelve | Regla clave |
| --- | --- | --- | --- | --- |
| S01 | P01 catálogo público | `GET /api/v1/public/products?available=true` | `200 { products: [...] }` | Anónimo; solo datos del catálogo |
| S02 | P01 / P02 sucursales | `GET /api/v1/public/branches` | `200 { branches: [...] }` | Anónimo; sucursales y casinos activos |
| S03–S05 | P01 sesión | `POST /api/v1/auth/login`, `/refresh`, `/logout` | Entrega access + refresh token; rota al refrescar y revoca al salir | Clave verificada en servidor con PBKDF2 |
| S08–S15 | P02 / P04 funcionarios y perfiles | `GET /api/v1/clients/employees/me`, `GET/POST /employees`, `PUT /employees/{id}/shift`, `GET/POST/PUT /profiles` | Ficha propia, alta de empleados, turnos y perfiles | Empleado solo ve su ficha; Admin gestiona todo |
| S16–S23 | P02 / P03 / P04 inventario | `GET/POST/PUT /api/v1/inventory/services`, `/valuations`, `/products` | Servicios, ventanas, tarifas y productos | Autenticados leen; solo Admin crea o edita |
| S24–S31 | P02 / P04 vales | `GET /orders/vouchers/my`, listados, adicionales, imprimir y anular | Consulta y cambios de estado del vale | Respeta dueño del vale, turno y horario |
| S28 | P02 emisión en tótem | `POST /api/v1/orders/vouchers/issue` | Recibe código de servicio y sucursal; `201 { voucher, elapsedMs }` | Solo Funcionario; valida turno, horario y cupo |
| S32 | P03 canje en caja | `POST /api/v1/orders/vouchers/{numero}/redeem` | Casino, lista de `{ productoId, cantidad }` y medio de pago | Solo Cajero; `orders` cotiza en `inventory` y liquida en `payments` |
| S33–S38 | P03 / P04 auditoría y pagos | `GET /orders/reports/audit`, `/payments/transactions`, `/reconciliation`; `POST /reconciliation/close`, `/notifications/weekly/run`; `GET /notifications/weekly` | Reportes, cierres y avisos semanales | Auditoría y cierre solo Admin; Cajero ve sus propios canjes |
| S39 | P02 / P04 consultas combinadas | `POST /api/v1/graphql` | `miResumenComensal`, `detalleVale`, `panelAuditoria`, `catalogoCasino` | Sesión verificada, control por rol y límites de consulta |

## Módulo 2 — Clases del dominio y cardinalidades

```mermaid
classDiagram
  class Funcionario { id; codigo; nombre; rol; perfil }
  class PerfilComensal { id; codigo; permiteMultiVale; maxValesPorHorario }
  class TurnoMensual { id; anio; mes; numeroTurno; sucursal }
  class ServicioAlimentacion { id; codigo; nombre; activo }
  class VentanaServicio { turno; horaInicio; horaFin }
  class ValorizacionPerfil { perfilCodigo; valorClp; vigente }
  class Vale { id; numeroVale; estado; valorClp; fechaVigencia }
  class Canje { id; casino; totalConsumo; diferencia; saldoFavor }
  class CanjeItem { producto; cantidad; precioUnitario; subtotal }
  class TransaccionPago { id; idempotencyKey; estado; montoCubierto }
  Funcionario "*" --> "1" PerfilComensal : pertenece
  Funcionario "1" --> "0..*" TurnoMensual : recibe por mes
  Funcionario "1" --> "0..*" Vale : puede emitir
  ServicioAlimentacion "1" --> "0..*" VentanaServicio : habilita
  ServicioAlimentacion "1" --> "1..*" ValorizacionPerfil : valor por perfil
  Vale "1" --> "0..1" Canje : canjeable una vez
  Canje "1" *-- "1..*" CanjeItem : detalle
  Canje "1" --> "1" TransaccionPago : liquidación idempotente
```

Las reglas están reforzadas en Oracle (`db/oracle/01-create-users.sql`): `REDEMPTIONS.VOUCHER_ID` es único para evitar canjes dobles, y `VOUCHERS.IDEMPOTENCY_KEY` evita duplicar emisiones en el mismo horario. Los vales de visita dejan `EMPLOYEE_ID` nulo y guardan el nombre del visitante.

## Módulo 3 — Subsistemas e integraciones

| Servicio | Esquema Oracle | De qué se encarga | Con quién habla |
| --- | --- | --- | --- |
| `auth-service` | `AUTH_SVC` | Login, hash de contraseñas, JWT, sesiones y revocación | Oracle |
| `clients-service` | `CLIENTS_SVC` | Sucursales, casinos, perfiles, fichas de funcionarios y turnos | Oracle y `auth-service` (al crear un funcionario nuevo) |
| `inventory-service` | `INVENTORY_SVC` | Servicios de alimentación, horarios, tarifas por perfil y productos del casino | Oracle |
| `orders-service` | `ORDERS_SVC` | Emisión, impresión, anulación, canje de vales y reporte de auditoría | Oracle, `clients`, `inventory`, `payments` |
| `payments-service` | `PAYMENTS_SVC` | Pagos con llave de idempotencia, rendición por casino y procedimiento semanal de avisos | Oracle (con permisos `SELECT` puntuales a clientes/vales) y adaptador de correo |
| `graphql-gateway` | Sin tablas | Junta datos de varios servicios para el tótem y panel admin | `clients`, `inventory`, `orders`, `payments` |
| `gateway` | Sin tablas | Puerta de entrada pública, valida JWT y reenvía rutas permitidas | `auth-service` y los demás servicios |

Todos salen de la misma imagen .NET (controlados por `SERVICE_KIND`), corriendo en contenedores separados con su propio usuario Oracle dentro de `private_net`. Solo Nginx (`3000`) y el Gateway (`8080`) publican puertos al host.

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
- **Cajero:** Caja Casino, consulta de vale por número y canje; solo ve sus propias transacciones.
- **Administrador:** perfiles, funcionarios, servicios, tarifas, productos, vales adicionales, anulación lógica y auditoría/rendiciones/avisos.
- **Gerencia, Contabilidad y Auditoría interna:** interesados sin cuenta operativa; reciben los reportes exportados por el Administrador.

El Gateway borra cualquier cabecera `x-user-id`, `x-user-code`, `x-user-role` o `x-internal-service-token` enviada desde el navegador, valida el token con `auth-service` y reconstruye el contexto. Cada microservicio igual vuelve a validar el rol y la propiedad del registro.

## Módulo 5 — API Gateway y fronteras de confianza

Usamos **un API Gateway público** (`:8080`) y **un GraphQL Gateway privado** (`:4006`). Las políticas de rutas anónimas, autenticadas y administrativas se concentran en `backend/Libros.Api/GatewayModule.cs`.

El Gateway solo deja pasar rutas de la lista permitida; cualquier ruta desconocida o interna (`/internal/*`, `/payments/transactions/settle`) responde `404 ROUTE_NOT_FOUND`. Además aplica rate limiting, timeouts de 4 segundos, `X-Correlation-ID` y respuestas de error limpias sin stack traces.

## Módulo 6 — Secretos e integración

En el repositorio solo guardamos los nombres de las variables (los valores reales van en `.env`, ignorado por Git):

| Variable | Quién la usa | Para qué sirve |
| --- | --- | --- |
| `ORACLE_SYSTEM_PASSWORD` | Contenedor Oracle / reset | Password de administración de Oracle |
| `*_DB_PASSWORD` | Cada servicio | Clave del esquema propio (`AUTH_SVC`, `CLIENTS_SVC`, etc.) |
| `JWT_SECRET` | `auth-service` | Firma y verificación de access/refresh tokens |
| `INTERNAL_TOKEN_*` | Gateway / clientes internos | Un token distinto por cada servicio dentro de `private_net` |
| `EMAIL_API_URL`, `EMAIL_API_KEY` | `payments-service` | Credenciales del proveedor de correo si se usa modo `http` (en pruebas va en `sandbox`) |

## Módulo 7 — Datos personales y seguridad en el cliente

- **El navegador no guarda ningún secreto ni token interno.** La SPA guarda solo en `sessionStorage` el `accessToken` y `refreshToken` de la sesión actual.
- **Datos personales (`RUT`, correo):** viven en `CLIENTS_SVC`; solo los ve el dueño de la ficha o un Administrador.
- **Contraseñas:** se guardan con PBKDF2-HMAC-SHA256 (210.000 iteraciones y sal de 16 bytes) y nunca se devuelven.
- **Sesiones:** access token de 15 minutos y refresh de 7 días (con hash SHA-256 en Oracle), rotado en cada refresh y revocable al cerrar sesión.
- **Precios y montos:** `UnmappedMemberHandling.Disallow` rechaza con `400` cualquier campo extra que un cliente intente mandar (por ejemplo, un precio manipulado en el canje).

## Módulo 8 — Microservicios privados y GraphQL

El `graphql-gateway` arma las respuestas llamando por HTTP interno a los microservicios (sin tocar Oracle directo):
- `miResumenComensal`, `detalleVale`, `panelAuditoria` y `catalogoCasino`.
- Si falla un subsistema secundario como `payments`, GraphQL devuelve igual lo demás y avisa en `partialErrors`.
- Limita las consultas a profundidad máxima 4, hasta 40 alias y complejidad aproximada 500.

## Módulo 9 — Por qué no usamos Big Data ni gRPC (ADR-001)

**Decisión (ADR-001):** para este caso no implementamos Big Data aparte ni comunicación gRPC.

- El Caso 18 proyecta ~2.000 vales diarios tras duplicar la dotación (transacciones puntuales y un reporte semanal). No hay streaming continuo de eventos que justifique gRPC o herramientas OLAP.
- Oracle indexado + el procedimiento almacenado semanal `SP_GENERAR_AVISOS_SEMANALES` (pedido en RNF4) + HTTP JSON y GraphQL cubren el caso sin sobrecomplicar la arquitectura.
- En nuestra prueba de carga [`load-report-2026-11-29T22-21-53-482Z.json`](evidencias/entrega-2/load-report-2026-11-29T22-21-53-482Z.json):
  - **10 usuarios por 5 min (600 requests, 2 req/s):** p95 de **41 ms**, 0 fallos.
  - **25 usuarios por 1 min (500 requests, 8,31 req/s):** p95 de **41 ms**, 0 fallos.

## Módulo 10 — Compilación, pruebas y limitaciones

- Compila con `dotnet build backend/LibrosBackend.slnx --no-restore` y valida Compose con `docker compose config --quiet`.
- `.\tests\oracle\run-entrega2-tests.ps1` ejecutó la corrida [`RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-29T22-21-40-434Z/summary.json) con **32/32 pruebas aprobadas** (contratos, seguridad, IDOR, GraphQL, alta ligada de empleado, turno 3, emisión, canje con diferencia y saldo a favor, y PL/SQL).
- También quedaron guardados los flujos en navegador [`ui-admin-report.json`](evidencias/entrega-2/ui-admin-report.json) y [`ui-workflows-report.json`](evidencias/entrega-2/ui-workflows-report.json).
- El manual de uso está en [`MANUAL_USUARIO.md`](MANUAL_USUARIO.md).

**Limitaciones del proyecto:**
1. El envío de correos semanales (`RF14`) funciona en `sandbox` (sin servidor SMTP externo conectado).
2. La autenticación usa código y contraseña (biometría/tarjetas quedan para después).
3. Todas las pruebas corrieron en Docker local con datos de prueba y navegadores headless; no probamos red WAN ni impresoras térmicas físicas.
4. Los microservicios comparten la misma imagen .NET controlada por `SERVICE_KIND`, aunque cada uno corre aislado con su usuario Oracle y su token interno.
