# Mother India Food Shop

Phase 1 build. One backend, two clients:

- `apps/web` — Next.js 16 installable PWA (public site, customer app, full admin)
- `apps/mobile` — Flutter Android (customer + full admin, role-based routing)
- `firebase/firestore.rules` — client-write denial and member-content gating
- [Product requirements](docs/plan.md), [feature map](docs/feature-map.md) and [Phase 1 milestones](docs/phases.md) — the authoritative product baseline.
- [Firebase migration draft](docs/plans/firebase-migration/draft.md) and [owner checklist](docs/plans/firebase-migration/prerequisites.md) — **under owner review**. Detailed migration planning awaits explicit approval; the Phase 1 checklists are not migration instructions.

## Quick start

```bash
pnpm install
pnpm dev
```

Open `http://localhost:3000`. The landing page, menu, offers, preorder flow, card and admin all work without any credentials.

## Demo roles

For local demos, the role switcher sends `x-demo-role` on `/api/v1/*` requests. This is a simulated identity, not verified authentication; the [migration draft](docs/plans/firebase-migration/draft.md) records the resulting authorization gap.

The Firebase design calls for verified ID tokens and durable API writes. The existing API still holds orders, ledger entries and replay records in process memory; supplying Firebase credentials does not move them to Firestore.

## Flutter Android (`apps/mobile`)

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787/api/v1
```

Verified in this workspace with Flutter 3.47.1 / Dart 3.13.1: `flutter analyze` clean, 4 tests passed.

## Android download

Signed APKs are published as GitHub releases:

<https://github.com/saswinkumar017/mother-india-food-shop/releases/latest>

The public **Get the app** page links directly to `app-release.apk` from the latest release.

## Firebase rules tests

```bash
firebase emulators:exec --only firestore --project mother-india-food-shop 'pnpm test'
```

This starts the Firestore emulator, runs the full web test suite with `FIRESTORE_EMULATOR_HOST` set, then shuts the emulator down. 24 tests pass, including guest-read, member-offer gating and denied-write rules tests.

## Firebase console reference (Phase 1 baseline)

The existing clients use Firebase email/password and Google sign-in. The original plan specified `asia-south1`; the [implementation notes](docs/implementation.md) report `nam5`. For migration review, verify the source location during inventory rather than provisioning another Firebase database.

The shop's own SWIGGY menu sheets in `N:\Projects\Web\bakery-shop\public\menu` were transcribed into `apps/web/src/lib/menu-from-sheets.ts`; both clients show those real products and prices.

## Validation

```bash
pnpm lint
pnpm typecheck
pnpm test
pnpm build
```

Firestore rules tests in `apps/web/src/lib/firestore-rules-emulator.test.ts` run automatically when `FIRESTORE_EMULATOR_HOST` is set.

## Notes

- Next.js 16 defaults to Turbopack; Serwist is wired through `next build --webpack` (decision D11).
- Money is integer paise everywhere. The client never sends prices or discounts.
- The generated `public/sw.js` is ignored by git.
- See `docs/implementation.md` for what is implemented and what remains.
