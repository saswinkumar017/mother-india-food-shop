# Firebase Auth migration — 2026-12-21

Migration of Worker, web and Android authentication from Supabase Auth to
Firebase Authentication. D1 schema, routes and business logic were left
unchanged beyond auth needs; the owner-approved coordinated deployment of the
dev Worker, remote dev D1 migrations and Vercel production web is recorded
below. No commits or pushes, paid services, real customer messages or UPI
actions were performed. Owner-approved console/deployment changes were limited
to the Firebase Auth authorized-domain entry, remote D1 migrations, Worker
deployment and Vercel environment/deploy recorded here.

## What changed

- **Worker (`apps/api`)** — verifies Firebase RS256 ID tokens against Google's
  secure-token JWKS (cached, one refresh on an unknown `kid`), with issuer
  `https://securetoken.google.com/<FIREBASE_PROJECT_ID>`, audience
  `FIREBASE_PROJECT_ID`, `exp`/`iat`/`nbf`/`sub` checks, and `FIREBASE_PROJECT_ID`
  in `wrangler.jsonc`. Fresh-auth actions accept `auth_time` only for
  `firebase.sign_in_provider` values `password` and `google.com`. Provisioning,
  D1 role lookup, guest fallback and the local-only `ALLOW_DEV_AUTH` path remain.
- **Web (`apps/web`)** — `@supabase/supabase-js` and `src/lib/supabase.ts`
  removed; modular `firebase` client added in `src/lib/firebase.ts` reading
  `NEXT_PUBLIC_FIREBASE_*`. `session-provider.tsx` handles email/password,
  sign-up (display name, verification email, refreshed token), Google popup,
  sign-out cache wipe, `/me` role fetch, a fresh `getIdToken()` per API request,
  401 force-refresh/replay with the same `Idempotency-Key`, and the idempotency
  header. `.env.example` and git-ignored `.env.local` carry the public web config.
  `auth-url.ts` retains only `accountRedirectUrl` after dropping Supabase
  fragment cleanup.
- **Android (`apps/mobile`)** — `supabase_flutter` removed; `firebase_auth` and
  `google_sign_in` added, `google-services.json` already configured with the
  pinned debug keystore SHA-1. `supabase_config.dart` replaced by
  `firebase_config.dart` and `main.dart` initializes Firebase before auth.
  `auth_service.dart` ports sign-up/sign-in/reset/Google credential exchange,
  token access/force-refresh, role refresh, cache/chat clearing, persisted
  account fields, `beforeSignOut`, and error-code mapping. `push_service.dart`
  uses the shared Firebase init. The Supabase OAuth callback intent-filter was
  removed from `AndroidManifest.xml`.
- **Docs** — `secrets/README.md` updated to Firebase credentials/FCM push;
  `docs/release.md` release SHA-1 guidance updated for native Google Sign-In.

## Verification (2026-12-21)

| Check | Result |
| --- | --- |
| `pnpm --filter api typecheck` | Pass |
| `pnpm --filter api test` | 6 files / 62 tests passed |
| `pnpm --filter web lint` | Clean (0 errors, 0 warnings) |
| `pnpm --filter web typecheck` | Pass |
| `pnpm --filter web test` | 14 files / 66 tests passed |
| `pnpm --filter web build` | Compiled; 73 static pages generated |
| `flutter analyze` (`apps/mobile`) | No issues found |
| `flutter test` (`apps/mobile`) | 178 passed, 4 skipped (UPI-only tests) |
| `flutter build apk --debug --dart-define=API_BASE_URL=http://127.0.0.1:8787/api/v1` | Built `app-debug.apk` (local-dev verification build; later rebuilt without the override) |
| `flutter build apk --debug` | Rebuilt `app-debug.apk` (112,689,806 bytes) embedding only `https://mother-india-api-dev.robertgill1604.workers.dev/api/v1`; installed in place on Redmi `9db68d65` |
| `apps/` Supabase grep | Only historical `apps/api/migrations/0002_seed.sql` and local `.wrangler` SQLite state; no client source/config/package references |

Android build outputs were inspected read-only: processed `google-services`
resources include `default_web_client_id`, and the merged debug manifest contains
the Firebase Auth registrar with no Supabase callback filter. `pubspec.lock` has
no Supabase packages.

### Device check

- Both test phones (`340159549f0b3667` Galaxy M20 and `9db68d65` Redmi 13 5G)
  received the debug APK with `adb install -r` (Success), preserving app data.
- Galaxy M20 launched to the signed-out landing page ("Enter Shop") with no crash;
  tapping through showed the new Auth page (Sign in / Create account / Continue
  with Google / Forgot password). It is signed out because the old Supabase
  session is not a Firebase session.
- Redmi 13 5G was on its secure PIN lock screen; it was not unlocked and the app
  UI was not verified on that device.

### Browser runtime check (2026-12-21)

- Started the local Next dev server on `http://localhost:3000` with
  `NEXT_PUBLIC_API_BASE_URL=http://127.0.0.1:8787`, wired to the local dev Worker
  and local D1. Chrome on the desktop was driven read-only/mostly by name through
  ClawdCursor; the owner supplied the sign-in in their own browser.
- Clicking **Continue with Google** opened Google's account chooser for
  `mother-india-food-shop.firebaseapp.com`, confirming the popup reaches Google
  from the `localhost:3000` origin. Account selection/consent was not completed
  in that popup.
- Sign-in completed in the page's Firebase email/password form (existing
  Firebase account, display name "Robert"). The header switched to
  "Your account — Robert" plus "Sign out"; `/account` rendered "Robert",
  role badge "Customer", status "Active", and "No preorders yet".
- Read-only local D1 check confirmed the Worker processed a real Firebase ID
  token: a new `identities` row with issuer
  `https://securetoken.google.com/mother-india-food-shop` and new subject was
  linked to new customer `usr-d6de878e-e2f1-4e2f-8ba0-eac56af0e6a5` (`regular`,
  `is_active = 1`, created `2026-12-21T11:00:59.010Z`), with a matching
  `customer.register` audit entry. `AccountView` only renders that data after
  `GET /api/v1/me` succeeds through the Next rewrite.
- Non-linking observed live: an older Supabase identity for the same person
  (created 2026-12-03, role `admin`) remains a separate D1 row and was not
  attached to the new Firebase identity, which is a regular customer.
- Next dev log showed `/login`, `/`, `/menu` and `/account` returning 200 with no
  auth/runtime errors. The local Next dev server was for verification only.

## Approved deployment (2026-12-21)

The owner approved the coordinated remote migration + Worker deployment and the
Vercel production web deployment. This section records what went live and
supersedes the local-only scope noted in the earlier sections.

### Remote dev D1 and Worker

- Pre-deploy backup: exported remote `mother-india-dev` to
  `d1-remote-mother-india-dev-before-firebase-20261221.sql` (88,073 bytes).
- Recorded `0003_catalog.sql` in `d1_migrations` without re-running it (avoids
  destructive catalogue reseed), then applied `0004_notifications.sql` through
  `0012_catalogue_images.sql`, including destructive `0005_remove_privileges.sql`.
  Remote now tracks 12 migrations; the `ledger` table is dropped; legacy data
  was preserved.
- Uploaded `FIREBASE_SERVICE_ACCOUNT_JSON` as a Worker secret and deployed
  `mother-india-api-dev` (`FIREBASE_PROJECT_ID=mother-india-food-shop`). Current
  version `b7eef7d8-6c8f-4b72-99d0-61f5eb52ead3` (2026-12-21 15:53 UTC) includes
  the CORS fix below; cron remains `* * * * *`.
- CORS bug found after the first deploy: `productionOrigins` in
  `apps/api/src/routes.ts` omitted `https://motherindiafoodshop.vercel.app`
  (the allowlist had only a stale hyphenated host). Added the real production
  origin, updated `apps/api/src/api.test.ts`, and redeployed. Targeted
  `api.test.ts` 10/10 and `pnpm typecheck` passed; GitNexus impact for
  `isAllowedOrigin` was LOW (1 caller).
- Live Worker checks: `GET /api/v1/health` 200; `/api/v1/me` with no token 401
  `unauthorized`; with a garbage token 401 `invalid_token`; catalog/offers/content
  200; `OPTIONS /api/v1/orders` from the production origin returns 204 with
  `Access-Control-Allow-Origin: https://motherindiafoodshop.vercel.app` and
  `Access-Control-Allow-Headers: Authorization,Content-Type,Idempotency-Key,x-dev-uid`.
- Remote D1 counts after deploy: 8 customers, 7 identities, 6 orders, 7 order
  items, 2 offers, 52 products, 4 categories, 4 campaigns. The 7 legacy Supabase
  identities and 6 orders were untouched. A new Firebase identity/customer
  (`Robert`, `regular`, active, issuer
  `https://securetoken.google.com/mother-india-food-shop`) was provisioned at
  2026-12-21 16:52:08 UTC after the Worker deploy, confirming the live Worker
  accepts real Firebase ID tokens and provisions new customers without linking
  old Supabase identities.

### Vercel production web

- Replaced stale Vercel project env entries (`NEXT_PUBLIC_SUPABASE_URL`,
  `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`) with the public Firebase web config
  (`NEXT_PUBLIC_FIREBASE_*`), `NEXT_PUBLIC_API_BASE_URL=https://mother-india-api-dev.robertgill1604.workers.dev`,
  and production `NEXT_PUBLIC_SITE_URL=https://motherindiafoodshop.vercel.app`.
  Project root directory is `apps/web`; framework Next.js with default build
  settings.
- Deployed production via Vercel CLI: deployment
  `dpl_4Rdgav9TSFWBhHsyCQdqof74usvH`, state READY, aliased to
  `https://motherindiafoodshop.vercel.app` at 2026-12-21 17:56 UTC. The
  temporary project-scoped Vercel token used for the CLI was deleted in the
  Vercel UI after deployment and its local token file was removed.
- Production checks: `/`, `/login`, `/account`, `/menu` return 200;
  `/api/v1/health` 200 via the Vercel rewrite; `/api/v1/catalog` 200 (21,093
  bytes); `/api/v1/offers` 200; `/api/v1/me` no token 401 `unauthorized`; garbage
  token 401 `invalid_token`.
- Production `/login` HTML/chunks: Firebase client config and Web API key appear
  in chunks (`firebase` in 4 chunks, API key in 2);
  `https://mother-india-api-dev.robertgill1604.workers.dev` appears in 2 chunks;
  no Supabase project id or old Supabase client references were found.
- Firebase Auth authorized-domain check: before the fix, the public project
  config endpoint listed only `localhost`,
  `mother-india-food-shop.firebaseapp.com` and
  `mother-india-food-shop.web.app`; a production popup attempt failed with the
  Firebase SDK warning "The current domain is not authorized for OAuth
  operations". With owner authorization, `motherindiafoodshop.vercel.app` was
  added in Firebase Console → Authentication → Settings → Authorized domains
  (toast: "motherindiafoodshop.vercel.app added"). A fresh production-origin
  check then opened Google's sign-in page for
  `mother-india-food-shop.firebaseapp.com` with no page error; account
  selection/consent was not completed.
- Local dev D1 cleanup (separate from remote): local SQLite state was backed up
  before wiping local test users/identities/orders/chat/device tokens/idempotency/
  audit rows, keeping catalogue/offers/campaign/settings/media. Remote users
  were kept per owner choice.

### Dev auth data reset (2026-12-22)

- Owner confirmed all current data is development-only and authorized an
  auth/customer data truncate (rows only, no table drops): remote D1 exported to
  `d1-remote-before-auth-sweep-20261222.sql` (94,078 bytes), Firebase users
  exported to `firebase-users-before-auth-sweep-20261222.json` (7 users).
- Deleted rows from `notification_deliveries`, `notification_reads`,
  `notifications`, `device_tokens`, `chat_messages`, `chat_conversations`,
  `status_history`, `order_items`, `orders`, `idempotency`, `audit`,
  `identities`, `customers` and `campaign_event_outbox` (counts before: 8
  customers, 7 identities, 6 orders, 18 status rows, 52 audit rows, 37
  idempotency rows). All 23 tables remain present.
- Deleted all 7 Firebase Auth users via Admin API; remaining Firebase users = 0.
- Kept catalogue/configuration: 52 products, 4 categories, 2 offers, 4 campaigns,
  1 settings row, 12 migrations.
- Linking step: awaiting one fresh Google sign-in as `robertgill1604@gmail.com`
  so the Worker provisions the new D1 customer/identity; then promote that
  customer to `admin` and verify `/api/v1/me`.

### Device install, link repair and admin promotion (2026-12-22)

- Debug APK (112,689,806 bytes, built 2026-12-21 21:05 IST) verified to embed
  only `https://mother-india-api-dev.robertgill1604.workers.dev` (no localhost
  override in `kernel_blob.bin`); installed in place on both ADB devices:
  Samsung SM-M205F `340159549f0b3667` and Redmi 2406ERN9CI `9db68d65`.
- Fresh Google sign-in on Samsung as `robertgill1604@gmail.com` recreated the
  Firebase user with localId `zBoY2HrDGggIHp73GLc2ykfsY2b2` (deleting and
  recreating a Firebase user changes its localId) and provisioned the linked D1
  customer `usr-84def289-e6b6-4de0-9a9d-86b7b105b892` (`Robert`, `regular`).
- Linkage gap observed: Redmi still held a cached ID token for the deleted
  Firebase user `3YYuYkJuXrdiS0HEKl04L28wKnq2` (signed in before the reset). The
  Worker's stateless JWKS verification accepted the still-unexpired token and
  provisioned a second, orphan D1 customer
  `usr-e776c2f8-cf3f-4c54-8195-78faa29bf707` plus identity for that deleted
  subject. Signed Redmi out, deleted the orphan's customer/identity, chat
  conversation and message, 5 audit rows and device-token state; signed Redmi
  in fresh with Google and confirmed it resolved to the existing
  `usr-84def289...` customer without creating a new row.
- Promoted `usr-84def289-e6b6-4de0-9a9d-86b7b105b892` from `regular` to `admin`
  through the Cloudflare dashboard D1 Console (`UPDATE ... WHERE uid = ... AND
  role = 'regular'`, `updated_at=1797903280000`); verified in the dashboard and
  by read-only CLI query. Redmi relaunched into the admin console as OWNER;
  Dashboard, Orders (empty), More tools and Customers (Robert ADMIN,
  AswinKumarS17 CUSTOMER) rendered.
- Samsung later signed in during the picker flow as `saswinkumar17@gmail.com`
  (AswinKumarS17), creating Firebase user
  `5xvAxIDAnxSrcczRa6Q6hlrdpKj1` linked to D1 customer
  `usr-80f576fd-62cc-45b5-bc48-ab25354d7b40` (`regular`). Current state:
  Firebase 2 users and D1 2 customers / 2 identities, each identity matched to
  exactly one customer.
- Walkthrough paused while the phones were in active concurrent use: Redmi was
  used for WhatsApp and admin screens and left showing a "Publish Festival of
  sweets?" confirmation dialog; Samsung was left in the status/power menu. No
  further taps were sent. Verified since: admin Campaigns (one campaign). Still
  unwalked on devices: customer Menu, Offers, product detail/preorder, Chat,
  Orders empty state; admin Catalogue, Offers, Customer messages,
  Notifications, Audit trail, Shop settings, customer-view switch.

### Demo campaign cleanup (2026-12-22)

- Pre-change backup: `d1-remote-before-campaign-cleanup-20261222.sql`
  (71,650 bytes).
- Removed `camp-festival` (Festival of sweets), `camp-bakery` (Morning bakery)
  and `camp-8d641e5c-b6ee-4d9d-8db6-8430f2e9fd54` (QA Winter Test), plus their
  2 `campaign_transition_marks` and 2 `campaign_event_outbox` rows. Deleted the
  two QA Winter Test notifications (`cmp-cev-882250d9...`,
  `cmp-cev-56edd305...`) through the Cloudflare D1 console; their two
  `notification_deliveries` rows cascaded.
- Kept `camp-christmas` (draft, version 5) with its 4 notifications, 4
  deliveries, 4 outbox rows and 1 transition mark; audit history untouched.
- Verified: D1 has 1 campaign / 1 mark / 4 outbox / 4 notifications / 4
  deliveries / 0 reads; Redmi admin Campaigns shows "1 campaign - no live
  campaign" and only Christmas at the counter (DRAFT).
- Caveat: `camp-festival` and `camp-bakery` remain in the `0003_catalog.sql`
  seed, so a freshly seeded local database recreates them. Remote dev data is
  clean; the seed was not changed.

## Firebase project facts (read-only)

- Project `mother-india-food-shop`; web app config populated in
  `apps/web/.env.example` / `.env.local`; Android app `google-services.json`
  matches package `com.motherindia.foodshop.mother_india_mobile`.
- Google and email/password providers are enabled; email verification method is
  DEFAULT.
- Authorized domains now: `localhost`,
  `mother-india-food-shop.firebaseapp.com`, `mother-india-food-shop.web.app`
  and `motherindiafoodshop.vercel.app`. The Vercel host was added during
  production verification with owner authorization after the public config
  showed it missing.

## Remaining owner actions and unverified paths

1. **Legacy Supabase accounts are gone in the dev reset.** Any future in-place
   Supabase-to-Firebase migration would need explicit owner-side mapping because
   signing in with the same email under Firebase creates a new Firebase UID.
2. **Android release builds** need the release signing SHA-1 registered on the
   Firebase Android app for native Google Sign-In. The debug keystore SHA-1 is
   already registered.
3. **Remaining runtime checks not covered yet:** Google popup account
   selection/consent on web (the production popup now reaches Google's sign-in
   page without an unauthorized-domain error, but no account was selected),
   completion of a real Vercel-hosted signed-in session (email/password or
   Google), remaining on-device walkthrough flows after the concurrent-use pause
   (customer Menu, Offers, product detail/preorder, Chat, Orders; admin Catalogue,
   messages, notifications, campaigns, audit trail, settings), and real-device
   FCM push. Physical-device Android Google Sign-In and live Worker
   provisioning were verified on both debug devices on 2026-12-22.
