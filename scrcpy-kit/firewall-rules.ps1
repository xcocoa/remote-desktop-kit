# Restrict ws-scrcpy's HTTPS port to the WireGuard subnet.
# ws-scrcpy has NO built-in authorization, and Windows may already have broad
# "Node.js JavaScript Runtime" allow rules. An explicit Block rule for the LAN
# overrides those, leaving only authenticated WireGuard peers able to connect.
# Run in an ELEVATED PowerShell (as Administrator).

param(
    [int]$Port = 8443,
    [string]$WireGuardSubnet = '10.8.0.0/24',
    [string]$LanSubnet = '192.168.1.0/24'
)

$ErrorActionPreference = 'Stop'

$blockName = 'ws-scrcpy block LAN'
$allowName = 'ws-scrcpy HTTPS (WireGuard)'

$block = Get-NetFirewallRule -DisplayName $blockName -ErrorAction SilentlyContinue
if (-not $block) {
    New-NetFirewallRule -DisplayName $blockName -Direction Inbound -Action Block `
        -Protocol TCP -LocalPort $Port -RemoteAddress $LanSubnet -Profile Any | Out-Null
    Write-Host "[OK] Created $blockName ($LanSubnet)" -ForegroundColor Green
} else {
    Write-Host "[SKIP] Rule already exists: $blockName" -ForegroundColor Yellow
}

$allow = Get-NetFirewallRule -DisplayName $allowName -ErrorAction SilentlyContinue
if (-not $allow) {
    New-NetFirewallRule -DisplayName $allowName -Direction Inbound -Action Allow `
        -Protocol TCP -LocalPort $Port -RemoteAddress $WireGuardSubnet -Profile Any | Out-Null
    Write-Host "[OK] Created $allowName ($WireGuardSubnet)" -ForegroundColor Green
} else {
    Write-Host "[SKIP] Rule already exists: $allowName" -ForegroundColor Yellow
}

Write-Host ''
Write-Host '--- ws-scrcpy rules ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'ws-scrcpy*' | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter
    $portFilter = $_ | Get-NetFirewallPortFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        Enabled = $_.Enabled
        Action = $_.Action
        Port = $portFilter.LocalPort
        RemoteAddress = $addr.RemoteAddress -join ','
    }
} | Format-Table -AutoSize
