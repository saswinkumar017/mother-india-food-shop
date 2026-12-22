# Implementation status

Historical implementation notes for the original Firebase build. The [product plan](./plan.md), [feature map](./feature-map.md) and [phase exits](./phases.md) remain the requirements. Recorded checks and “Built” entries are snapshots, not current verification. For migration planning, use the [review draft](./plans/firebase-migration/draft.md), which reconciles these notes with the code.

> **Current product update (19 Dec 2026):** Customer privileges were removed from API, web and Android. Every signed-in customer now has identical access: one product price, every active offer and campaign section, preorders paid at the counter, order history and the notification center. Privilege cards, credit balances, ledgers, statements, settlements, adjustments, member pricing, regular-only offers and account approval queues were deleted (migration `0005_remove_privileges.sql`). New sign-ups become active customers immediately; admins can deactivate or reactivate accounts. Notification center and Android FCM push are implemented; iOS/APNs is unverified. Statements below describe the original baseline unless marked current.

## Built

### Web PWA (`apps/web`)

- **Landing page** — a bespoke "sweet counter" experience: WebGL hero with a custom GLSL steam/sugar-dust shader, cursor-following light, organic laddu meshes (drei `MeshDistortMaterial`), sparkle particles, a drawn kolam line motif, one kinetic variable-font headline, layered photo collage, scroll-parallax marquees, a 400vh sticky four-chapter "day at the counter" story, an interactive halwa selector, torn-paper and wave dividers, a marquee footer with an oversized wordmark, and configuration-driven festival theming. Reduced-motion users get static equivalents.
- **Public** — menu with search/category filters, product detail, offers (all active offers for everyone), visit, install page.
- **Customer** — email + password sign up/sign in and Google OAuth through Firebase Auth (ID token sent to the API, role read from the authoritative record); demo role switcher remains for local use. Cart, preorder with pickup slot and note (pay at the counter), account, order history and notification center.
- **Admin** — dashboard (today's orders/revenue, active customers), products CRUD + availability, offers CRUD + scheduling, customers create/deactivate/reactivate, order queue with status lifecycle, campaign editor with publish/unpublish, notification composer with delivery outcomes, shop settings, read-only audit log. Desktop sidebar and mobile bottom navigation.
- **PWA** — `app/manifest.ts`, Serwist service worker with `/~offline` fallback, install prompt after a meaningful action, update toast without auto-reload, offline banner, cache wipe on logout. Admin pages and `/api/*` mutations are never cached.
- **API** — `/api/v1/*` on the Node runtime: health, content snapshots, catalog, server-computed prices, offers, me, orders, notifications, device tokens, admin CRUD, notifications, audit, reports, signed Cloudinary uploads and rate limits. Zod validation, error envelope, required `Idempotency-Key` on orders, audit rows in the same operation. FCM HTTP v1 push delivery with per-device outcomes.
- **Operations** — `scripts/backup.mjs` exports Firestore collections to JSON; `.github/workflows/nightly-export.yml` runs it nightly and keeps the artifact for 14 days.

### Flutter Android (`apps/mobile`)

One app, role-based shell, shared `/api/v1` contract:

- Customer: email + password / Google OAuth via Firebase Auth, ID token used on write requests; durable session via `shared_preferences`. Public menu and server-set prices, campaigns, shared offers, shop info, order history and notification center with Android FCM push. Basket, preorder with pickup slot and note, and pay-at-counter collection.
- Admin: bottom navigation for dashboard, order queue, catalogue and a More hub (offers, customers, campaigns, notifications, audit, settings). Destructive actions ask for confirmation.
- `go_router` + Riverpod + Dio, `intl` money formatting, Material 3 warm theme, 44px+ targets.
- Android platform generated with `flutter create --platforms=android`; `INTERNET` permission is in the main manifest. Firebase Android app created in the project with the debug SHA-1 registered; `google-services.json` and `firebase_options.dart` are committed (public identifiers only). The debug signing config is pinned to `android/debug.keystore` (SHA-1 `59:48:8F:…:FD:56`) so every build matches the certificate registered on the Firebase Android app. Gradle otherwise generates a keystore under the current `HOME`, and Google Sign-In then fails with a generic `cancelled` error. Verify with `pwsh -File scripts/verify-signing.ps1`.
- Debug APK built with `--target-platform android-arm64` and installed on the connected device via `adb install -r`. Package: `com.motherindia.foodshop.mother_india_mobile`. The app defaults to the deployed dev Worker (`https://mother-india-api-dev.robertgill1604.workers.dev/api/v1`) and Firebase Authentication; override with `--dart-define=API_BASE_URL=<local or staging API>` and `--dart-define=ASSET_BASE_URL=<hosted assets>` only when needed. The web PWA uses relative `/api/v1` (proxied to the Worker by Next.js) and its own browser storage — the two clients do not share role or session state.
- `flutter analyze` and `flutter test` both pass (4 tests).

### Firebase

- `firebase/firestore.rules` — deny-all client writes, own-record reads, `regular` claim gate on `content/offers_regular`.
- `firebase/firestore.indexes.json`, `firebase.json`, `.firebaserc` — emulator and deployment configuration.
- The public web config is in `apps/web/.env.local` and the Vercel project environment. The Firebase service account JSON lives in the git-ignored `secrets/` folder and is used server-side by the Worker for FCM push — it is never exposed to the client.
- Rules tests run against the Firestore emulator when available:

  ```bash
  firebase emulators:exec --only firestore --project mother-india-food-shop 'pnpm test'
  ```

  Result: **24 tests passed**.

### Tests

- Unit: money formatting and rounding, pricing (single public price, offers, no stacking), idempotency and notifications.
- Lifecycle: sign-up active immediately → preorder → status lifecycle → complete at counter, including idempotent replay; campaign publish/unpublish; snapshot rebuild on product change.
- Rules: static assertions plus emulator-backed tests for guest reads and denied writes.
- Flutter: app renders, signed-out landing opens auth, cart totals in paise, role headers sent to the API, notification permissions and push routing.
- The Google lightweight-auth call was removed from app startup: on some Android builds it opened an account chooser over an already-restored Firebase session. Firebase session restore alone keeps the user signed in.
- Full gate: `pnpm lint`, `pnpm typecheck`, `pnpm test`, `pnpm build`, `flutter analyze`, `flutter test`.

## Deliberate demo adapters

- **Auth** — demo headers stand in for Firebase ID tokens in the browser. The production path is active in `src/lib/auth.ts` and will verify a real token as soon as a client signs in with Firebase Auth.
- **Store** — `src/lib/store.ts` keeps the append-only ledger and snapshots in a server-side singleton so the whole system is runnable offline. The Firestore Admin SDK is the production replacement; the API contract does not change.

## Secrets

- `secrets/*` is git-ignored. Drop the Firebase service account JSON there; `src/lib/firebase/admin.ts` discovers `firebase-adminsdk*.json` automatically. See `secrets/README.md`.
- Public Firebase web config is in `apps/web/.env.local` (also git-ignored) and is safe for the browser.

## Mobile UI/UX overhaul (current)

- Root-level auth gate: a signed-out visitor sees an animated shopfront landing page (rotating kolam, steam lines, marquee); the catalogue and admin tools are unreachable until Firebase Auth returns a session.
- Auth page rebuilt with the brand split-header, mode switch, password visibility, forgot-password, accessible Google button and inline error states.
- Customer shell: Home / Menu / Orders / Profile, with pull-to-refresh, search and category chips, hero product transitions, bottom sheets, quantity steppers, swipe-to-dismiss basket lines with Undo, pickup-slot sheet, empty/loading/error states and Android back handling.
- Distinct admin shell: maroon command bar, its own bottom navigation (Dashboard / Orders / Catalogue / More) and a tools hub for Offers, Customers, Campaigns, Notifications, Audit, Settings, customer view and sign-out. The top-right icon is now Sign out; customer view is a labelled tile in More. Dashboard shows today's orders/revenue and active customers. Catalogue supports adding, deleting and toggling products.
- Feature parity screens added to Android: Offers (all active offers from the API), Visit (hours, address, call, map, WhatsApp), Profile (role, Tamil toggle, about, admin entry), account/order history, notification center and opt-in phone alerts.
- Bundled catalogue seed (`assets/seed/*.json`) and product photography with a unified warm crop/scrim, so the menu renders offline and before Firestore provisioning.
- Offline seed exporter: `node apps/web/scripts/export-mobile-seed.mjs`.

## Web UI with Astryx (current)

- `@astryxdesign/core` and `@astryxdesign/theme-neutral` installed; theme module generated at `apps/web/src/astryx-themes.ts`.
- The landing hero now includes a tappable "fresh through the day" batch clock (6 AM halwa, 9 AM bread, 4 PM savouries, 7 PM sweets) with a rotating dial; the Android home carries the same story as a compact time-chip strip.
- The sign-in page is built from Astryx's `login-split` template (VStack/HStack/Grid/Center/Card/Section/Text/TextInput/Button/Divider/Link) with the bakery's maroon, marigold and cream palette, validated Tamil copy, demo role switcher preserved and responsive columns.
- The admin dashboard uses Astryx layout/metric/row components and the same theme. The customer offers board and account view are also Astryx-built (VStack/HStack/Grid/Card/Section/Heading/Text/Button/Spinner), with rows for orders. CSS and the theme are scoped to the `/login`, `/admin` and `/offers` layouts so the bespoke landing page keeps its own design.
- Gate after this work: `pnpm lint`, `pnpm typecheck`, `pnpm test` (26 passed, 2 skipped), `pnpm build`, `flutter analyze`, `flutter test` (11 passed). The debug APK was installed on the connected device with `adb install -r` and the signed-in customer shell was verified by screenshot.

## Release preparation

- Repository initialised with `git init` and a single baseline commit.
- `.gitignore` excludes `secrets/`, `.env*`, build outputs, generated service workers, caches and release keystores.
- `.github/workflows/release.yml` builds, signs and publishes the APK on a `v*` tag; `docs/release.md` and `docs/release-notes.md` document setup and publishing. `apps/mobile/scripts/create-release-keystore.ps1` generates an upload key and prints the base64 secret plus its Firebase SHA-1.

### Product imagery

The built-in image generator failed with `Invalid credential`, so product photos are being created one at a time in Gemini through Chrome (as requested). Each image uses the same prompt frame — a single portion on a dark maroon ceramic plate over warm cream linen, soft left-side studio daylight, shallow depth of field, no text/hands/packaging, square composition — and is resized to 1024×1024 JPEG after download.

Eighteen generated photos now cover every previously generic product group: breads (`bread-loaf`, `wheat-bread`), coconut/khoa/jam buns, butter biscuits, all cake varieties (`chocolate-cake`, `white-cake`, `red-velvet-cake`), rusk and bread crumbs, veg/egg puffs, pepper and omum sev, jangiri, chandrakala and all five flavoured milks (`rose-milk`, `pista-milk`, `vanilla-milk`, `chocolate-milk`, `badam-milk`). Every image uses the same prompt frame — single portion, dark maroon ceramic plate, warm cream linen, soft left-side studio daylight, square, no text/hands/packaging — and is resized to 1024×1024 JPEG.

All mappings live in `menu-from-sheets.ts`, `bundledImages` and the exported mobile seed. The remaining 19 real counter photographs continue to serve mysore pak, laddu, halwa, murukku, mixture, pakoda, cookies and shop/hero imagery with the same warm crop/scrim treatment.

## Original Firebase launch follow-ups (historical, not a migration backlog)

- Enable the **Google** sign-in provider in Firebase Console → Authentication → Sign-in method, and add the production domain to Authorized Domains. The client code is ready; this is a console setting only you can change.
- Supply service-account credentials and real Firebase web config; verify ID tokens and switch the store adapter to Firestore.
- Firestore `(default)` database was created and seeded with `node apps/web/scripts/sync-firestore.mjs`. Verified in Firestore: `content/menu` now carries all generated product image URLs, and `users/3zlfpzdEKlP5Va6rtaiHwcvm8w13` holds the seeded member.
- A static admin was configured in the Firebase console: `users/3zlfpzdEKlP5Va6rtaiHwcvm8w13` (`dummy.tester@example.com`) now has `role: "admin"`.
- Password **and Google** sign-ins now create their Firestore user record through `POST /api/v1/auth/provision`. The API verifies the Firebase ID token and writes `users/{uid}` server-side; both clients call it after auth. Existing records are merged so role and active status are never reset. This closes the gap where OAuth users authenticated but never appeared in the `users` collection. The Flutter client retries provisioning and uses the role returned by the server, so an admin is never demoted by a stale custom claim.
- Session resolution in `/api/v1/me` now reads the authoritative role and name from Firestore (falling back to the in-memory store), and an admin no longer requires the customer active flag. The admin account no longer appears as a regular customer on the web. Use that login to exercise admin tooling. **The console reports the database location as `nam5`, not the documented `asia-south1`; this needs a decision before production launch.**
- Cloudinary credentials — the signed-upload route exists and returns 503 until they are supplied.
- Host decision D5 (Vercel Pro vs Netlify free) and business-rule sign-off D1–D4.
- FCM push (P2, post-launch), Sentry, App Check, backup restore drill.
- Real phone/address — the reference project still has placeholders — and the FSSAI licence number.
