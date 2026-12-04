# Read-only status check for Sunshine + Moonlight host.
# Safe to run in a normal PowerShell; firewall cmdlets may require admin rights.

$ErrorActionPreference = 'Continue'

Write-Host '=== Sunshine process ===' -ForegroundColor Cyan
$procs = Get-Process sunshine -ErrorAction SilentlyContinue
if ($procs) {
    $procs | Select-Object Id, SessionId, StartTime, Path | Format-Table -AutoSize
} else {
    Write-Host '[WARN] sunshine.exe is not running.' -ForegroundColor Yellow
}

Write-Host ''
Write-Host '=== Sunshine service ===' -ForegroundColor Cyan
$svc = Get-Service SunshineService -ErrorAction SilentlyContinue
if ($svc) {
    $svc | Select-Object Name, Status, StartType | Format-Table -AutoSize
} else {
    Write-Host '[INFO] SunshineService is not installed or not visible.'
}

Write-Host ''
Write-Host '=== Current PowerShell session ===' -ForegroundColor Cyan
(Get-Process -Id $PID) | Select-Object Id, SessionId | Format-Table -AutoSize

Write-Host ''
Write-Host '=== Sunshine firewall rules ===' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'Sunshine*' -ErrorAction SilentlyContinue | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter -ErrorAction SilentlyContinue
    $pf = $_ | Get-NetFirewallProfile -ErrorAction SilentlyContinue
    [PSCustomObject]@{
        Name = $_.DisplayName
        Enabled = $_.Enabled
        Profiles = if ($pf) { $pf.Profile -join ',' } else { '' }
        Remote = if ($addr) { $addr.RemoteAddress -join ',' } else { '' }
    }
} | Format-Table -AutoSize

Write-Host ''
Write-Host '=== Relevant IPv4 addresses ===' -ForegroundColor Cyan
Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -like '10.8.0.*' -or $_.IPAddress -like '192.168.*' } |
    ForEach-Object {
        $iface = Get-NetIPInterface -InterfaceIndex $_.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            Alias = $_.InterfaceAlias
            IPAddress = $_.IPAddress
            Metric = if ($iface) { $iface.InterfaceMetric } else { $null }
        }
    } | Format-Table -AutoSize

Write-Host ''
Write-Host '=== WireGuard route ===' -ForegroundColor Cyan
Get-NetRoute -DestinationPrefix '10.8.0.0/24' -ErrorAction SilentlyContinue |
    Select-Object InterfaceIndex, NextHop, RouteMetric, InterfaceMetric |
    Format-Table -AutoSize

Write-Host ''
Write-Host '=== Sunshine log tail ===' -ForegroundColor Cyan
$log = Join-Path $env:ProgramFiles 'Sunshine\config\sunshine.log'
if (Test-Path $log) {
    Write-Host "Log: $log"
    Get-Content -Path $log -Tail 40
} else {
    Write-Host "[INFO] Log not found at: $log"
}

Write-Host ''
Write-Host 'Done.'
