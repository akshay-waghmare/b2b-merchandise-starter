#!/usr/bin/env pwsh
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $repoRoot 'logs'

function Stop-ByPidFile($name) {
  $pidFile = Join-Path $logDir ("$name.pid")
  if (Test-Path $pidFile) {
    $procId = (Get-Content $pidFile | Select-Object -First 1).Trim()
    try {
      Stop-Process -Id $procId -ErrorAction SilentlyContinue
      Start-Sleep -Seconds 1
      if (Get-Process -Id $procId -ErrorAction SilentlyContinue) {
        Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
      }
      Write-Host "Stopped $name (PID $procId)"
    } catch {
      Write-Host "$name already stopped"
    }
    Remove-Item $pidFile -ErrorAction SilentlyContinue
  } else {
    Write-Host "No PID file for $name"
  }
}

Stop-ByPidFile 'backend'
Stop-ByPidFile 'storefront'

Write-Host 'Stopped backend and storefront.'
