# Fix Sunshine firewall rules: WireGuard adapter is often categorized as Public,
# but the rules may have been created with Profile=Private, so they never applied.
# This sets the rules to Profile Any.
# Run in an ELEVATED PowerShell.

$ErrorActionPreference = 'Stop'

$rules = Get-NetFirewallRule -DisplayName 'Sunshine TCP (WireGuard)', 'Sunshine UDP (WireGuard)' -ErrorAction SilentlyContinue
if (-not $rules -or $rules.Count -eq 0) {
    Write-Host '[ERROR] Sunshine WireGuard rules not found. Run firewall-rules.ps1 first.' -ForegroundColor Red
    exit 1
}

foreach ($rule in $rules) {
    Set-NetFirewallRule -InputObject $rule -Profile Any
    Write-Host ("[OK] {0} -> Profile Any" -f $rule.DisplayName) -ForegroundColor Green
}

Write-Host ''
Write-Host '--- Verify ---' -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName 'Sunshine*' -ErrorAction SilentlyContinue | ForEach-Object {
    $pf = $_ | Get-NetFirewallProfile -ErrorAction SilentlyContinue
    $addr = $_ | Get-NetFirewallAddressFilter
    [PSCustomObject]@{
        Name = $_.DisplayName
        Profiles = if ($pf) { $pf.Profile -join ',' } else { '' }
        Remote = $addr.RemoteAddress -join ','
        Enabled = $_.Enabled
    }
} | Format-Table -AutoSize
