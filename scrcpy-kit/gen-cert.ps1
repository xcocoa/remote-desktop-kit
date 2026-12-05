# Generate a self-signed certificate for ws-scrcpy HTTPS.
# iOS Safari only opens WebCodecs in a secure context, so HTTPS is mandatory.
# The IP SAN must contain the WireGuard IP the phone will use.
# Run in an ELEVATED PowerShell (as Administrator) if openssl is not writable.

param(
    [string]$OpenSsl = 'C:\Users\46269\Git\usr\bin\openssl.exe',
    [string]$CertDir = 'D:\ws-scrcpy\certs',
    [string]$WireGuardIp = '10.8.0.2',
    [int]$Days = 730
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $OpenSsl)) {
    Write-Host "[ERROR] openssl not found: $OpenSsl" -ForegroundColor Red
    exit 1
}
New-Item -ItemType Directory -Force -Path $CertDir | Out-Null
$cert = Join-Path $CertDir 'cert.pem'
$key = Join-Path $CertDir 'key.pem'

& $OpenSsl req -x509 -newkey rsa:2048 -nodes `
    -keyout $key -out $cert -days $Days `
    -subj "/CN=$WireGuardIp" `
    -addext "subjectAltName=IP:$WireGuardIp,IP:127.0.0.1,DNS:localhost"

Write-Host ''
Write-Host "[OK] cert: $cert" -ForegroundColor Green
Write-Host "[OK] key : $key  (keep private, never commit)" -ForegroundColor Green
& $OpenSsl x509 -in $cert -noout -subject -ext subjectAltName
