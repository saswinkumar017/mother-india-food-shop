# Mother India Food Shop

Phase 1 build. One backend, two clients:

- `apps/web` — Next.js 16 installable PWA (public site, customer app, full admin)
- `apps/mobile` — Flutter Android (customer + full admin, role-based routing)
- `firebase/firestore.rules` — client-write denial and member-content gating
- `docs/` — authoritative plan, feature map and phase details

## Quick start

```bash
pnpm install
pnpm dev
```

Open `http://localhost:3000`. The landing page, menu, offers, preorder flow, card and admin all work without any credentials.

## Demo roles

No Firebase service account is configured in this workspace, so the app uses a **demo auth adapter**: sign in at `/login` (any phone/password) or switch roles from the header. The selected role is sent as `x-demo-role` on `/api/v1/*` requests and drives the same authorization branches as a Firebase ID token would.

Production path (documented in `apps/web/.env.example`): Firebase ID token verification with `firebase-admin`, role read from `users/{uid}` on every request, Firestore as the only writer via the API.

## Flutter Android (`apps/mobile`)

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

Verified in this workspace with Flutter 3.47.1 / Dart 3.13.1: `flutter analyze` clean, 4 tests passed.

## Firebase rules tests

```bash
firebase emulators:exec --only firestore --project mother-india-food-shop 'pnpm test'
```

This starts the Firestore emulator, runs the full web test suite with `FIRESTORE_EMULATOR_HOST` set, then shuts the emulator down. 24 tests pass, including guest-read, member-offer gating and denied-write rules tests.

## Firebase console steps (manual)

Email/password and Google sign-in are wired in both clients. A Firebase Android app has been created and the debug SHA-1 registered, so local Google sign-in needs no further console step. For production:

1. Confirm **Authentication → Sign-in method → Email/Password** and **Google** are enabled.
2. Add the production domain to **Authorized Domains** and register the release SHA-1.
3. Confirm Firestore was created in `asia-south1` before the first write.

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
