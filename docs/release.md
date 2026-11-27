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

2. **Register the release SHA-1 in Firebase.** The debug certificate is already
   registered; a release keystore has a different SHA-1 and Google Sign-In will
   silently cancel without it.

   ```powershell
   keytool -list -v -keystore apps/mobile/android/app/release.keystore -alias mother-india
   ```

   Copy the SHA-1 into Firebase Console → Project settings → Your apps →
   Android app → Fingerprints.

3. **Add repository secrets and variables** (Settings → Secrets and variables → Actions):

   | Name | Kind | Value |
   | --- | --- | --- |
   | `RELEASE_KEYSTORE_BASE64` | Secret | base64 output of the keystore |
   | `RELEASE_STORE_PASSWORD` | Secret | store password |
   | `RELEASE_KEY_ALIAS` | Secret | `mother-india` |
   | `RELEASE_KEY_PASSWORD` | Secret | key password |
   | `API_BASE_URL` | Variable | `https://api.motherindia.shop/api/v1` |
   | `ASSET_BASE_URL` | Variable | `https://mother-india-food-shop.web.app` |

4. **Deploy the API and PWA host** before distributing the APK. The Flutter app
   reads public content from Firestore with bundled fallbacks, but writes
   (preorders, settlements, admin mutations) require a reachable `/api/v1`.

## Publishing

```powershell
git tag v0.1.0
git push origin v0.1.0
```

The workflow builds a signed APK, prints its SHA-1 in the job log, uploads it
as an artifact and attaches it to the GitHub release. Release notes live in
`docs/release-notes.md`; update them for each version.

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
