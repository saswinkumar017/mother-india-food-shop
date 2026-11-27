# Implementation status

Companion to `plan.md`, `feature-map.md` and `phases.md`. This file describes the code that exists today; the other three remain the authoritative requirements.

## Built

### Web PWA (`apps/web`)

- **Landing page** — a bespoke "sweet counter" experience: WebGL hero with a custom GLSL steam/sugar-dust shader, cursor-following light, organic laddu meshes (drei `MeshDistortMaterial`), sparkle particles, a drawn kolam line motif, one kinetic variable-font headline, layered photo collage, scroll-parallax marquees, a 400vh sticky four-chapter "day at the counter" story, an interactive halwa selector, torn-paper and wave dividers, a marquee footer with an oversized wordmark, and configuration-driven festival theming. Reduced-motion users get static equivalents.
- **Public** — menu with search/category filters, product detail, offers (guest/public and regular/member), visit, install page.
- **Customer** — email + password sign up/sign in and Google OAuth through Firebase Auth (ID token sent to the API, role read from the authoritative record); demo role switcher remains for local use. Cart, preorder with pickup slot and note, account, privilege card, statement with running balance, order history.
- **Admin** — dashboard, products CRUD + availability, offers CRUD + audience, customers create/approve/revoke + ledger, order queue with status lifecycle, full/partial settlement with **server-computed** math preview and re-auth confirmation, campaign editor with preview/publish/unpublish, settings, read-only audit log. Desktop sidebar and mobile bottom navigation.
- **PWA** — `app/manifest.ts`, Serwist service worker with `/~offline` fallback, install prompt after a meaningful action, update toast without auto-reload, offline banner, cache wipe on logout. Admin pages and `/api/*` mutations are never cached.
- **API** — `/api/v1/*` on the Node runtime: health, content snapshots, catalog, server-computed prices, settlement preview, offers, me, orders, settlements, adjustments, admin CRUD, audit, reports, signed Cloudinary uploads and rate limits on order/settlement creation. Zod validation, error envelope, required `Idempotency-Key` on orders and settlements, audit rows in the same operation.
- **Operations** — `scripts/backup.mjs` exports Firestore collections to JSON; `.github/workflows/nightly-export.yml` runs it nightly and keeps the artifact for 14 days.

### Flutter Android (`apps/mobile`)

One app, role-based shell, shared `/api/v1` contract:

- Customer: email + password / Google OAuth via Firebase Auth, ID token used on write requests; durable session via `shared_preferences`. Public menu and server-computed prices, campaign, shop, own card/statement and orders are read directly from **Cloud Firestore** with offline persistence — no localhost dependency. Basket, preorder with pickup slot and note, and the privilege card.
- Admin: bottom navigation for dashboard, order queue, settlement, products and audit; drawer for offers, customers, campaigns and settings. Tables are cards; destructive actions ask for confirmation.
- `go_router` + Riverpod + Dio, `intl` money formatting, Material 3 warm theme, 44px+ targets.
- Android platform generated with `flutter create --platforms=android`; `INTERNET` permission is in the main manifest. Firebase Android app created in the project with the debug SHA-1 registered; `google-services.json` and `firebase_options.dart` are committed (public identifiers only). The debug signing config is pinned to `android/debug.keystore` (SHA-1 `59:48:8F:…:FD:56`) so every build matches the certificate registered on the Firebase Android app. Gradle otherwise generates a keystore under the current `HOME`, and Google Sign-In then fails with a generic `cancelled` error. Verify with `pwsh -File scripts/verify-signing.ps1`.
- Debug APK built with `--target-platform android-arm64` and installed on the connected device via `adb install -r`. Package: `com.motherindia.foodshop.mother_india_mobile`. Build with `--dart-define=API_BASE_URL=<deployed API>` and `--dart-define=ASSET_BASE_URL=<hosted assets>`; localhost is no longer the default. The web PWA uses relative `/api/v1` and its own browser storage — the two clients do not share role or session state.
- `flutter analyze` and `flutter test` both pass (4 tests).

### Firebase

- `firebase/firestore.rules` — deny-all client writes, own-record reads, `regular` claim gate on `content/offers_regular`.
- `firebase/firestore.indexes.json`, `firebase.json`, `.firebaserc` — emulator and deployment configuration.
- The public web config is in `apps/web/.env.local`. The service account JSON lives in the git-ignored `secrets/` folder and is picked up automatically by `src/lib/firebase/admin.ts` — it is never exposed to the client.
- Rules tests run against the Firestore emulator when available:

  ```bash
  firebase emulators:exec --only firestore --project mother-india-food-shop 'pnpm test'
  ```

  Result: **24 tests passed**.

### Tests

- Unit: money formatting and rounding, pricing (member price, audience gating, no stacking), settlement (zero/full/partial/rounding), ledger derivation and running balance.
- Lifecycle: approve → preorder → status lifecycle → charge → full settlement → zero, including idempotent replay; campaign publish/unpublish; snapshot rebuild on product change.
- Rules: static assertions plus emulator-backed tests for guest reads, member-offer gating and denied writes.
- Flutter: app renders, cart totals in paise, role headers sent to the API.
- Full gate: `pnpm lint`, `pnpm typecheck`, `pnpm test`, `pnpm build`, `flutter analyze`, `flutter test`.

## Deliberate demo adapters

- **Auth** — demo headers stand in for Firebase ID tokens in the browser. The production path is active in `src/lib/auth.ts` and will verify a real token as soon as a client signs in with Firebase Auth.
- **Store** — `src/lib/store.ts` keeps the append-only ledger and snapshots in a server-side singleton so the whole system is runnable offline. The Firestore Admin SDK is the production replacement; the API contract does not change.

## Secrets

- `secrets/*` is git-ignored. Drop the Firebase service account JSON there; `src/lib/firebase/admin.ts` discovers `firebase-adminsdk*.json` automatically. See `secrets/README.md`.
- Public Firebase web config is in `apps/web/.env.local` (also git-ignored) and is safe for the browser.

## Remaining before production launch

- Enable the **Google** sign-in provider in Firebase Console → Authentication → Sign-in method, and add the production domain to Authorized Domains. The client code is ready; this is a console setting only you can change.
- Supply service-account credentials and real Firebase web config; verify ID tokens and switch the store adapter to Firestore.
- Firestore region must be `asia-south1` before the first real write (D8).
- Cloudinary credentials — the signed-upload route exists and returns 503 until they are supplied.
- Host decision D5 (Vercel Pro vs Netlify free) and business-rule sign-off D1–D4.
- FCM push (P2, post-launch), Sentry, App Check, backup restore drill.
- Real phone/address — the reference project still has placeholders — and the FSSAI licence number.
