# Download a pinned Sunshine Windows MSI and verify its SHA256.
# Run in a normal PowerShell; administrator rights are NOT required for download.

$ErrorActionPreference = 'Stop'

$Version = 'v2026.914.233613'
$Asset = 'Sunshine-AMD64-installer.msi'
$ExpectedSha256 = '1d7fed8beecd5889dc7ff14cf9f42d6d38f37c3066c13c6c2a5f4e91847e0ccf'
$OutFile = Join-Path $PSScriptRoot $Asset

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if (Test-Path $OutFile) {
    $existingHash = (Get-FileHash -Path $OutFile -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($existingHash -eq $ExpectedSha256) {
        Write-Host "[SKIP] Already downloaded and verified: $OutFile" -ForegroundColor Green
        exit 0
    }
    Write-Host '[WARN] Existing file hash mismatch. Removing it.' -ForegroundColor Yellow
    Remove-Item -Path $OutFile -Force
}

$urls = @(
    "https://github.com/LizardByte/Sunshine/releases/download/$Version/$Asset",
    "https://ghfast.top/https://github.com/LizardByte/Sunshine/releases/download/$Version/$Asset"
)

$downloaded = $false
foreach ($url in $urls) {
    try {
        Write-Host "[DOWNLOAD] $url" -ForegroundColor Cyan
        Invoke-WebRequest -Uri $url -OutFile $OutFile -UseBasicParsing -TimeoutSec 300
        $downloaded = $true
        break
    } catch {
        Write-Host "[FAIL] $url" -ForegroundColor Yellow
        Write-Host $_.Exception.Message -ForegroundColor Yellow
        Remove-Item -Path $OutFile -Force -ErrorAction SilentlyContinue
    }
}

if (-not $downloaded) {
    throw 'Download failed from all configured URLs.'
}

$actualHash = (Get-FileHash -Path $OutFile -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualHash -ne $ExpectedSha256) {
    Remove-Item -Path $OutFile -Force -ErrorAction SilentlyContinue
    throw "SHA256 mismatch. Expected $ExpectedSha256 but got $actualHash"
}

Write-Host ''
Write-Host '[OK] Download verified.' -ForegroundColor Green
Write-Host "File: $OutFile" -ForegroundColor Green
Write-Host "SHA256: $actualHash" -ForegroundColor Green
