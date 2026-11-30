import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const execFileAsync = promisify(execFile);
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const baseUrl = process.env.GATEWAY_URL || 'http://localhost:8080';
const password = process.env.TEST_USER_PASSWORD || 'Libros2026!';
const evidenceDir = path.join(root, 'docs', 'evidencias', 'entrega-2');
const reportPath = path.join(evidenceDir, `load-report-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
const scenarios = [
  { name: 'proyección sostenida', users: 10, durationMs: 5 * 60_000, thinkMs: 5_000 },
  { name: 'ráfaga', users: 25, durationMs: 60_000, thinkMs: 3_000 }
];
const query = `query LoadSummary { miResumenComensal { funcionario { codigoFuncionario } serviciosDelTurno { codigo habilitadoAhora } partialErrors { subsystem code } } }`;

const delay = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function api(pathname, { token, method = 'GET', body } = {}) {
  const started = performance.now();
  const response = await fetch(`${baseUrl}${pathname}`, {
    method,
    headers: {
      Accept: 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(body === undefined ? {} : { 'Content-Type': 'application/json' })
    },
    body: body === undefined ? undefined : JSON.stringify(body)
  });
  const text = await response.text();
  let data;
  try { data = text ? JSON.parse(text) : null; }
  catch { data = { malformedJson: true }; }
  return { status: response.status, durationMs: performance.now() - started, data };
}

async function login() {
  const result = await api('/api/v1/auth/login', {
    method: 'POST',
    body: { codigoFuncionario: 'EMP001', password }
  });
  assert.equal(result.status, 200, `load-test login failed: HTTP ${result.status}`);
  assert.ok(result.data.accessToken, 'load-test login should return an access token');
  return result.data.accessToken;
}

async function dockerStats() {
  const { stdout: idsOutput } = await execFileAsync('docker', ['compose', 'ps', '-q'], { timeout: 8_000 });
  const ids = idsOutput.split('\n').filter(Boolean);
  if (!ids.length) throw new Error('No running Compose containers were found for resource sampling.');
  const { stdout } = await execFileAsync('docker', ['stats', '--no-stream', '--format', '{{json .}}', ...ids], { timeout: 8_000 });
  return stdout.split('\n').filter(Boolean).map((line) => JSON.parse(line));
}

function asMiB(text) {
  const match = String(text).match(/^([\d.]+)\s*(B|KiB|MiB|GiB|kB|MB|GB)/i);
  if (!match) return null;
  const value = Number(match[1]);
  const unit = match[2].toLowerCase();
  if (unit === 'gib' || unit === 'gb') return value * 1024;
  if (unit === 'kib' || unit === 'kb') return value / 1024;
  if (unit === 'b') return value / (1024 * 1024);
  return value;
}

async function sampleResources(stopSignal, output) {
  while (!stopSignal.stop) {
    try {
      for (const row of await dockerStats()) {
        const cpuPercent = Number.parseFloat(String(row.CPUPerc || '').replace('%', ''));
        const memoryMiB = asMiB(String(row.MemUsage || '').split('/')[0].trim());
        const item = output.get(row.Name) || { samples: 0, maxCpuPercent: 0, maxMemoryMiB: 0 };
        item.samples += 1;
        if (Number.isFinite(cpuPercent)) item.maxCpuPercent = Math.max(item.maxCpuPercent, cpuPercent);
        if (memoryMiB !== null) item.maxMemoryMiB = Math.max(item.maxMemoryMiB, memoryMiB);
        output.set(row.Name, item);
      }
    } catch (error) {
      output.error ??= error.message;
    }
    if (!stopSignal.stop) await delay(10_000);
  }
}

function summarize(samples, durationMs) {
  const sorted = [...samples].sort((a, b) => a.durationMs - b.durationMs);
  const percentile = (p) => sorted.length ? Math.round(sorted[Math.min(sorted.length - 1, Math.ceil(p * sorted.length) - 1)].durationMs) : null;
  const counts = Object.fromEntries([...new Set(samples.map((sample) => sample.status))].map((status) => [status, samples.filter((sample) => sample.status === status).length]));
  const failures = samples.filter((sample) => sample.status < 200 || sample.status >= 300);
  return {
    requests: samples.length,
    requestsPerSecond: Number((samples.length / (durationMs / 1000)).toFixed(2)),
    latencyMs: { p50: percentile(0.50), p95: percentile(0.95), p99: percentile(0.99), max: sorted.length ? Math.round(sorted.at(-1).durationMs) : null },
    httpStatusCounts: counts,
    failedRequests: failures.length,
    requestErrors: failures.slice(0, 10).map(({ status, path: route, error }) => ({ status, path: route, ...(error ? { error } : {}) }))
  };
}

async function runScenario(token, scenario) {
  const samples = [];
  const startedAt = Date.now();
  const deadline = startedAt + scenario.durationMs;
  let nextIndex = 0;

  async function worker() {
    while (Date.now() < deadline) {
      const index = nextIndex++;
      const route = index % 2 === 0 ? '/api/v1/public/products?available=true' : '/api/v1/graphql';
      try {
        const result = route.endsWith('/graphql')
          ? await api(route, { token, method: 'POST', body: { query } })
          : await api(route);
        let sampleStatus = result.status;
        let error = null;
        if (result.status === 200 && route.endsWith('/graphql')) {
          if (!result.data?.data?.miResumenComensal?.funcionario) {
            sampleStatus = 0;
            error = 'GraphQL summary response missing employee';
          } else if ((result.data.data.miResumenComensal.partialErrors || []).length > 0) {
            sampleStatus = 0;
            error = 'GraphQL summary returned partialErrors';
          }
        }
        samples.push({ status: sampleStatus, durationMs: result.durationMs, path: route.endsWith('/graphql') ? 'graphql-summary' : 'public-products', ...(error ? { error } : {}) });
        await delay(Math.max(0, scenario.thinkMs - result.durationMs));
      } catch (error) {
        samples.push({ status: 0, durationMs: 0, path: 'request-error', error: error.message });
        await delay(scenario.thinkMs);
      }
    }
  }

  await Promise.all(Array.from({ length: scenario.users }, worker));
  const elapsedMs = Date.now() - startedAt;
  const summary = summarize(samples, elapsedMs);
  return { name: scenario.name, users: scenario.users, durationMs: elapsedMs, thinkTimeMs: scenario.thinkMs, ...summary };
}

const resourceSamples = new Map();
const stopSignal = { stop: false };
const resourceMonitor = sampleResources(stopSignal, resourceSamples);
let failure;

try {
  const token = await login();
  const results = [];
  for (const scenario of scenarios) results.push(await runScenario(token, scenario));
  const report = {
    generatedAt: new Date().toISOString(),
    gateway: baseUrl,
    workloadBasis: 'Supuesto de laboratorio derivado de una proyección del caso de 2.000 vales/día; concurrencia y think time son perfiles sintéticos, no mediciones de usuarios reales.',
    scenarios: results,
    dockerResources: Object.fromEntries(resourceSamples),
    resourceSamplingError: resourceSamples.error || null
  };
  await mkdir(evidenceDir, { recursive: true });
  await writeFile(reportPath, JSON.stringify(report, null, 2));
  console.log(JSON.stringify({ reportPath: path.relative(root, reportPath), scenarios: results, dockerResources: report.dockerResources }, null, 2));
  assert.ok(Object.values(report.dockerResources).some((stats) => stats.samples > 0), 'Docker CPU/memory samples are required for the Unit 2 evidence');
  assert.ok(results.every((scenario) => scenario.failedRequests === 0), 'load scenarios must not return non-2xx responses');
  assert.ok(results.every((scenario) => Number.isFinite(scenario.latencyMs.p50) && Number.isFinite(scenario.latencyMs.p95) && Number.isFinite(scenario.latencyMs.p99) && Number.isFinite(scenario.latencyMs.max)), 'latency statistics must be numeric and computed from request durations');
} catch (error) {
  failure = error;
} finally {
  stopSignal.stop = true;
  await resourceMonitor;
}

if (failure) {
  console.error('[load] Entrega 2 load test failed:', failure);
  process.exitCode = 1;
}
