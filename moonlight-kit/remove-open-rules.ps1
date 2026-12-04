# Remove overly-broad "Sunshine" firewall rules created by the MSI installer.
# Those rules allow TCP+UDP from ANY remote address (public exposure).
# Keep only scoped rules such as WireGuard (10.8.0.0/24) and LAN (192.168.1.0/24).
# Run in an ELEVATED PowerShell.

$ErrorActionPreference = 'Stop'

$candidates = Get-NetFirewallRule -DisplayName 'Sunshine' -ErrorAction SilentlyContinue
if (-not $candidates) {
    Write-Host '[INFO] No rules named exactly "Sunshine" found. Nothing to do.'
} else {
    $targets = @()
    foreach ($rule in $candidates) {
        $addr = $rule | Get-NetFirewallAddressFilter
        $addresses = $addr.RemoteAddress -join ','
        Write-Host ("[FOUND] {0} | Enabled={1} | RemoteAddress={2}" -f $rule.DisplayName, $rule.Enabled, $addresses)
        if ($addr.RemoteAddress -contains 'Any' -or $addresses -match 'Any') {
            $targets += $rule
        }
    }

    if ($targets.Count -eq 0) {
        Write-Host '[INFO] None of the "Sunshine" rules have RemoteAddress=Any. Nothing to remove.'
    } else {
        foreach ($rule in $targets) {
            Remove-NetFirewallRule -InputObject $rule
            Write-Host ("[REMOVED] {0}" -f $rule.DisplayName) -ForegroundColor Green
        }
    }
}

Write-Host ''
Write-Host '--- Remaining Sunshine rules ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'Sunshine*' -ErrorAction SilentlyContinue | ForEach-Object {
    $addr = $_ | Get-NetFirewallAddressFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        RemoteAddress = $addr.RemoteAddress -join ','
        Enabled = $_.Enabled
    }
} | Format-Table -AutoSize
