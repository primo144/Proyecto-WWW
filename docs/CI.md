# Integración continua (CI)

El archivo `.github/workflows/ci.yml` corre automáticamente en cada push o pull request usando solo variables de prueba (sin secretos reales en GitHub).

## Qué revisa

- **Quality and prototype:** instala dependencias, valida y genera los clientes Prisma, corre `typecheck` y `build`, instala Chromium y ejecuta el test del prototipo de Entrega 1 en los 4 viewports, guardando capturas y reporte por 14 días.
- **E2E, security, load and resilience:** levanta un stack Docker Compose aislado con datos ficticios, espera al gateway, ejecuta los ciclos de pruebas E2E, seguridad, carga y la caída de `payments`, sube los reportes y luego baja y borra ese stack de prueba.

## Cómo correr lo mismo en local

```sh
npm ci
npm run prisma:validate
npm run prisma:generate
npm run typecheck
npm run build
npx playwright-core install --with-deps chromium
npm run test:prototype

cp .env.example .env
COMPOSE_FILE=docker-compose.yml:docker-compose.ci.yml COMPOSE_PROJECT_NAME=libros-ci-local docker compose up --build -d
COMPOSE_FILE=docker-compose.yml:docker-compose.ci.yml COMPOSE_PROJECT_NAME=libros-ci-local RESET_VIA_DOCKER=1 DOCKER_RESILIENCE=1 npm run test:cycle
COMPOSE_FILE=docker-compose.yml:docker-compose.ci.yml COMPOSE_PROJECT_NAME=libros-ci-local docker compose down --volumes --remove-orphans
```

Usar `docker-compose.ci.yml` junto con `COMPOSE_PROJECT_NAME=libros-ci-local` evita choques de nombres con contenedores que ya tengas levantados.
