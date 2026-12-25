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

2. **Register the release SHA-1 on the Firebase Android app.** Google Sign-In now
   uses native Firebase Authentication on Android, so release APKs must be signed
   by a certificate registered on the `mother-india-food-shop` Android app. Add
   the fingerprint below in Firebase Console → Project settings → Your apps →
   Android app → Fingerprints. The debug build uses the pinned
   `android/debug.keystore`, whose SHA-1 is already registered.

   ```powershell
   keytool -list -v -keystore apps/mobile/android/app/release.keystore -alias mother-india
   ```

   Release builds also shrink unused resources. `res/raw/keep.xml` keeps the
   `default_web_client_id` string generated from `google-services.json`, because
   `google_sign_in` reads that resource by name at runtime. The release workflow
   fails if the built APK is missing it.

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
   reads public content from the API with bundled fallbacks, but writes
   (preorders and admin mutations) require a reachable `/api/v1`.

## Publishing

Keep the tag, the APK version and the update endpoint in step:

1. Bump `version:` in `apps/mobile/pubspec.yaml`. Use `X.Y.Z+N`, where the
   version name increases (for example `0.2.0`) and the integer build number
   always goes up (for example `+2`).
2. Set the same values in `apps/api/wrangler.jsonc`:
   `LATEST_APP_VERSION_NAME` = `X.Y.Z` and `LATEST_APP_VERSION_CODE` = `N`.
3. Update `docs/release-notes.md` for the new version.
4. Commit, then tag and push the matching version name:

   ```powershell
   git tag v0.2.0
   git push origin v0.2.0
   ```

The workflow checks that the tag, `pubspec.yaml` and the update vars in
`apps/api/wrangler.jsonc` agree, then builds a signed APK, verifies its
certificate with `apksigner`, uploads it as an artifact and attaches it to the
GitHub release. The asset is published as `app-release.apk`.

5. Once the GitHub release is live, deploy the API Worker so
   `GET /api/v1/app/version` advertises the new version. Deploy after the
   release exists, otherwise older installs would see an update whose download
   URL still points at the previous APK.

## In-app updates

The customer **Profile** page and the admin **Shop settings** page share a
single update card that calls `GET /api/v1/app/version` (public). It compares
the installed Android `versionCode` with `LATEST_APP_VERSION_CODE`:

- **Green** — installed build is the latest (or newer); no action needed.
- **Red** — a newer build exists; **Update now** downloads the `apkUrl` and
  opens the system package installer. If the phone has not allowed installs
  from this app yet, the card opens the Android unknown-apps setting first.
  If the in-app install cannot start, the card offers **Download in browser**.

The card also shows the real installed version on Profile's About tile and
dialog. The phone must be able to install the APK over the current build, so
every published APK must use the same release signing key.

On each fresh app entry (not when returning from recents), `RootGate` also
checks `GET /api/v1/app/version` once. When a newer build exists, an
**Update available** modal appears one second after the splash hands off to
the shop. It offers **Later**, which closes the modal for the current
launch without forcing an update. The modal has no persistent remind-later or
don't-show-again action, so it appears again on every fresh launch while the
old build is installed. Choosing **Update now** shows download progress, any
install notice and the browser fallback, and the modal closes automatically
once the resumed app reports the new `versionCode`. An offline or failed check
shows no modal.

A campaign with the admin **Offer popup** option opens its campaign popup on a
fresh app entry after the splash (and after any pending update modal is
resolved). It shows on the first three app opens, adds **Don't show again**
from the fourth, and remembers a dismissal per campaign; resuming from recents
never replays it.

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

All four `RELEASE_*` variables are required for release tasks. There is no
silent debug-key fallback, because a debug-signed APK cannot install in place
over a published release. For a local-only release test without the release
keystore, set `ALLOW_DEBUG_RELEASE_SIGNING=true`; never publish that APK. The
release workflow rejects an APK whose certificate SHA-1 is not
`93:36:9B:08:83:F8:6E:29:9D:EF:58:EC:05:C4:77:3E:EA:14:56:D1`.

## Debug build

The debug keystore is pinned at `apps/mobile/android/debug.keystore` and its
SHA-1 matches the Firebase Android app, so Google Sign-In works in debug
builds. Verify a debug APK with:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File apps/mobile/scripts/verify-signing.ps1
```
