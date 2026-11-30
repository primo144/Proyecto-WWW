# Anexo de trazabilidad — Unidad 2

Este anexo complementa el [informe de arquitectura](INFORME_UNIDAD_2_BACKEND.md) de la versión acumulativa Entrega 3. Los contratos y ejemplos son ficticios; Gateway es la única API backend pública y los servicios de dominio operan en la red privada de Compose.

## Decisiones, entorno y límites

| Tema | Decisión y comprobación | Límite explícito |
| --- | --- | --- |
| Sistemas | `auth`, `clients`, `inventory`, `orders`, `payments` conservan Oracle schemas separados; Orders solicita cotización a Inventory y liquidación a Payments. | Contenedores usan una imagen .NET común con procesos y credenciales de esquema diferenciados. |
| Identidad del funcionario | Clients genera el ID de funcionario y lo entrega únicamente al endpoint interno de Auth; el ID es también el sujeto de sesión. El alta pública aislada de Auth no está publicada. | El smoke test prueba login, ficha propia, GraphQL y emisión del funcionario recién creado (P11/P28). |
| Datos y carga | 2.000 vales/día es una proyección del caso, no una medición. | Se ejecutan perfiles sintéticos locales; no dimensionan producción. |
| Credenciales | `.env` local ignorado por Git; tokens internos separados por destino y credenciales Oracle por schema. Nunca se sirven al navegador. | No se ha configurado un proveedor corporativo de secretos, TLS externo, HA ni rotación automatizada. |
| Email | Procedimiento PL/SQL y adaptador `sandbox`; queda configurable el contrato HTTP de proveedor. | La entrega SMTP/API externa no se comprobó por falta de cuenta de proveedor. |
| Condicionales | ADR-001 mantiene no aplicables big data y gRPC: CRUD/vales discretos y aviso semanal no requieren streaming. | Reevaluar si el volumen, la analítica o la latencia cambian. |
| Retención | Vales, canjes, cierres y auditoría conservan historial operativo; sesiones expiran y se revocan. | Política institucional, borrado/purga programada y base legal no fueron provistos. |

## Catálogo de servicios externos (resumen)

Todo JSON usa `Content-Type: application/json`; importes son enteros CLP y las respuestas propaguen `X-Correlation-ID`. El servidor es autoridad de estado, tarifa, propiedad y cálculo.

| Servicio / pantalla | Contrato externo | Rol y regla principal |
| --- | --- | --- |
| P01 catálogo | `GET /api/v1/public/products?available=true`; `GET /api/v1/public/branches` | Anónimo; únicamente campos públicos del catálogo/sucursales. |
| P01 sesión | `POST /api/v1/auth/login`, `/refresh`, `/logout` | Login/refresh requieren credencial válida; refresh rota; logout revoca. |
| P02 ficha y turno | `GET /api/v1/clients/employees/me`; `PUT /api/v1/clients/employees/{id}/shift` | Usuario sólo consulta su ficha; cambio de turno sólo Admin. |
| P04 personal y perfiles | `GET/POST/PUT /api/v1/clients/employees`, `/profiles` | Gestión sólo Admin; alta crea ficha y cuenta Auth ligadas con el mismo ID. |
| P02 menú/tarifas | `GET/POST/PUT /api/v1/inventory/services`, `/valuations` | Usuario autenticado consulta; Admin gestiona. |
| P01/P03 productos | `GET/POST/PUT /api/v1/inventory/products` | Consulta autenticada; Admin modifica. Inventory cotiza por IDs, no por precios del browser. |
| P02 vales | `GET /api/v1/orders/vouchers/my`; `POST /api/v1/orders/vouchers/issue` | Funcionario sólo su ficha, servicio en turno/ventana, tarifa de perfil, cupo/idempotencia. |
| P02/CU7 adicionales | `POST /api/v1/orders/vouchers/additional`; `POST /api/v1/orders/vouchers/{id}/print` | Admin emite; impresión por titular o Admin; el historial no se borra. |
| P03/CU5 venta | `POST /api/v1/orders/vouchers/{numero}/redeem` | Cajero; sólo `IMPRESO`; servidor cotiza, cubre el vale, registra saldo/diferencia y una transacción idempotente. |
| P04/CU6 auditoría | `GET /api/v1/orders/reports/audit`, `GET /api/v1/payments/reconciliation`, `POST .../close` | Admin. |
| P02/P04 avisos | `GET /api/v1/payments/notifications/weekly`, `POST .../run` | Usuario ve avisos propios; Admin dispara y ve el proceso global. |
| P02/P04 agregado | `POST /api/v1/graphql` (`miResumenComensal`, `detalleVale`, `panelAuditoria`, `catalogoCasino`) | Sesión autenticada; resolver vuelve a validar propiedad/rol. No se publica el endpoint interno de GraphQL. |

El [código de Gateway](../backend/Libros.Api/GatewayModule.cs) contiene la allowlist. El Gateway comprueba la sesión contra Auth, descarta `x-user-*` externos y reconstituye el contexto. Un prefijo autorizado no concede por sí solo todos los verbos: Clients, Inventory, Orders y Payments autorizan cada operación. `POST /api/v1/payments/transactions/settle` y `/internal/*` responden `404` desde la frontera pública.

## Mapa de integración y clases de dominio

```mermaid
flowchart LR
  Browser --> Nginx --> Gateway
  Gateway --> Auth
  Gateway --> Clients
  Gateway --> Inventory
  Gateway --> Orders
  Gateway --> Payments
  Gateway --> GraphQL
  Orders --> Clients
  Orders --> Inventory
  Orders --> Payments
  GraphQL --> Clients
  GraphQL --> Inventory
  GraphQL --> Orders
  GraphQL --> Payments
  Auth --> AUTH_SVC
  Clients --> CLIENTS_SVC
  Inventory --> INVENTORY_SVC
  Orders --> ORDERS_SVC
  Payments --> PAYMENTS_SVC
```

```mermaid
classDiagram
  Funcionario "*" --> "1" PerfilComensal
  Funcionario "1" --> "0..*" TurnoMensual
  Funcionario "1" --> "0..*" Vale
  ServicioAlimentacion "1" --> "0..*" VentanaServicio
  ServicioAlimentacion "1" --> "1..*" ValorizacionPerfil
  Vale "1" --> "0..1" Canje
  Canje "1" *-- "1..*" ItemCanje
  Canje "1" --> "1" TransaccionPago
```

Las cardinalidades corresponden al dominio: funcionario/perfil único, turno por período, servicio con ventanas/tarifas múltiples, un canje por vale y al menos un detalle por canje confirmado. Las constraints Oracle (incluida unicidad de canje e idempotencia de pago) refuerzan estas reglas.

## Clasificación de datos y permisos

| Datos | Clase / custodio | Acceso y protección |
| --- | --- | --- |
| Nombre, categoría, precio y disponibilidad de producto | Público / Inventory | Catálogo anónimo sólo expone campos permitidos. |
| Código, nombre, turno, perfil y sucursal | Personal interno / Clients | Titular y Admin según operación; no se publica la lista completa. |
| RUT y email | Personal restringido / Clients | Titular/Admin; email sólo en flujo de avisos; excluir de logs/evidencia. |
| Password/hash, refresh y tokens | Credenciales / Auth | PBKDF2-HMAC-SHA256 con salt; hash refresh, access 15 min, refresh 7 días, revocación persistida. |
| Vale, consumo, transacción y cierre | Financiero-operativo / Orders/Payments | Titular, cajero y Admin por función; precio y total autoritativos del backend. |
| Secreto de proveedor y tokens servicio | Secretos de integración | Variables locales por servicio/destino; no están en browser ni reportes. |

Los intentos anónimos, IDOR, rol, cabeceras de identidad falsas, settlement público y escritura de Inventory por cajero se comprueban en P02–P06 y P22–P29 del smoke. Los resolvers GraphQL autorizan campos/recursos y limitan profundidad 4, 40 alias y complejidad aproximada 500; P08/P09 comprueban rechazos.

## Modelo de secretos y credenciales

| Referencia | Consumidor | Restricción |
| --- | --- | --- |
| `ORACLE_SYSTEM_PASSWORD` | Oracle/Reset | Sólo inicialización/reset; Oracle sin puerto host. |
| `*_DB_PASSWORD` | Servicio dueño del schema | Usuarios `*_SVC` diferentes y permisos de schema. |
| `JWT_SECRET` | Auth | Sólo firma/verificación de sesión. |
| `INTERNAL_TOKEN_{AUTH,CLIENTS,INVENTORY,ORDERS,PAYMENTS,GRAPHQL}` | Gateway/cliente de servicio correspondiente | Secretos distintos por destino, mínimo privilegio y validación constante-tiempo. |
| `EMAIL_API_URL`, `EMAIL_API_KEY` | Payments | Sandbox por defecto; externos sólo en modo HTTP configurado. |

En local, valores concretos se suministran en `.env`, excluido por Git; el anexo documenta las referencias sin valores. La implementación no incluye un vault administrado ni rotación automática coordinada: antes de producción se debe conectar un proveedor de secretos y documentar permisos, rotación y revocación.

## GraphQL, ADR y prueba reproducible

`miResumenComensal` agrega ficha/turno de Clients, menú/valores de Inventory, vales de Orders y avisos de Payments. `panelAuditoria` agrega Orders y rendición de Payments sólo para Admin. Los errores secundarios aparecen en `partialErrors`; el frontend no los presenta como datos completos.

**ADR-001:** no separar big-data ni gRPC para este alcance de transacciones discretas/aviso semanal. Se caracteriza el laboratorio con 10 usuarios/5 min y 25/1 min, alternando catálogo y GraphQL. La corrida [`load-report-2026-11-30T00-18-48-347Z.json`](evidencias/entrega-2/load-report-2026-11-30T00-18-48-347Z.json) produjo p95 de 82 ms y 45 ms respectivamente, 0 fallos y 30 muestras CPU/RAM por contenedor. No es capacidad/SLO de producción.

La ejecución consolidada de contrato, autorización, alta, turnos, emisión, canje, saldo a favor y PL/SQL es [`RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json`](evidencias/entrega-2/RUN_UNIT2_2026-11-30T00-18-36-378Z/summary.json) (32/32 aprobadas). El runbook [`run-entrega2-tests.ps1`](../tests/oracle/run-entrega2-tests.ps1) reconstruye Gateway, restablece Oracle y ejecuta smoke/API, UI admin, flujos de tótem/caja y carga. Datos ficticios y Docker local/headless; email externo, impresora física, WAN y concurrencia real permanecen fuera de esta evidencia.
