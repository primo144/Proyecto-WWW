# Informe de arquitectura y backend · Unidad 2

**Caso:** Caso 18 — Sistema de Emisión y Control de Vales de Alimentación (Libros Impresos S.A.)  
**Integrantes:** Cristobal Barahona (202373545-0), Renato Roggia, Isidora Villegas, Rodrigo Ramirez  
**Stack usado:** .NET 10 (C#, ASP.NET Core), Oracle Database Free 23.26.4, Hot Chocolate GraphQL y Docker Compose.

Este informe resume cómo diseñamos y armamos el backend seguro con Oracle y .NET (siguiendo los requisitos no funcionales del Caso 18). El detalle completo de contratos JSON, permisos por ruta, UML del Gateway, secuencia de canje y supuestos está en [`ENTREGA_2_TRAZABILIDAD.md`](ENTREGA_2_TRAZABILIDAD.md). Las evidencias guardadas están en [`evidencias/entrega-2/`](evidencias/entrega-2/).

> En `main` y `Entrega-1` quedó el primer prototipo que habíamos hecho en Node.js/PostgreSQL, pero a partir de la Entrega 2 pasamos todo el backend a .NET y Oracle para cumplir con el stack que pedía el caso.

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

Las reglas de negocio están reforzadas directo en Oracle (`db/oracle/01-create-users.sql`): por ejemplo, `REDEMPTIONS.VOUCHER_ID` es único para que un vale no se canjee dos veces, y `VOUCHERS.IDEMPOTENCY_KEY` evita duplicar emisiones en el mismo horario. Los vales de visita dejan `EMPLOYEE_ID` nulo y guardan el nombre del visitante.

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

Todos los procesos salen de la misma imagen .NET (controlados por `SERVICE_KIND`), pero corren en contenedores separados, cada uno con su propio usuario de Oracle y en la red privada `private_net`. Solo Nginx (`3000`) y el Gateway (`8080`) publican puertos hacia el host.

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

- **Visitante anónimo:** solo puede ver el catálogo público, las sucursales y hacer login/refresh.
- **Funcionario (y Secretaria multi-vale):** entra al Tótem, ve su ficha, sus vales y sus avisos, y puede emitir/imprimir sus vales según turno y perfil.
- **Cajero:** entra a Caja Casino, consulta el vale por número y registra el canje. Solo puede listar sus propias transacciones.
- **Administrador:** crea perfiles, funcionarios, servicios, tarifas, productos, vales adicionales, anula vales sin borrarlos y ve auditoría/rendiciones/avisos.
- **Gerencia, Contabilidad y Auditoría interna:** en el caso son interesados que reciben reportes, así que no tienen cuenta operativa directa para modificar cosas (usan los reportes que saca el Admin).

El Gateway borra cualquier cabecera `x-user-id`, `x-user-code`, `x-user-role` o `x-internal-service-token` que intente mandar el navegador, valida el token con `auth-service` y recién ahí arma las cabeceras internas. Igual cada microservicio vuelve a revisar el rol y que el recurso pertenezca al usuario.

## Módulo 5 — API Gateway y fronteras de confianza

Dejamos **un solo API Gateway público** (`:8080`) y **un solo GraphQL Gateway privado** (`:4006`). No tenía sentido poner varios gateways públicos porque la aplicación web es una sola y las políticas por ruta (anónimas, autenticadas y admin) se manejan más limpio en un solo lugar (`backend/Libros.Api/GatewayModule.cs`).

El Gateway solo deja pasar rutas de la lista permitida; cualquier ruta desconocida o interna (`/internal/*`, `/payments/transactions/settle`) responde `404 ROUTE_NOT_FOUND`. Además aplica límite de requests por IP, timeouts de 4 segundos, `X-Correlation-ID` y mensajes de error sin stack traces.

## Módulo 6 — Secretos e integración

En el repositorio solo documentamos los nombres de las variables (los valores locales van en `.env`, que está en `.gitignore`):

| Variable | Quién la usa | Para qué sirve |
| --- | --- | --- |
| `ORACLE_SYSTEM_PASSWORD` | Contenedor Oracle / reset | Password de administración de Oracle (el puerto `1521` no está expuesto) |
| `*_DB_PASSWORD` | Cada servicio | Clave del esquema propio (`AUTH_SVC`, `CLIENTS_SVC`, etc.) |
| `JWT_SECRET` | `auth-service` | Firma y verificación de access/refresh tokens |
| `INTERNAL_TOKEN_*` | Gateway / clientes internos | Un token distinto por cada servicio para autenticar llamadas dentro de `private_net` |
| `EMAIL_API_URL`, `EMAIL_API_KEY` | `payments-service` | Credenciales del proveedor de correo cuando se usa modo `http` (en pruebas va en `sandbox`) |

## Módulo 7 — Datos personales y seguridad en el cliente

- **En el navegador no guardamos ningún secreto compartido ni token interno.** La SPA solo guarda en `sessionStorage` el `accessToken` y `refreshToken` de la sesión del usuario.
- **Datos personales (`RUT`, correo):** viven en `CLIENTS_SVC`; solo los puede ver el dueño de la ficha o un Administrador.
- **Contraseñas:** nunca se guardan en texto plano ni se devuelven en respuestas. Se guardan con PBKDF2-HMAC-SHA256 (210.000 iteraciones y sal de 16 bytes).
- **Sesiones:** el access token dura 15 minutos y el refresh token 7 días (en Oracle se guarda su hash SHA-256). Al refrescar se rota, y al cerrar sesión se revoca en BD.
- **Precios y montos:** el backend tiene activado `UnmappedMemberHandling.Disallow`, así que si alguien manda campos extra como un precio falso en el canje, la API responde `400`.

## Módulo 8 — Microservicios privados y GraphQL

El `graphql-gateway` junta información sin tocar las bases de datos directamente (llama por HTTP interno a los microservicios):
- `miResumenComensal`: junta ficha/turno de `clients`, servicios y tarifas de `inventory`, vales de `orders` y avisos de `payments`.
- `detalleVale`: muestra un vale validando dueño o rol.
- `panelAuditoria`: junta auditoría de `orders` y rendición de `payments` (solo Admin).
- `catalogoCasino`: lista productos para usuarios autenticados.

Si falla un subsistema secundario como `payments`, GraphQL devuelve los demás datos normalmente y avisa el problema en `partialErrors` para que la interfaz no mienta diciendo que está todo completo. Para evitar abusos, bloqueamos consultas con profundidad mayor a 4, más de 40 alias o complejidad sobre 500.

## Módulo 9 — Por qué no usamos Big Data ni gRPC (ADR-001)

**Decisión (ADR-001):** para este caso no implementamos un subsistema de Big Data aparte ni comunicación interna con gRPC.

- El Caso 18 estima unos 1.000 trabajadores tras la expansión (alrededor de 2.000 vales al día). Son operaciones puntuales (emitir, canjear y sacar un resumen semanal), no un flujo continuo de eventos o streaming que justifique gRPC ni herramientas de Big Data.
- Con Oracle bien indexado, el procedimiento almacenado semanal `SP_GENERAR_AVISOS_SEMANALES` (que además pide el caso en RNF4) y HTTP JSON interno + GraphQL alcanza de sobra.
- Para respaldarlo con números, corrimos la prueba de carga [`load-report-2026-11-30T00-18-48-347Z.json`](evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json) alternando catálogo y GraphQL: con 10 usuarios por 5 minutos dio **p95 de 82 ms**, y en ráfaga de 25 usuarios por 1 minuto dio **p95 de 45 ms**, con **0 fallos** en ambos casos. Si más adelante el sistema creciera muchísimo o se agregaran lectores biométricos por streaming, ahí sí tendría sentido evaluarlo de nuevo.

## Módulo 10 — Compilación, pruebas y limitaciones

- La solución compila con `dotnet build backend/LibrosBackend.slnx --no-restore` y la configuración de Compose valida con `docker compose config --quiet`.
- El script `.\tests\oracle\run-entrega2-tests.ps1` dejó guardada la corrida [`RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json) con **32/32 pruebas aprobadas** (login, rotación/revocación, permisos, IDOR, límites GraphQL, alta de funcionario vinculada a Auth, turno 3, emisión, canje con saldo a favor y diferencia, procedimiento PL/SQL y auditoría).
- También quedaron guardadas las pruebas en navegador [`ui-admin-report.json`](evidencias/entrega-2/ui-admin-report.json) y [`ui-workflows-report.json`](evidencias/entrega-2/ui-workflows-report.json).
- El manual para el usuario final está en [`MANUAL_USUARIO.md`](MANUAL_USUARIO.md).

**Limitaciones del proyecto:**
1. El envío de correos semanales (`RF14`) funciona en modo `sandbox` (ejecuta el procedimiento Oracle y guarda el registro, pero no manda correos reales por SMTP porque no tenemos cuenta de proveedor externo).
2. No implementamos lectores de huella ni tarjetas (`RF10` lo deja como mejora futura; usamos código y contraseña).
3. Todas las pruebas corrieron en Docker local con datos de prueba y navegadores headless; no probamos red WAN entre sucursales reales ni impresoras térmicas físicas.
4. Por simplicidad de despliegue, los microservicios comparten el mismo binario .NET diferenciándose por `SERVICE_KIND`, aunque cada uno corre en su contenedor, con su usuario Oracle y su propio token interno.
