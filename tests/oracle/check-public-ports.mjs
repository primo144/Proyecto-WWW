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
