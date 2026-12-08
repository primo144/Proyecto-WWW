#!/usr/bin/env bash
set -euo pipefail

export COMPOSE_BAKE=false

get_container_id() {
  local service="$1"
  local cid
  cid="$(docker compose ps -q "$service" | tr -d '\r\n')"
  if [[ -z "$cid" ]]; then
    echo "Compose service '$service' is not running; start the stack before running this cycle." >&2
    exit 1
  fi
  printf '%s' "$cid"
}

# Reuse active, locally configured Compose secrets without printing them.
load_compose_secrets() {
  local gw_id auth_id ora_id cli_id inv_id ord_id pay_id
  gw_id="$(get_container_id gateway)"
  auth_id="$(get_container_id auth-service)"
  ora_id="$(get_container_id oracle)"
  cli_id="$(get_container_id clients-service)"
  inv_id="$(get_container_id inventory-service)"
  ord_id="$(get_container_id orders-service)"
  pay_id="$(get_container_id payments-service)"

  eval "$(
    node - "$gw_id" "$auth_id" "$ora_id" "$cli_id" "$inv_id" "$ord_id" "$pay_id" <<'NODE'
const { execFileSync } = require('node:child_process');
const inspectEnv = (id) => JSON.parse(execFileSync('docker', ['inspect', id], { encoding: 'utf8' }))[0].Config.Env || [];
const out = {};
for (const entry of inspectEnv(process.argv[2])) {
  const i = entry.indexOf('=');
  if (i > 0 && entry.startsWith('INTERNAL_TOKEN_')) out[entry.slice(0, i)] = entry.slice(i + 1);
}
for (const entry of inspectEnv(process.argv[3])) {
  if (entry.startsWith('JWT_SECRET=')) out.JWT_SECRET = entry.slice('JWT_SECRET='.length);
}
for (const entry of inspectEnv(process.argv[4])) {
  if (entry.startsWith('ORACLE_PASSWORD=')) out.ORACLE_SYSTEM_PASSWORD = entry.slice('ORACLE_PASSWORD='.length);
}
const dbPairs = [
  [process.argv[3], 'AUTH_DB_PASSWORD'],
  [process.argv[5], 'CLIENTS_DB_PASSWORD'],
  [process.argv[6], 'INVENTORY_DB_PASSWORD'],
  [process.argv[7], 'ORDERS_DB_PASSWORD'],
  [process.argv[8], 'PAYMENTS_DB_PASSWORD']
];
for (const [cid, varName] of dbPairs) {
  for (const entry of inspectEnv(cid)) {
    if (entry.startsWith('ORACLE_CONNECTION_STRING=')) {
      const m = entry.match(/Password=([^;]+)/);
      if (m) out[varName] = m[1];
    }
  }
}
const q = (v) => `'${String(v).replace(/'/g, "'\\''")}'`;
for (const [k, v] of Object.entries(out)) {
  process.stdout.write(`export ${k}=${q(v)}\n`);
}
NODE
  )"
}

wait_gateway_ready() {
  for _ in $(seq 1 30); do
    if curl -fsS --max-time 3 http://localhost:8080/health >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  echo "Gateway did not respond on http://localhost:8080/health within 30s." >&2
  exit 1
}

save_sanitized_backend_logs() {
  local run="$1"
  local since_utc="$2"
  local run_dir="${E3_EVIDENCE_ROOT:-docs/evidencias/RUNS_ENTREGA_3}/$run"
  local summary_path="$run_dir/summary.json"
  local log_path="$run_dir/backend-logs.txt"
  if [[ ! -f "$summary_path" ]]; then
    return 0
  fi

  local tmp_logs
  tmp_logs="$(mktemp)"
  docker compose logs --no-color --since "$since_utc" \
    gateway auth-service clients-service inventory-service orders-service payments-service graphql-gateway >"$tmp_logs" 2>&1 || true

  node - "$run" "$since_utc" "$summary_path" "$log_path" "$tmp_logs" <<'NODE'
const fs = require('node:fs');
const [run, sinceUtc, summaryPath, logPath, tmpLogs] = process.argv.slice(2);
const summaryText = fs.readFileSync(summaryPath, 'utf8');
const uuids = Array.from(new Set(
  (summaryText.match(/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/g) || [])
    .map((u) => u.toLowerCase())
));
const raw = fs.readFileSync(tmpLogs, 'utf8').split(/\r?\n/);
const out = [
  `# Extracto depurado de logs backend - ${run}`,
  `# Capturado desde: ${sinceUtc} (sin credenciales, tokens ni secretos)`,
  `# Correlation-IDs trazados: ${uuids.length}`,
  ''
];
for (const line of raw) {
  if (!line.trim()) continue;
  const lower = line.toLowerCase();
  const hit = uuids.some((id) => lower.includes(id))
    || line.includes('Test clock issuance decision')
    || line.includes('UPSTREAM_')
    || line.includes('Oracle request failed');
  if (!hit) continue;
  const sanitized = line
    .replace(/Bearer\s+[A-Za-z0-9\-_\.]+/g, 'Bearer [REDACTED]')
    .replace(/(password|token|secret)\s*[:=]\s*[^;\s,"']+/gi, '$1=[REDACTED]');
  out.push(sanitized);
}
fs.writeFileSync(logPath, out.join('\n') + '\n', 'utf8');
console.log(`[Entrega 3] Saved sanitized backend logs to ${logPath} (${out.length - 4} matched lines)`);
NODE
  rm -f "$tmp_logs"
}

TEST_CLOCK="$(
  node -e '
    const now = new Date();
    const parts = new Intl.DateTimeFormat("en-CA", {
      timeZone: "America/Santiago", year: "numeric", month: "2-digit", day: "2-digit"
    }).formatToParts(now);
    const get = (t) => parts.find((p) => p.type === t).value;
    const dateStr = `${get("year")}-${get("month")}-${get("day")}`;
    const tzName = new Intl.DateTimeFormat("en-US", {
      timeZone: "America/Santiago", timeZoneName: "longOffset"
    }).formatToParts(now).find((p) => p.type === "timeZoneName").value;
    const m = tzName.match(/GMT([+-]\d{2}:\d{2})/);
    const offset = m ? m[1] : "-03:00";
    process.stdout.write(`${dateStr}T21:00:00${offset}`);
  '
)"

cleanup() {
  unset RUN_ID DOTNET_ENVIRONMENT APP_TEST_NOW_SANTIAGO || true
  docker compose up -d --no-build --no-deps orders-service graphql-gateway >/dev/null 2>&1 || true
  docker compose start payments-service >/dev/null 2>&1 || true
  docker compose --profile tools run --rm db-reset >/dev/null 2>&1 || \
    echo "[WARN] Could not restore the Oracle seed after the browser validation cycle." >&2
}

load_compose_secrets
trap cleanup EXIT

echo "[Entrega 3] Building shared .NET backend image once (avoids parallel export race)"
docker compose build gateway
docker compose up -d --no-build --no-deps gateway auth-service clients-service inventory-service orders-service payments-service graphql-gateway
wait_gateway_ready

for run in RUN17 RUN18; do
  echo "[Entrega 3] Restoring Oracle before $run"
  docker compose --profile tools run --rm db-reset

  export DOTNET_ENVIRONMENT="Testing"
  export APP_TEST_NOW_SANTIAGO="$TEST_CLOCK"
  export RUN_ID="$run"
  docker compose up -d --no-build --no-deps orders-service graphql-gateway
  sleep 3
  wait_gateway_ready

  run_start_utc="$(node -e 'process.stdout.write(new Date(Date.now() - 2000).toISOString().replace(/\.\d{3}Z$/, "Z"))')"
  npm run test:ui:e2e

  save_sanitized_backend_logs "$run" "$run_start_utc"
  unset RUN_ID
done
