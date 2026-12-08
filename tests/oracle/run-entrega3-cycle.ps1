$ErrorActionPreference = 'Stop'

# Reuse active, locally configured Compose secrets without printing them.
function Get-ServiceEnvironment([string]$service) {
  $containerId = (docker compose ps -q $service).Trim()
  if ([string]::IsNullOrWhiteSpace($containerId)) { throw "Compose service '$service' is not running; start the stack before running this cycle." }
  return (docker inspect $containerId | ConvertFrom-Json)[0].Config.Env
}

$gatewayEnvironment = Get-ServiceEnvironment 'gateway'
foreach ($entry in $gatewayEnvironment) {
  $parts = $entry.Split('=', 2)
  if ($parts[0].StartsWith('INTERNAL_TOKEN_')) { Set-Item -Path "Env:$($parts[0])" -Value $parts[1] }
}
$authEnvironment = Get-ServiceEnvironment 'auth-service'
foreach ($entry in $authEnvironment) {
  $parts = $entry.Split('=', 2)
  if ($parts[0] -eq 'JWT_SECRET') { $env:JWT_SECRET = $parts[1] }
}
$oracleEnvironment = Get-ServiceEnvironment 'oracle'
foreach ($entry in $oracleEnvironment) {
  $parts = $entry.Split('=', 2)
  if ($parts[0] -eq 'ORACLE_PASSWORD') { $env:ORACLE_SYSTEM_PASSWORD = $parts[1] }
}
$connectionMappings = @(
  @{ Container = 'auth-service'; Variable = 'AUTH_DB_PASSWORD' },
  @{ Container = 'clients-service'; Variable = 'CLIENTS_DB_PASSWORD' },
  @{ Container = 'inventory-service'; Variable = 'INVENTORY_DB_PASSWORD' },
  @{ Container = 'orders-service'; Variable = 'ORDERS_DB_PASSWORD' },
  @{ Container = 'payments-service'; Variable = 'PAYMENTS_DB_PASSWORD' }
)
foreach ($mapping in $connectionMappings) {
  $serviceEnvironment = Get-ServiceEnvironment $mapping.Container
  foreach ($entry in $serviceEnvironment) {
    if ($entry.StartsWith('ORACLE_CONNECTION_STRING=')) {
      $connection = $entry.Substring('ORACLE_CONNECTION_STRING='.Length)
      if ($connection -match 'Password=([^;]+)') { Set-Item -Path "Env:$($mapping.Variable)" -Value $Matches[1] }
    }
  }
}

$timeZoneId = if ($env:OS -eq 'Windows_NT') { 'Pacific SA Standard Time' } else { 'America/Santiago' }
$timeZone = [TimeZoneInfo]::FindSystemTimeZoneById($timeZoneId)
$localToday = [TimeZoneInfo]::ConvertTime([DateTimeOffset]::UtcNow, $timeZone).DateTime.Date
$localTestTime = [DateTime]::SpecifyKind($localToday.AddHours(21), [DateTimeKind]::Unspecified)
$offset = $timeZone.GetUtcOffset($localTestTime)
$testClock = [DateTimeOffset]::new($localTestTime, $offset).ToString("yyyy-MM-dd'T'HH:mm:sszzz")

function Wait-GatewayReady {
  for ($attempt = 0; $attempt -lt 30; $attempt++) {
    try {
      $health = Invoke-RestMethod -Uri 'http://localhost:8080/health' -TimeoutSec 3
      if ($health.status -eq 'ok') { return }
    }
    catch { Start-Sleep -Seconds 1 }
  }
  throw 'Gateway did not respond on http://localhost:8080/health within 30s.'
}

function Save-SanitizedBackendLogs([string]$run, [string]$sinceUtc) {
  $evidenceRoot = if ($env:E3_EVIDENCE_ROOT) { $env:E3_EVIDENCE_ROOT } else { 'docs/evidencias/RUNS_ENTREGA_3' }
  $runDir = Join-Path $evidenceRoot $run
  $summaryPath = Join-Path $runDir 'summary.json'
  if (-not (Test-Path $summaryPath)) { return }
  $summaryText = Get-Content -Path $summaryPath -Raw
  $uuidMatches = [System.Text.RegularExpressions.Regex]::Matches(
    $summaryText,
    '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
  )
  $correlationIds = @($uuidMatches | ForEach-Object { $_.Value.ToLowerInvariant() } | Select-Object -Unique)
  $rawLogs = docker compose logs --no-color --since $sinceUtc gateway auth-service clients-service inventory-service orders-service payments-service graphql-gateway 2>&1
  $filtered = New-Object System.Collections.Generic.List[string]
  $filtered.Add("# Extracto depurado de logs backend - $run")
  $filtered.Add("# Capturado desde: $sinceUtc (sin credenciales, tokens ni secretos)")
  $filtered.Add("# Correlation-IDs trazados: $($correlationIds.Count)")
  $filtered.Add('')
  foreach ($line in $rawLogs) {
    $text = [string]$line
    if ([string]::IsNullOrWhiteSpace($text)) { continue }
    $lower = $text.ToLowerInvariant()
    $matchesCorrelation = $false
    foreach ($cid in $correlationIds) {
      if ($lower.Contains($cid)) { $matchesCorrelation = $true; break }
    }
    if ($matchesCorrelation -or $text.Contains('Test clock issuance decision') -or $text.Contains('UPSTREAM_') -or $text.Contains('Oracle request failed')) {
      $sanitized = $text -replace 'Bearer\s+[A-Za-z0-9\-_\.]+', 'Bearer [REDACTED]'
      $sanitized = $sanitized -replace '(?i)(password|token|secret)\s*[:=]\s*[^;\s,"'']+', '$1=[REDACTED]'
      $filtered.Add($sanitized)
    }
  }
  $logPath = Join-Path $runDir 'backend-logs.txt'
  [System.IO.File]::WriteAllLines($logPath, $filtered, [System.Text.UTF8Encoding]::new($false))
  Write-Host "[Entrega 3] Saved sanitized backend logs to $logPath ($($filtered.Count - 4) matched lines)"
}

Write-Host '[Entrega 3] Building shared .NET backend image once (avoids parallel export race)'
docker compose build gateway
if (-not $?) { throw 'Could not build backend image.' }
docker compose up -d --no-build --no-deps gateway auth-service clients-service inventory-service orders-service payments-service graphql-gateway
if (-not $?) { throw 'Could not refresh backend containers.' }
Wait-GatewayReady

try {
  foreach ($run in @('RUN17', 'RUN18')) {
    Write-Host "[Entrega 3] Restoring Oracle before $run"
    docker compose --profile tools run --rm db-reset
    if (-not $?) { throw "Oracle reset failed before $run." }

    $env:DOTNET_ENVIRONMENT = 'Testing'
    $env:APP_TEST_NOW_SANTIAGO = $testClock
    $env:RUN_ID = $run
    docker compose up -d --no-build --no-deps orders-service graphql-gateway
    if (-not $?) { throw "Could not enable the controlled test clock before $run." }
    Start-Sleep -Seconds 3
    Wait-GatewayReady

    $runStartUtc = [DateTimeOffset]::UtcNow.AddSeconds(-2).ToString('yyyy-MM-ddTHH:mm:ssZ')
    npm run test:ui:e2e
    if (-not $?) { throw "Browser acceptance run $run failed." }

    Save-SanitizedBackendLogs -run $run -sinceUtc $runStartUtc
    Remove-Item Env:RUN_ID -ErrorAction SilentlyContinue
  }
}
finally {
  Remove-Item Env:RUN_ID -ErrorAction SilentlyContinue
  Remove-Item Env:DOTNET_ENVIRONMENT -ErrorAction SilentlyContinue
  Remove-Item Env:APP_TEST_NOW_SANTIAGO -ErrorAction SilentlyContinue
  docker compose up -d --no-build --no-deps orders-service graphql-gateway
  docker compose start payments-service | Out-Null
  try {
    docker compose --profile tools run --rm db-reset
    if (-not $?) { Write-Warning 'Could not restore the Oracle seed after the browser validation cycle.' }
  }
  catch { Write-Warning 'Could not restore the Oracle seed after the browser validation cycle.' }
}
