# Allow Sunshine access from the local LAN.
# Needed for same-WiFi direct connection (phone -> local LAN IP) without WireGuard.
# Run in an ELEVATED PowerShell.

param(
    [string]$LanSubnet = '192.168.1.0/24'
)

$ErrorActionPreference = 'Stop'

$SunshineExe = 'C:\Program Files\Sunshine\sunshine.exe'
if (-not (Test-Path $SunshineExe)) {
    Write-Host "[ERROR] Not found: $SunshineExe" -ForegroundColor Red
    exit 1
}

$rules = @(
    @{ Name = 'Sunshine TCP (LAN)'; Proto = 'TCP' },
    @{ Name = 'Sunshine UDP (LAN)'; Proto = 'UDP' }
)

foreach ($r in $rules) {
    $exist = Get-NetFirewallRule -DisplayName $r.Name -ErrorAction SilentlyContinue
    if ($exist) {
        Write-Host "[SKIP] Rule already exists: $($r.Name)" -ForegroundColor Yellow
        continue
    }

    New-NetFirewallRule `
        -DisplayName $r.Name `
        -Description "Sunshine game streaming from local LAN only ($LanSubnet)" `
        -Direction Inbound `
        -Action Allow `
        -Protocol $r.Proto `
        -Program $SunshineExe `
        -RemoteAddress $LanSubnet `
        -Profile Any | Out-Null

    Write-Host "[OK] Created $($r.Name) ($($r.Proto), source $LanSubnet)" -ForegroundColor Green
}

Write-Host ''
Write-Host '--- All Sunshine rules ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'Sunshine*' -ErrorAction SilentlyContinue | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        Remote = $addr.RemoteAddress -join ','
        Enabled = $_.Enabled
    }
} | Format-Table -AutoSize
