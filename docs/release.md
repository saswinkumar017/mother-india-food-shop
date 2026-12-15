# Mother India Food Shop — Android release

The APK is built and signed in GitHub Actions by `.github/workflows/release.yml`.
Pushing a tag such as `v0.1.0` publishes a GitHub release with the signed APK.

## One-time setup

1. **Create an upload keystore** (once; keep the file private):

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File apps/mobile/scripts/create-release-keystore.ps1
   ```

   The script writes `apps/mobile/android/app/release.keystore` (git-ignored)
   and prints the base64 value and passwords. Store them somewhere safe.

2. **Register the release SHA-1 only if native Google Sign-In is added.** The
   current Supabase OAuth flow completes in the browser, so it does not depend
   on the APK certificate. A future native Firebase/Google Sign-In build would
   need the fingerprint below in Firebase Console → Project settings → Your
   apps → Android app → Fingerprints.

   ```powershell
   keytool -list -v -keystore apps/mobile/android/app/release.keystore -alias mother-india
   ```

3. **Add repository secrets and variables** (Settings → Secrets and variables → Actions):

   | Name | Kind | Value |
   | --- | --- | --- |
   | `RELEASE_KEYSTORE_BASE64` | Secret | base64 output of the keystore |
   | `RELEASE_STORE_PASSWORD` | Secret | store password |
   | `RELEASE_KEY_ALIAS` | Secret | `mother-india` |
   | `RELEASE_KEY_PASSWORD` | Secret | key password |
   | `API_BASE_URL` | Variable | `https://mother-india-api-dev.robertgill1604.workers.dev/api/v1` (the workflow default; switch to the production hostname once it resolves) |
   | `ASSET_BASE_URL` | Variable | Leave unset. Menu photography ships inside the APK. |

4. **Deploy the API and PWA host** before distributing the APK. The Flutter app
   reads public content from Firestore with bundled fallbacks, but writes
   (preorders, settlements, admin mutations) require a reachable `/api/v1`.

## Publishing

```powershell
git tag v0.1.0
git push origin v0.1.0
```

The workflow builds a signed APK, verifies its certificate with `apksigner`,
uploads it as an artifact and attaches it to the GitHub release. Release notes
live in `docs/release-notes.md`; update them for each version.

## Download link

The public site's **Get the app** card points at the latest release:

```
https://github.com/saswinkumar017/mother-india-food-shop/releases/latest/download/app-release.apk
```

Keep the asset name `app-release.apk` so that URL stays stable.

## Verify a downloaded APK

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.1.0\apksigner.bat" verify --print-certs app-release.apk
```

The expected certificate SHA-1 is
`93:36:9B:08:83:F8:6E:29:9D:EF:58:EC:05:C4:77:3E:EA:14:56:D1`. The first
published build and its digests are recorded in
`docs/qa/release-0.1.0-2026-12-15.md`.

## Local signed build

```powershell
$env:RELEASE_STORE_FILE = (Resolve-Path 'apps\mobile\android\app\release.keystore')
$env:RELEASE_STORE_PASSWORD = '…'
$env:RELEASE_KEY_ALIAS = 'mother-india'
$env:RELEASE_KEY_PASSWORD = '…'
cd apps/mobile
flutter build apk --release
```

Without these variables, release builds fall back to the pinned debug key so
local development keeps working. Never publish that APK.

## Debug build

The debug keystore is pinned at `apps/mobile/android/debug.keystore` and its
SHA-1 matches the Firebase Android app, so Google Sign-In works in debug
builds. Verify a debug APK with:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File apps/mobile/scripts/verify-signing.ps1
```
