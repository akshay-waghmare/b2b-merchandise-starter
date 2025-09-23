#!/usr/bin/env pwsh
param(
  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'

# Starts Medusa backend and Next.js storefront without Docker on Windows.
# - Installs deps with Yarn (via Corepack)
# - Ensures env files exist
# - Runs DB create/migrate + seed
# - Builds apps (unless -SkipBuild)
# - Starts both as background jobs and writes logs to ./logs

$repoRoot = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $repoRoot 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

function Require-Cmd($cmd) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
    throw "Required command '$cmd' not found in PATH."
  }
}

function Header($msg) { Write-Host "`n===== $msg =====`n" }

Header 'Checking prerequisites'
Require-Cmd node
Require-Cmd corepack

Header 'Enabling Corepack (Yarn)'
try { corepack enable | Out-Null } catch {}
try { corepack yarn --version } catch {}

function Start-Backend {
  Header 'Setting up backend'
  Push-Location (Join-Path $repoRoot 'backend')

  if (-not (Test-Path .env)) {
    Write-Host 'Creating backend/.env from template'
    Copy-Item .env.template .env -Force
  }

  Header 'Installing backend deps'
  corepack yarn install --inline-builds 2>$null; if ($LASTEXITCODE -ne 0) { corepack yarn install }

  Header 'Preparing database (create/migrate)'
  corepack yarn medusa db:create; if ($LASTEXITCODE -ne 0) { Write-Host 'db:create skipped/failed, continuing' }
  corepack yarn medusa db:migrate; if ($LASTEXITCODE -ne 0) { Write-Host 'db:migrate skipped/failed, continuing' }

  Header 'Ensuring admin user exists (admin@test.com / supersecret)'
  corepack yarn medusa user -e admin@test.com -p supersecret -i admin; if ($LASTEXITCODE -ne 0) { Write-Host 'admin user exists or creation failed, continuing' }

  Header 'Seeding data (safe to re-run)'
  corepack yarn run seed; if ($LASTEXITCODE -ne 0) { Write-Host 'seed skipped/failed, continuing' }

  if (-not $SkipBuild) {
    Header 'Building backend'
    corepack yarn build
  }

  Header 'Starting backend'
  $pidFile = Join-Path $logDir 'backend.pid'
  if (Test-Path $pidFile) {
    $pid = Get-Content $pidFile
    try { Stop-Process -Id $pid -ErrorAction SilentlyContinue } catch {}
    Remove-Item $pidFile -ErrorAction SilentlyContinue
  }

  $logFile = Join-Path $logDir 'backend.out'
  $backendDir = Join-Path $repoRoot 'backend'
  $cmdLine = "/c corepack yarn start >> `"$logFile`" 2>&1"
  $proc = Start-Process -FilePath 'cmd.exe' -ArgumentList $cmdLine -WorkingDirectory $backendDir -PassThru -WindowStyle Hidden
  $proc.Id | Out-File -Encoding ascii -FilePath $pidFile
  Write-Host "Backend started (PID $($proc.Id)). Logs: $logFile"

  Pop-Location
}

function Start-Storefront {
  Header 'Setting up storefront'
  Push-Location (Join-Path $repoRoot 'storefront')

  if (-not (Test-Path .env)) {
    Write-Host 'Creating storefront/.env from template'
    Copy-Item .env.template .env -Force
  }

  Header 'Installing storefront deps'
  corepack yarn install --inline-builds 2>$null; if ($LASTEXITCODE -ne 0) { corepack yarn install }

  if (-not $SkipBuild) {
    Header 'Building storefront'
    corepack yarn build
  }

  Header 'Starting storefront'
  $needsKeyWarning = $false
  if (Test-Path .env) {
    $line = Select-String -Path .env -Pattern '^NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY=' -SimpleMatch | Select-Object -First 1
    if ($line) {
      $kv = ($line.Line -split '=',2)[1]
      if (-not $kv -or $kv -eq 'pk_test') { $needsKeyWarning = $true }
    } else {
      $needsKeyWarning = $true
    }
  } else {
    $needsKeyWarning = $true
  }
  $pidFile = Join-Path $logDir 'storefront.pid'
  if (Test-Path $pidFile) {
    $pid = Get-Content $pidFile
    try { Stop-Process -Id $pid -ErrorAction SilentlyContinue } catch {}
    Remove-Item $pidFile -ErrorAction SilentlyContinue
  }

  $logFile = Join-Path $logDir 'storefront.out'
  $storeDir = Join-Path $repoRoot 'storefront'
  $scmdLine = "/c corepack yarn start >> `"$logFile`" 2>&1"
  $sproc = Start-Process -FilePath 'cmd.exe' -ArgumentList $scmdLine -WorkingDirectory $storeDir -PassThru -WindowStyle Hidden
  $sproc.Id | Out-File -Encoding ascii -FilePath $pidFile
  Write-Host "Storefront started (PID $($sproc.Id)). Logs: $logFile"

  Pop-Location

  if ($needsKeyWarning) {
    Write-Host "`nNOTE: Your storefront publishable key is not set." -ForegroundColor Yellow
    Write-Host "- Open http://localhost:9000/app/settings/publishable-api-keys"
    Write-Host "- Login with email: admin@test.com password: supersecret"
    Write-Host "- Copy the token for 'Webshop' and set NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY in storefront/.env"
    Write-Host "- Then rebuild/restart storefront`n"
  }
}

Start-Backend
Start-Storefront

Header 'All set'
Write-Host "- Admin:       http://localhost:9000/app"
Write-Host "- Storefront:  http://localhost:8000"
Write-Host "Logs in $logDir"
