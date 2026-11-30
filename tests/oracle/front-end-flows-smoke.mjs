import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const evidenceDir = path.join(root, 'docs', 'evidencias', 'entrega-2');
const frontendUrl = process.env.FRONTEND_URL || 'http://localhost:3000';
const gatewayUrl = process.env.GATEWAY_URL || 'http://localhost:8080';
const password = process.env.TEST_USER_PASSWORD || 'Libros2026!';

function findBrowser() {
  const candidates = [
    process.env.BROWSER_EXECUTABLE_PATH,
    chromium.executablePath(),
    process.env.PROGRAMFILES && path.join(process.env.PROGRAMFILES, 'Google', 'Chrome', 'Application', 'chrome.exe'),
    process.env['PROGRAMFILES(X86)'] && path.join(process.env['PROGRAMFILES(X86)'], 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
    process.env.LOCALAPPDATA && path.join(process.env.LOCALAPPDATA, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
    process.env.LOCALAPPDATA && path.join(process.env.LOCALAPPDATA, 'Google', 'Chrome', 'Application', 'chrome.exe'),
    '/usr/bin/chromium', '/usr/bin/chromium-browser', '/usr/bin/google-chrome'
  ].filter(Boolean);
  return candidates.find((candidate) => existsSync(candidate));
}

async function prepareVoucher() {
  const response = await fetch(`${gatewayUrl}/api/v1/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ codigoFuncionario: 'ADM001', password })
  });
  assert.equal(response.status, 200, 'admin setup login must succeed');
  const login = await response.json();
  assert.ok(login.accessToken, 'admin setup login must return an access token');

  const issue = await fetch(`${gatewayUrl}/api/v1/orders/vouchers/additional`, {
    method: 'POST',
    headers: { authorization: `Bearer ${login.accessToken}`, 'content-type': 'application/json' },
    body: JSON.stringify({
      tipoVale: 'ADICIONAL_REUNION',
      funcionarioCodigo: 'EMP001',
      servicioCodigo: 'DESAYUNO',
      sucursalEmisionCodigo: 'CENTRAL',
      motivoAdicional: `Prueba automatizada de UI ${new Date().toISOString()}`,
      imprimirInmediato: false
    })
  });
  assert.equal(issue.status, 201, `admin should prepare an additional voucher, got HTTP ${issue.status}`);
  const created = await issue.json();
  assert.equal(created.voucher.estado, 'EMITIDO');
  assert.ok(created.voucher.id && created.voucher.numeroVale);
  const surplusIssue = await fetch(`${gatewayUrl}/api/v1/orders/vouchers/additional`, {
    method: 'POST',
    headers: { authorization: `Bearer ${login.accessToken}`, 'content-type': 'application/json' },
    body: JSON.stringify({
      tipoVale: 'ADICIONAL_REUNION', funcionarioCodigo: 'EMP001', servicioCodigo: 'REUNION_COFFEE',
      sucursalEmisionCodigo: 'CENTRAL', motivoAdicional: `Prueba UI de saldo a favor ${new Date().toISOString()}`,
      imprimirInmediato: true
    })
  });
  assert.equal(surplusIssue.status, 201, 'admin should prepare an immediately printed surplus-balance voucher');
  const surplusCreated = await surplusIssue.json();
  assert.equal(surplusCreated.voucher.estado, 'IMPRESO');
  return {
    id: created.voucher.id, number: created.voucher.numeroVale,
    surplusId: surplusCreated.voucher.id, surplusNumber: surplusCreated.voucher.numeroVale
  };
}

const browserPath = findBrowser();
if (!browserPath) throw new Error('Chrome/Edge/Playwright Chromium not found; install Chromium or set BROWSER_EXECUTABLE_PATH.');
await mkdir(evidenceDir, { recursive: true });
const voucher = await prepareVoucher();
const browser = await chromium.launch({ executablePath: browserPath, headless: true, args: ['--disable-gpu', '--no-first-run'] });
const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
const browserErrors = [];
const apiFailures = [];
page.on('pageerror', (error) => browserErrors.push(error.message));
page.on('response', (response) => {
  if (response.url().includes('/api/v1/') && response.status() >= 400) {
    apiFailures.push({ status: response.status(), path: new URL(response.url()).pathname });
  }
});

try {
  await page.goto(frontendUrl, { waitUntil: 'domcontentloaded' });

  await page.locator('#login-code').fill('EMP001');
  await page.locator('#login-password').fill(password);
  await page.getByRole('button', { name: 'Iniciar Sesion' }).click();
  await page.getByRole('heading', { name: /Totem de Emision e Impresion/ }).waitFor();
  const printResponse = page.waitForResponse((response) =>
    response.url().endsWith(`/api/v1/orders/vouchers/${voucher.id}/print`) && response.request().method() === 'POST');
  await page.getByRole('button', { name: 'Imprimir en Totem' }).click();
  assert.equal((await printResponse).status(), 200, 'employee should print the pending voucher from the totem');
  await page.locator('#totem-content').getByText(voucher.number, { exact: false }).first().waitFor();
  await page.screenshot({ path: path.join(evidenceDir, 'ui-totem-vale-impreso.png'), fullPage: true });

  await page.getByRole('button', { name: 'Cerrar Sesion' }).click();
  await page.locator('#login-code').fill('CAJ001');
  await page.locator('#login-password').fill(password);
  await page.getByRole('button', { name: 'Iniciar Sesion' }).click();
  await page.getByRole('heading', { name: 'Catalogo de Productos del Casino' }).waitFor();
  await page.locator('#cashier-voucher-input').fill(voucher.number);
  await page.getByRole('button', { name: 'Buscar' }).click();
  await page.locator('#app-root').getByText(`${voucher.number} ·`, { exact: false }).waitFor();
  await page.locator('.product-card').first().getByRole('button', { name: 'Agregar' }).click();
  const redeemResponse = page.waitForResponse((response) =>
    response.url().endsWith(`/api/v1/orders/vouchers/${voucher.number}/redeem`) && response.request().method() === 'POST');
  await page.getByRole('button', { name: /Confirmar Venta y Canjear Vale/ }).click();
  const redeemed = await redeemResponse;
  assert.equal(redeemed.status(), 201, 'cashier should redeem and settle the voucher through the frontend');
  const result = await redeemed.json();
  assert.equal(result.voucher.estado, 'CANJEADO');
  assert.equal(result.paymentTransaction.estado, 'LIQUIDADO');
  await page.getByText(/Canje registrado y liquidado \(LIQUIDADO\)/).waitFor();
  await page.screenshot({ path: path.join(evidenceDir, 'ui-caja-vale-canjeado.png'), fullPage: true });

  await page.locator('#cashier-voucher-input').fill(voucher.surplusNumber);
  await page.getByRole('button', { name: 'Buscar' }).click();
  await page.locator('#app-root').getByText(`${voucher.surplusNumber} ·`, { exact: false }).waitFor();
  const coffee = page.locator('.product-card').filter({ hasText: 'Café americano' });
  await coffee.getByRole('button', { name: 'Agregar' }).click();
  await page.getByText('Saldo a Favor del Vale:').waitFor();
  await page.getByText('$3.200', { exact: true }).waitFor();
  const surplusRedeemPromise = page.waitForResponse((response) =>
    response.url().endsWith(`/api/v1/orders/vouchers/${voucher.surplusNumber}/redeem`) && response.request().method() === 'POST');
  await page.getByRole('button', { name: /Confirmar Venta y Canjear Vale/ }).click();
  const surplusRedeem = await surplusRedeemPromise;
  assert.equal(surplusRedeem.status(), 201, 'cashier should settle a purchase below the voucher balance');
  const surplusResult = await surplusRedeem.json();
  assert.equal(surplusResult.redemption.totalConsumoClp, 1800);
  assert.equal(surplusResult.paymentTransaction.saldoAFavorClp, 3200);
  assert.equal(surplusResult.paymentTransaction.diferenciaPagadaClp, 0);
  await page.getByText(/Saldo a favor no usado: \$3\.200/).waitFor();
  await page.screenshot({ path: path.join(evidenceDir, 'ui-caja-saldo-favor.png'), fullPage: true });

  assert.deepEqual(apiFailures, [], 'browser flow should not produce failed API calls');
  assert.deepEqual(browserErrors, [], 'browser flow should not produce uncaught JavaScript errors');
  const report = {
    generatedAt: new Date().toISOString(),
    browser: path.basename(browserPath),
    browserVersion: browser.version(),
    viewport: '1440x900 (emulated, headless)',
    result: 'PASSED',
    fixture: { voucherNumber: voucher.number, surplusVoucherNumber: voucher.surplusNumber, issuedAs: 'ADICIONAL_REUNION', testAccounts: ['EMP001', 'CAJ001'] },
    checks: [
      { flow: 'Funcionario imprime vale adicional pendiente en el tótem', status: 200, screenshot: 'ui-totem-vale-impreso.png' },
      { flow: 'Cajero busca vale, agrega producto y registra canje/liquidación con diferencia', status: 201, voucherStatus: result.voucher.estado, paymentStatus: result.paymentTransaction.estado, screenshot: 'ui-caja-vale-canjeado.png' },
      { flow: 'Cajero canjea una compra menor al valor y ve el saldo a favor persistido', status: surplusRedeem.status(), consumption: surplusResult.redemption.totalConsumoClp, surplusBalance: surplusResult.paymentTransaction.saldoAFavorClp, screenshot: 'ui-caja-saldo-favor.png' }
    ],
    apiFailures,
    browserErrors
  };
  await writeFile(path.join(evidenceDir, 'ui-workflows-report.json'), JSON.stringify(report, null, 2));
  console.log('PASS browser SPA: totem prints voucher and cashier redeems/settles it; reports and screenshots saved in docs/evidencias/entrega-2/.');
} finally {
  await browser.close();
}
