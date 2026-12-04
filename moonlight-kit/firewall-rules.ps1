# Allow Sunshine access ONLY from the WireGuard subnet.
# Run in an ELEVATED PowerShell (as Administrator).
#
# Uses the official approach: allow by program (sunshine.exe) for TCP+UDP,
# instead of hardcoding ports. Sunshine's port family shifts with the port
# setting, so allowing by program will not break when ports change.
# SECURITY: RemoteAddress is limited to the WireGuard subnet. Do not use Any.

param(
    [string]$WireGuardSubnet = '10.8.0.0/24'
)

$ErrorActionPreference = 'Stop'

$SunshineExe = 'C:\Program Files\Sunshine\sunshine.exe'
if (-not (Test-Path $SunshineExe)) {
    Write-Host "[ERROR] Not found: $SunshineExe -- install Sunshine first or check the path." -ForegroundColor Red
    exit 1
}

$ruleNames = @('Sunshine TCP (WireGuard)', 'Sunshine UDP (WireGuard)')
$protocols = @('TCP', 'UDP')

for ($i = 0; $i -lt $ruleNames.Count; $i++) {
    $name = $ruleNames[$i]
    $proto = $protocols[$i]
    $exist = Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue
    if ($exist) {
        Write-Host "[SKIP] Rule already exists: $name" -ForegroundColor Yellow
        continue
    }

    New-NetFirewallRule `
        -DisplayName $name `
        -Description "Sunshine game streaming from WireGuard subnet only ($WireGuardSubnet)" `
        -Direction Inbound `
        -Action Allow `
        -Protocol $proto `
        -Program $SunshineExe `
        -RemoteAddress $WireGuardSubnet `
        -Profile Any | Out-Null

    Write-Host "[OK] Created $name ($proto, source $WireGuardSubnet)" -ForegroundColor Green
}

Write-Host ''
Write-Host '--- Sunshine rules ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'Sunshine*' -ErrorAction SilentlyContinue |
    Select-Object DisplayName, Enabled, Direction, Action |
    Format-Table -AutoSize

Write-Host '--- Rule details (verify RemoteAddress) ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'Sunshine*' -ErrorAction SilentlyContinue | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        RemoteAddress = $addr.RemoteAddress -join ','
    }
} | Format-Table -AutoSize
