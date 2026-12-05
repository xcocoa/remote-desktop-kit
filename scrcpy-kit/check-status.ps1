# One-shot health check for ws-scrcpy over WireGuard.
# Plain PowerShell, no elevation needed.

param(
    [string]$WireGuardIp = '10.8.0.2',
    [int]$Port = 8443,
    [string]$AdbExe = 'D:\mumu\MuMu Player 12\nx_main\adb.exe'
)

$ErrorActionPreference = 'Continue'

Write-Host '--- WireGuard tunnel ---' -ForegroundColor Cyan
& 'C:\Program Files\WireGuard\wg.exe' show 2>&1 |
    Select-String 'interface|peer|endpoint|allowed ips|latest handshake|persistent keepalive'

Write-Host '--- Scheduled task ---' -ForegroundColor Cyan
Get-ScheduledTask -TaskName 'ws-scrcpy' -ErrorAction SilentlyContinue |
    Select-Object TaskName, State | Format-Table -AutoSize

Write-Host '--- Listening port ---' -ForegroundColor Cyan
Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue |
    Format-Table -AutoSize LocalAddress, LocalPort, OwningProcess

Write-Host '--- Firewall rules ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'ws-scrcpy*' -ErrorAction SilentlyContinue | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        Action = $_.Action
        RemoteAddress = $addr.RemoteAddress -join ','
    }
} | Format-Table -AutoSize

Write-Host '--- ADB devices ---' -ForegroundColor Cyan
if (Test-Path $AdbExe) { & $AdbExe devices } else { Write-Host "[WARN] adb not found: $AdbExe" -ForegroundColor Yellow }

Write-Host '--- HTTPS ---' -ForegroundColor Cyan
# curl -k tolerates the intentionally self-signed cert.
$curl = Join-Path $env:SystemRoot 'System32\curl.exe'
if (-not (Test-Path $curl)) {
    Write-Host '[WARN] curl.exe not found, skipping HTTPS check' -ForegroundColor Yellow
} else {
    $code = & $curl -sk --max-time 5 -o NUL -w '%{http_code}' "https://${WireGuardIp}:$Port/"
    if ($code -eq '200') {
        Write-Host "[OK] https://${WireGuardIp}:$Port/ -> 200" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] https://${WireGuardIp}:$Port/ -> $code" -ForegroundColor Red
    }
}
