import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const execFileAsync = promisify(execFile);
const privateServices = [
  ['oracle', '1521'],
  ['auth-service', '4001'],
  ['clients-service', '4002'],
  ['inventory-service', '4003'],
  ['orders-service', '4004'],
  ['payments-service', '4005'],
  ['graphql-gateway', '4006']
];

let config;
try {
  const { stdout } = await execFileAsync('docker', ['compose', 'config', '--format', 'json']);
  config = JSON.parse(stdout);
} catch (error) {
  if (error.code === 'ENOENT') throw new Error('docker compose is required to verify private service ports.');
  throw new Error(`Could not read the resolved Compose configuration: ${error.message}`);
}

for (const [service] of privateServices) {
  const publishedPorts = config.services?.[service]?.ports || [];
  assert.equal(publishedPorts.length, 0, `${service} must not publish ports to the host (found ${JSON.stringify(publishedPorts)})`);
}

console.log(`PASS: ${privateServices.length} Oracle/backend/GraphQL ports are not published to the host.`);

const { stdout: gatewayId } = await execFileAsync('docker', ['compose', 'ps', '-q', 'gateway']);
if (gatewayId.trim()) {
  const { stdout: noTokenStatus } = await execFileAsync('docker', [
    'compose', 'exec', '-T', 'gateway',
    'curl', '-sS', '-o', '/dev/null', '-w', '%{http_code}',
    'http://orders-service:4004/vouchers/my'
  ]);
  assert.equal(noTokenStatus.trim(), '401', `Direct call to orders-service without x-internal-service-token must return 401 (got ${noTokenStatus.trim()})`);

  const { stdout: badTokenStatus } = await execFileAsync('docker', [
    'compose', 'exec', '-T', 'gateway',
    'curl', '-sS', '-o', '/dev/null', '-w', '%{http_code}',
    '-H', 'x-internal-service-token: forged-invalid-token',
    'http://orders-service:4004/vouchers/my'
  ]);
  assert.equal(badTokenStatus.trim(), '401', `Direct call to orders-service with forged token must return 401 (got ${badTokenStatus.trim()})`);

  console.log('PASS: direct internal requests without valid x-internal-service-token are rejected with HTTP 401.');
} else {
  console.log('INFO: gateway container is not running; skipped live internal-token rejection probe.');
}
