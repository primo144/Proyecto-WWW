# Integración continua

`.github/workflows/ci.yml` se ejecuta en cada push, pull request y ejecución manual. No requiere secretos de GitHub.

## Comprobaciones

- **Quality and prototype:** instala dependencias, valida y genera los clientes Prisma, ejecuta TypeScript y builds, instala Chromium y corre el prototipo de Entrega 1 en cuatro viewports. Publica las capturas y el reporte como artefacto por 14 días.
- **E2E, security, load and resilience:** levanta el stack Docker con datos ficticios; espera al gateway; ejecuta el ciclo que repite E2E y seguridad, mide la carga y detiene `payments` para comprobar degradación resiliente. Sube los reportes sanitizados como artefacto y apaga el stack al finalizar.

La prueba de resiliencia corre contra una caída real del servicio. Los escenarios y la carga usan solamente credenciales y datos ficticios del `.env.example`.

## Proteger la rama principal

En GitHub, configura `Quality and prototype` y `E2E, security, load and resilience` como checks requeridos en la regla de protección de la rama principal. El workflow los ejecuta; GitHub no aplica la regla hasta que se configure en **Settings → Rules → Rulesets** o en la protección de ramas.

## Ejecución local

```sh
npm ci
npm run prisma:validate
npm run prisma:generate
npm run typecheck
npm run build
npx playwright-core install --with-deps chromium
npm run test:prototype

cp .env.example .env
docker compose up --build -d
RESET_VIA_DOCKER=1 DOCKER_RESILIENCE=1 npm run test:cycle
docker compose down --volumes --remove-orphans
```

El ciclo de integración modifica y recrea los datos locales de Docker al ejecutar `reset-db`; úsalo en el entorno de desarrollo o CI destinado a pruebas.
