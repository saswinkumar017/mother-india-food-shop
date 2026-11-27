# Verifies that the debug APK is signed with the certificate registered on the
# Firebase Android app. When they differ, Google Sign-In fails with a generic
# "cancelled" error because Credential Manager cannot match the app.
#
# Usage: pwsh -File scripts/verify-signing.ps1

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$apk = Join-Path $root "build\app\outputs\flutter-apk\app-debug.apk"
$googleServices = Join-Path $root "android\app\google-services.json"

if (-not (Test-Path $apk)) { throw "APK not found at $apk. Build it first." }
if (-not (Test-Path $googleServices)) { throw "google-services.json not found at $googleServices." }

$registered = (Get-Content $googleServices -Raw | ConvertFrom-Json).client |
  ForEach-Object { $_.oauth_client } |
  Where-Object { $_.android_info.certificate_hash } |
  ForEach-Object { $_.android_info.certificate_hash } |
  Select-Object -First 1

if (-not $registered) { throw "No Android certificate_hash found in google-services.json." }

$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME }
       elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT }
       else { Join-Path $env:LOCALAPPDATA "Android\Sdk" }

$apksigner = Get-ChildItem (Join-Path $sdk "build-tools") -Directory |
  Sort-Object Name -Descending |
  ForEach-Object { Join-Path $_.FullName "apksigner.bat" } |
  Where-Object { Test-Path $_ } |
  Select-Object -First 1

if (-not $apksigner) { throw "apksigner not found under $sdk\build-tools." }

$line = & $apksigner verify --print-certs $apk | Select-String -Pattern "SHA-1 digest:" | Select-Object -First 1
if (-not $line) { throw "Could not read the APK signing certificate." }

$actual = ($line.ToString() -split ":\s*")[-1].Trim()

if ($actual -ne $registered) {
  Write-Error "APK certificate $actual does not match the Firebase Android app ($registered). Google Sign-In will fail."
  exit 1
}

Write-Host "OK: APK certificate matches the Firebase Android app ($actual)."
