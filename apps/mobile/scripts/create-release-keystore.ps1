param(
  [string] $AliasName = "mother-india",
  [string] $StorePassword = "",
  [int] $ValidityDays = 10000
)

$ErrorActionPreference = "Stop"
$keystore = Join-Path $PSScriptRoot "..\android\app\release.keystore"
$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $keytool) {
  throw "keytool was not found. Install a JDK 17 and add it to PATH."
}

if (Test-Path $keystore) {
  Write-Host "Keystore already exists: $keystore"
  if ([string]::IsNullOrEmpty($StorePassword)) {
    Write-Host "Pass -StorePassword to print its SHA-1 fingerprint."
    return
  }
} else {
  if ([string]::IsNullOrEmpty($StorePassword)) {
    $StorePassword = [Convert]::ToBase64String([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(24))
  }
  & $keytool -genkeypair -v -keystore $keystore -alias $AliasName `
    -keyalg RSA -keysize 2048 -validity $ValidityDays `
    -storepass $StorePassword -keypass $StorePassword `
    -dname "CN=Mother India Food Shop, OU=Mobile, O=Mother India Food Shop, L=Chennai, ST=Tamil Nadu, C=IN" | Out-Null
  Write-Host "Created $keystore"
}

$base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore))
Write-Host ""
Write-Host "Add these to GitHub Actions secrets:"
Write-Host "RELEASE_KEYSTORE_BASE64 = $base64"
Write-Host "RELEASE_KEY_ALIAS       = $AliasName"
Write-Host "RELEASE_STORE_PASSWORD  = $StorePassword"
Write-Host "RELEASE_KEY_PASSWORD    = $StorePassword"
Write-Host ""
Write-Host "SHA-1 (register this on the Firebase Android app):"
& $keytool -list -v -keystore $keystore -alias $AliasName -storepass $StorePassword 2>$null |
  Select-String "SHA1" | ForEach-Object { $_.Line.Trim() }
