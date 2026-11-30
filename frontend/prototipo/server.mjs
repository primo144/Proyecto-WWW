import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { extname, resolve, sep } from 'node:path';
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const root = resolve(fileURLToPath(new URL('..', import.meta.url)));
const port = Number(process.env.PROTOTYPE_PORT || 8081);
const demoEmployees = new Map([
  ['EMP001', { rol: 'FUNCIONARIO', perfil: 'OBRERO', turno: 1 }],
  ['EMP002', { rol: 'FUNCIONARIO', perfil: 'ADMINISTRATIVO', turno: 2 }],
  ['EMP003', { rol: 'FUNCIONARIO', perfil: 'JEFE', turno: 3 }],
  ['SEC001', { rol: 'FUNCIONARIO', perfil: 'SECRETARIA_GERENCIA', turno: 1 }]
]);
const services = [
  { codigo: 'DESAYUNO', nombre: 'Desayuno', turnos: [1, 3], ventanasPorTurno: { 3: { inicio: '04:00', fin: '08:00' } }, inicio: '08:00', fin: '10:00', valoresClp: { OBRERO: 3500, ADMINISTRATIVO: 3800, JEFE: 4200, SECRETARIA_GERENCIA: 4200 }, disponibleAhora: true },
  { codigo: 'ALMUERZO', nombre: 'Almuerzo', turnos: [1], inicio: '11:30', fin: '14:30', valoresClp: { OBRERO: 6500, ADMINISTRATIVO: 7000, JEFE: 7500, SECRETARIA_GERENCIA: 7500 }, disponibleAhora: true },
  { codigo: 'ONCE', nombre: 'Once', turnos: [2], inicio: '16:00', fin: '18:00', valoresClp: { OBRERO: 4500, ADMINISTRATIVO: 4800, JEFE: 5200, SECRETARIA_GERENCIA: 5200 }, disponibleAhora: true },
  { codigo: 'CENA1', nombre: 'Cena 1', turnos: [2], inicio: '20:00', fin: '22:00', valoresClp: { OBRERO: 6500, ADMINISTRATIVO: 7000, JEFE: 7500, SECRETARIA_GERENCIA: 7500 }, disponibleAhora: false },
  { codigo: 'CENA2', nombre: 'Cena 2', turnos: [3], inicio: '00:00', fin: '02:00', valoresClp: { OBRERO: 6500, ADMINISTRATIVO: 7000, JEFE: 7500, SECRETARIA_GERENCIA: 7500 }, disponibleAhora: true }
];
const serviceOrderByShift = new Map([
  [1, ['DESAYUNO', 'ALMUERZO']],
  [2, ['ONCE', 'CENA1']],
  [3, ['CENA2', 'DESAYUNO']]
]);
const issued = new Map();
const simulatedFailures = new Set();

const mimeTypes = new Map([
  ['.css', 'text/css; charset=utf-8'], ['.html', 'text/html; charset=utf-8'],
  ['.js', 'text/javascript; charset=utf-8'], ['.mjs', 'text/javascript; charset=utf-8'],
  ['.json', 'application/json; charset=utf-8'], ['.svg', 'image/svg+xml']
]);

function json(res, status, body) {
  res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  res.end(JSON.stringify(body));
}

async function readJson(req) {
  let raw = '';
  for await (const chunk of req) {
    raw += chunk;
    if (raw.length > 16_384) throw Object.assign(new Error('Cuerpo demasiado grande'), { status: 413 });
  }
  try { return raw ? JSON.parse(raw) : {}; }
  catch { throw Object.assign(new Error('JSON inválido'), { status: 400 }); }
}

const server = createServer((req, res) => {
  void handleRequest(req, res).catch((error) => {
    if (res.headersSent) {
      res.destroy();
      return;
    }
    const status = Number(error?.status) || 500;
    const code = status === 413 ? 'BODY_TOO_LARGE' : status === 400 ? 'INVALID_JSON' : 'INTERNAL_ERROR';
    const message = status < 500 ? error.message : 'Error interno de la API de demostración.';
    json(res, status, { error: { code, message } });
  });
});

async function handleRequest(req, res) {
  const correlationId = req.headers['x-correlation-id']?.toString() || `demo-${randomUUID()}`;
  res.setHeader('x-correlation-id', correlationId);
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);

  if (url.pathname.startsWith('/api/demo/')) {
    await new Promise((resolveDelay) => setTimeout(resolveDelay, 240));
    if (url.pathname === '/api/demo/health' && req.method === 'GET') {
      return json(res, 200, { status: 'ok', mode: 'in-memory-demo', correlationId });
    }
    if (url.pathname === '/api/demo/session' && req.method === 'POST') {
      const body = await readJson(req);
      const codigo = String(body.codigoFuncionario || '').trim().toUpperCase();
      const demoEmployee = demoEmployees.get(codigo);
      if (!demoEmployee) return json(res, 401, { error: { code: 'FUNCIONARIO_NO_RECONOCIDO', message: 'Usa una cuenta de demostración válida: EMP001, EMP002, EMP003 o SEC001.' }, correlationId });
      return json(res, 200, { user: { codigoFuncionario: codigo, ...demoEmployee }, correlationId });
    }
    if (url.pathname === '/api/demo/services' && req.method === 'GET') {
      const scenario = url.searchParams.get('scenario') || 'success';
      const codigo = String(url.searchParams.get('codigoFuncionario') || '').trim().toUpperCase();
      const demoEmployee = demoEmployees.get(codigo);
      if (!demoEmployee) return json(res, 401, { error: { code: 'FUNCIONARIO_NO_RECONOCIDO', message: 'Identifícate antes de consultar los servicios.' }, correlationId });
      if (scenario === 'error' && !simulatedFailures.has(codigo)) {
        simulatedFailures.add(codigo);
        return json(res, 503, { error: { code: 'SERVICIO_TEMPORALMENTE_NO_DISPONIBLE', message: 'No pudimos consultar los servicios. Intenta nuevamente.' }, correlationId });
      }
      const personalizedServices = serviceOrderByShift.get(demoEmployee.turno)
        .map((serviceCode) => services.find((service) => service.codigo === serviceCode))
        .filter(Boolean)
        .map((service) => {
          const { valoresClp, ventanasPorTurno = {}, turnos, ...publicService } = service;
          const window = ventanasPorTurno[demoEmployee.turno] || service;
          return { ...publicService, inicio: window.inicio, fin: window.fin, valorClp: valoresClp[demoEmployee.perfil] };
        });
      return json(res, 200, { services: scenario === 'empty' ? [] : personalizedServices, correlationId });
    }
    if (url.pathname === '/api/demo/vouchers' && req.method === 'POST') {
      const body = await readJson(req);
      const codigo = String(body.codigoFuncionario || '').trim().toUpperCase();
      const service = services.find((item) => item.codigo === body.servicioCodigo);
      const employee = demoEmployees.get(codigo);
      if (!employee) return json(res, 401, { error: { code: 'FUNCIONARIO_NO_RECONOCIDO', message: 'Identifícate antes de emitir un vale.' }, correlationId });
      if (!service) return json(res, 422, { error: { code: 'SERVICIO_INVALIDO', message: 'El servicio seleccionado no existe.' }, correlationId });
      if (!service.turnos.includes(employee.turno)) return json(res, 422, { error: { code: 'SERVICIO_FUERA_DE_TURNO', message: 'Este servicio no corresponde al turno de demostración.' }, correlationId });
      if (!service.disponibleAhora) return json(res, 422, { error: { code: 'SERVICIO_FUERA_DE_HORARIO', message: 'Este servicio todavía está fuera de su ventana de emisión.' }, correlationId });
      if ([...issued.values()].some((voucher) => voucher.codigoFuncionario === codigo && voucher.servicioCodigo === service.codigo)) {
        return json(res, 409, { error: { code: 'VALE_DUPLICADO', message: 'Ya emitiste un vale de este servicio en esta demostración.' }, correlationId });
      }
      const now = new Date();
      const voucher = {
        id: randomUUID(),
        numeroVale: `DEMO-${now.toISOString().slice(0, 10).replaceAll('-', '')}-${randomUUID().slice(0, 6).toUpperCase()}`,
        codigoFuncionario: codigo,
        servicioCodigo: service.codigo,
        servicioNombre: service.nombre,
        valorClp: service.valoresClp[employee.perfil],
        horario: `${service.ventanasPorTurno?.[employee.turno]?.inicio || service.inicio}–${service.ventanasPorTurno?.[employee.turno]?.fin || service.fin}`,
        emitidoEn: now.toISOString(),
        estado: 'IMPRESO',
        entorno: 'DEMO_VOLATIL'
      };
      issued.set(voucher.id, voucher);
      return json(res, 201, { voucher, correlationId });
    }
    return json(res, 404, { error: { code: 'NOT_FOUND', message: 'Ruta de demostración no encontrada.' }, correlationId });
  }

  const requested = url.pathname === '/' ? '/prototipo-eval1.html' : decodeURIComponent(url.pathname);
  const file = resolve(root, `.${requested}`);
  if (!file.startsWith(root + sep) && file !== root) return json(res, 403, { error: 'Forbidden' });
  try {
    const contents = await readFile(file);
    res.writeHead(200, { 'content-type': mimeTypes.get(extname(file)) || 'application/octet-stream', 'cache-control': 'no-store' });
    res.end(contents);
  } catch {
    json(res, 404, { error: 'Not found' });
  }
}

server.listen(port, '127.0.0.1', () => {
  console.log(`Prototipo Evaluación 1 en http://localhost:${port}/prototipo-eval1.html`);
  console.log('API simulada en memoria; sus registros se borran al detener este proceso.');
});

function stop() { server.close(() => process.exit(0)); }
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
