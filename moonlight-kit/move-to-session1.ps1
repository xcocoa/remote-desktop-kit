# Temporary fix for black screen:
# Stop the Sunshine service (which may be running in a locked console session)
# and start sunshine.exe directly in the current interactive session.
# This makes Sunshine capture the unlocked active desktop.
#
# IMPORTANT: Run this in an ELEVATED PowerShell that is already in the active desktop session.
# If the session disconnects or locks again, the screen may go black again.

$ErrorActionPreference = 'Stop'

$currentSession = (Get-Process -Id $PID).SessionId
Write-Host "Current PowerShell SessionId: $currentSession" -ForegroundColor Cyan

$svc = Get-Service SunshineService -ErrorAction SilentlyContinue
if ($svc) {
    Write-Host 'Stopping SunshineService...' -ForegroundColor Yellow
    Stop-Service -Name SunshineService -Force
    Start-Sleep -Seconds 2

    $svc = Get-Service SunshineService
    if ($svc.Status -ne 'Stopped') {
        Write-Host '[ERROR] Service did not stop. Aborting.' -ForegroundColor Red
        exit 1
    }
    Write-Host '[OK] Service stopped.' -ForegroundColor Green
} else {
    Write-Host '[INFO] SunshineService not found. Continuing.'
}

Get-Process sunshine -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1

$exe = 'C:\Program Files\Sunshine\sunshine.exe'
if (-not (Test-Path $exe)) {
    Write-Host "[ERROR] Not found: $exe" -ForegroundColor Red
    exit 1
}

Write-Host "Starting sunshine.exe in current session (Session $currentSession)..." -ForegroundColor Yellow
$p = Start-Process -FilePath $exe -PassThru
Start-Sleep -Seconds 3

$live = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
if ($live) {
    Write-Host "[OK] sunshine.exe running: PID=$($live.Id) SessionId=$($live.SessionId)" -ForegroundColor Green
} else {
    Write-Host '[ERROR] sunshine.exe exited immediately. Check the Sunshine log.' -ForegroundColor Red
}

Write-Host ''
Write-Host '--- Verify ---' -ForegroundColor Cyan
Get-Process sunshine -ErrorAction SilentlyContinue | Select-Object Id, SessionId | Format-Table -AutoSize
Write-Host 'Now reconnect in Moonlight. The stream should show the active desktop.'
