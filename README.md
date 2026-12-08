# Entrega 2 · Backend seguro con Oracle y .NET

## Integrantes

- Cristobal Barahona — ROL USM `202373545-0`
- Renato Roggia — ROL USM `202204594-9`
- Isidora Villegas — ROL USM `202203026-7`
- Rodrigo Ramirez — ROL USM `202273526-0`

Esta rama es la entrega independiente de la Unidad 2. Conserva una versión del prototipo responsivo y su API simulada, e integra los flujos del Caso 18 con un backend en **ASP.NET Core 10** y **Oracle Database Free**. El Compose predeterminado inicia esta arquitectura .NET/Oracle.

- [Cómo entregar la Unidad 2](docs/ENTREGAR.md)
- [Informe y anexo en PDF — Unidad 2](Informe-Entrega-2.pdf)
- [Informe de arquitectura — Unidad 2](docs/INFORME_UNIDAD_2_BACKEND.md)
- [Contratos, permisos, UML y trazabilidad — Unidad 2](docs/ENTREGA_2_TRAZABILIDAD.md)
- [Evidencias de la Unidad 2](docs/evidencias/entrega-2/README.md)
- [Manual de usuario](docs/MANUAL_USUARIO.md)
- [Informe y evidencias de la Entrega 1](docs/ENTREGA_1_FRONTEND.md)
- [Enunciado del Caso 18 y pautas](docs/enunciados/)
- [Evidencias del frontend](docs/evidencias/entrega-1/README.md)

Para evaluar el prototipo frontend original, usar la rama [`Entrega-1`](https://github.com/primo144/Proyecto-WWW/tree/Entrega-1). Para la integración y validación final, usar [`Entrega-3`](https://github.com/primo144/Proyecto-WWW/tree/Entrega-3).

## Arquitectura activa

- Una imagen ASP.NET Core, ejecutada como procesos de servicio independientes: `auth-service`, `clients-service`, `inventory-service`, `orders-service`, `payments-service`, `graphql-gateway` y `gateway`.
- Oracle Free con propietarios y credenciales de esquema separados (`AUTH_SVC`, `CLIENTS_SVC`, `INVENTORY_SVC`, `ORDERS_SVC`, `PAYMENTS_SVC`); el gateway es el único backend publicado.
- Frontend SPA existente y el prototipo de la Entrega 1 en Nginx.
- API Gateway con allowlist de rutas, JWT/session verification, limpieza de cabeceras internas, límites de solicitudes, propagación `X-Correlation-ID` y respuestas de error controladas.
- GraphQL privado con agregaciones `miResumenComensal`, `detalleVale`, `panelAuditoria` y `catalogoCasino`; controla el acceso, profundidad y consultas excesivas.
- Contraseñas con PBKDF2-HMAC-SHA256, 210.000 iteraciones y sal individual; acceso JWT de 15 minutos, refresh de 7 días y sesiones revocables.

## Inicio

Requisitos: Docker Desktop/Compose v2, .NET SDK 10 y Node.js 20+ para las suites locales.

1. Copia la plantilla: `Copy-Item .env.example .env`.
2. Para el laboratorio local, reemplaza `JWT_SECRET` y cada `INTERNAL_TOKEN_*` por un valor aleatorio distinto (32+ caracteres). Conserva las contraseñas Oracle de la plantilla para que coincidan con `db/oracle/01-create-users.sql` en la inicialización.
3. Construye y levanta el stack:

   ```powershell
   docker compose up --build -d
   docker compose ps
   Invoke-RestMethod http://localhost:8080/health
   ```

4. Abre `http://localhost:3000`. La API pública está en `http://localhost:8080`; Oracle y los microservicios no publican puertos en el host.

Oracle ejecuta `db/oracle/01-create-users.sql` en el primer inicio. El servicio `db-seed` carga las cuentas y los datos ficticios de forma idempotente. El reset determinista es:

```powershell
docker compose --profile tools run --rm db-reset
```

`docker compose down` detiene el stack conservando el volumen Oracle; `docker compose down -v` lo elimina para recrear la base desde cero.

## Cuentas ficticias

Contraseña inicial **solo para la base local de pruebas**: `Libros2026!`.

| Código | Rol | Perfil / uso |
| --- | --- | --- |
| `EMP001` | Funcionario | Obrero, turno 1 |
| `EMP002` | Funcionario | Administrativo, turno 2 |
| `EMP003` | Funcionario | Jefe, turno 3, Sucursal Norte |
| `SEC001` | Funcionario | Secretaria de Gerencia, multi-vale |
| `CAJ001`, `CAJ002` | Cajero | Caja Central / Norte |
| `ADM001` | Administrador | Administración, pruebas de auditoría |

Los registros usan correos y RUT ficticios. No uses personas reales ni la contraseña de demostración en un entorno externo.

## Pruebas

La Entrega 1 mantiene su suite de navegador y capturas de los cuatro viewports:

```powershell
npm ci
npm run test:prototype
```

Para validar Oracle y los recorridos backend desde un estado limpio, ejecuta:

```powershell
.\tests\oracle\run-entrega2-tests.ps1
```

El runbook restablece Oracle, inicia temporalmente `orders-service` y `graphql-gateway` con un reloj simulado a las 21:00 de Santiago (para que el ensayo repetible emita `CENA1` del turno 2), ejecuta pruebas API/seguridad, gestión administrativa y recorridos browser de tótem/caja, y termina con una carga de 10 usuarios por 5 minutos y una ráfaga de 25 por 1 minuto. Genera informes sanitizados en `docs/evidencias/entrega-2/`.

Las métricas de carga reportan RPS, p50/p95/p99 y máximos de CPU/memoria por contenedor; son una caracterización sintética de CI, no un SLA productivo. Los supuestos y límites están documentados en [`docs/ENTREGA_2_TRAZABILIDAD.md`](docs/ENTREGA_2_TRAZABILIDAD.md). GitHub Actions corre el mismo flujo en `Entrega-2` y adjunta los resultados/capturas como artefacto. Las capturas de navegador son emuladas, no pruebas en hardware físico.

La [validación local de entrega](docs/evidencias/entrega-2/RUN_UNIT2_2026-12-08T17-36-29-594Z/summary.json) registró **34 aprobadas y 0 fallidas**, incluido el cierre mensual (`P33`). El [índice de evidencias](docs/evidencias/entrega-2/README.md) separa esta prueba de API de las corridas de navegador y carga en GitHub Actions.

## Entrega 1 conservada

El prototipo UI/diseño equivalente local se puede ejecutar independientemente:

```powershell
npm run prototype
```

Abre `http://localhost:8081/prototipo-eval1.html`. Emplea servicios HTTP simulados en memoria y se reinicia al cerrar Node; no requiere Oracle ni emite vales de negocio.
