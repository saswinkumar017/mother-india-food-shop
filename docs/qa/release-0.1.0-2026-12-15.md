# Release 0.1.0 verification — 2026-12-15

First public Android build, published from GitHub Actions.

## Artifacts

| Item | Value |
| --- | --- |
| Tag / release | `v0.1.0` — <https://github.com/saswinkumar017/mother-india-food-shop/releases/tag/v0.1.0> |
| Workflow run | <https://github.com/saswinkumar017/mother-india-food-shop/actions/runs/49522608078> |
| Asset | `app-release.apk` (66,172,807 bytes) |
| SHA-256 | `b50da1a4d46fc1f90072aae635ab81dbc4625193e36fa238116b7c3a2391ca69` |
| Download URL | <https://github.com/saswinkumar017/mother-india-food-shop/releases/latest/download/app-release.apk> |

The download URL was fetched end to end; the saved file matched the release
digest and the APK verified as described below.

## Signature

`apksigner verify --print-certs` (Android SDK build-tools 36.1.0):

```
Verifies
Verified using v2 scheme (APK Signature Scheme v2): true
Number of signers: 1
Signer #1 certificate DN: CN=Mother India Food Shop, OU=Mobile, O=Mother India Food Shop, L=Tiruchirappalli, ST=Tamil Nadu, C=IN
Signer #1 certificate SHA-1 digest: 93369b0883f86e299def58ec05c4773eea1456d1
```

The SHA-1 matches the generated release keystore (`93:36:9B:08:83:F8:6E:29:
9D:EF:58:EC:05:C4:77:3E:EA:14:56:D1`), so this is not the debug key.

## Manifest

```
package: com.motherindia.foodshop.mother_india_mobile
versionName: 0.1.0  versionCode: 1
minSdkVersion: 24  targetSdkVersion: 36
application-label: Mother India
native-code: arm64-v8a, armeabi-v7a, x86_64
```

The release binary contains `mother-india-api-dev.robertgill1604.workers.dev`
and does not contain `api.motherindia.shop`, confirming the workflow variable
was applied at build time.

## Website

`/app` was rendered from the production build at 1440 px and 390 px. Both
widths show **Download APK** and **Release notes** with the expected GitHub
URLs and no horizontal overflow.

## Not verified

The APK was not launched on a device or emulator in this environment. Flutter
is not installed locally, and the available Android 36.1 emulator did not
complete boot under WHPX within 15 minutes. Customer and admin journeys were
previously exercised on the debug build; this release differs only in signing
and the baked-in API base. Install the downloaded APK on a physical device
before announcing the release widely.
