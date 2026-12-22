# Mobile overnight QA — 2026-12-16

Resumable work log for the autonomous overnight pass on `apps/mobile`.
If a run is interrupted, continue from the first unchecked step and append.

## Session state

- Status: complete (see Verification and Remaining work)
- Source base: `master` at `6f9d33b` (clean before changes)
- Flutter 3.47.1 / Dart 3.13.1 at `N:\Software\SDKs\flutter\bin\flutter.bat`
- Device: `SM_M205F` (serial `340159549f0b3667`), Android 10 / SDK 29,
  1080x2340, density 384 (override), font scale 1.1
- APK target: `apps/mobile/build/app/outputs/flutter-apk/app-release.apk`
- Evidence: `.qa-temp/mobile-2026-12-16/` (git-ignored)
- App was not installed at session start.

## Phase 1 — build and install

- [x] `flutter pub get` — success, dependencies resolved
- [x] `flutter build apk --release` — success in 81.4 s, 63.1 MB
- [x] `adb install -r` — Success, versionName 0.1.0 / versionCode 1
- [x] Launch and capture 60 s of logcat — cold start 2.8 s, no exceptions
- [x] Record device/build/install result

Evidence: `.qa-temp/mobile-2026-12-16/pub-get.log`,
`build-release.log`, `logcat.txt`, `shots/01-launch.png`.

First launch rendered the signed-out landing page. The 60-second logcat
contains no `FATAL EXCEPTION`, no `E/flutter`, no RenderFlex overflow, and no
failed host lookup. Status-bar icons render dark against the maroon landing
background (low contrast) — recorded as a defect below.

### Session limitation

The device had no prior install of the app, so there is no saved Supabase
session, and only one Android user exists. The task forbids typing credentials
or creating accounts. Real signed-in customer and admin UI therefore cannot be
reached on this device. Later in the session a synthetic in-memory regular
member (empty token, debug process only) was injected through the VM service
to reach the customer shell for public content and campaign checks; real
account data, private screens and every admin screen remain covered by code
review, tests and API-level verification, and the gap is recorded per screen.
Campaign publishing is verified through the dev API as instructed and measured
with a repository-level simulation on-device.

## Phase 2 — walkthrough

- [x] Signed-out storefront / auth (landing, auth modes, empty-submit
      validation, keyboard, back navigation, hard relaunch, text scale 1.0/1.3,
      landscape)
- [x] Customer home and menu (synthetic in-memory session, public content)
- [ ] Customer categories / product detail
- [ ] Cart
- [ ] Preorder and pickup slots
- [ ] Offers
- [ ] Privilege card
- [x] Orders (error state with an empty token; honest "not the same as none")
- [x] Profile / account status (regular-member layout)
- [ ] Visit
- [ ] Admin: dashboard, campaigns, orders, products, customers,
      offers, settings, settlements, audit
- [x] Loading / empty / error / offline / refresh / back / relaunch (signed-out
      and customer shell; see notes)
- [x] Text scale 1.0 and 1.3, native and larger logical sizes (signed-out)

## Phase 3 — alignment fixes

- [x] Triage screenshots and log warnings
- [x] Fix confirmed layout defects only
- [x] Before/after evidence per fix
- [x] Re-run analyzer and tests

## Phase 4 — live campaign in customer UI

- [x] Map campaign storage, API, admin publish path
- [x] Implement customer campaign fetch + theme application
- [x] Render campaign sections on discovery surfaces
- [x] Safe fallback for missing/expired campaigns
- [x] Choose and measure refresh mechanism (<=10 s or next resume)
- [x] Live publish test (admin session or seeded campaign)

### Measured campaign propagation on the device (2026-12-16)

The running debug app was driven through the VM service with a synthetic
regular-member session (no credentials). With the live `camp-bakery` campaign
on screen, a published edit was simulated at the repository boundary (new hero
copy, green palette, new section titles) and the network was pointed at a dead
local port so the next poll would keep the edited copy. Screenshots were taken
every ~1.2 s:

- +5.6 s: still the old hero and maroon palette (`14-edit-2.png`);
- +8.1 s: new hero "QA live edit - oven warm", green palette, "QA bakes" and
  "QA offer" sections, same scroll position (`14-edit-3.png`).

So an edit reaches the customer screen within one 8 s poll, inside the 10 s
budget, with no relaunch and no flicker (the 320 ms `AnimatedTheme` crossfade
is the only transition).

Expiry was then simulated with `endsAt = now + 6 s` (`15-expiry-*.png`). At
+7.9 s the campaign was still shown; by +13.0 s the campaign hero, section and
palette were gone and the shop's own maroon theme was back
(`15-expiry-5.png`), i.e. rollback on the first poll after `endsAt`, again
without a relaunch. Restoring the real endpoint brought the published
`camp-bakery` campaign back within one poll (`16-recovered-live.png`), which
also exercises recovery after a failed read.

This is repository-level simulation, not a real admin publish: there is no
admin session and credentials may not be typed. The real published campaign
was independently verified from the live API and rendered on-device
(`13-customer-home-loaded.png`).

### Campaign architecture decision (2026-12-16)

- The customer shell is wrapped in `CampaignHost`
  (`apps/mobile/lib/core/campaign_scope.dart`). It reads the public
  `GET /content/campaign` endpoint and shares the live campaign plus palette
  with Home through an inherited scope; admin chrome and signed-out screens
  keep the shipped maroon theme.
- **Refresh policy:** cached campaign paints first, then an immediate network
  revalidation; an 8 s foreground poll (inside the 10 s budget); an immediate
  fetch on `AppLifecycleState.resumed`; and pull-to-refresh from Home. The
  timer is cancelled while the app is paused. Chosen over Supabase Realtime
  because campaigns live in Cloudflare D1 and no D1→app push channel exists,
  and over a webhook/broadcast bridge because that would be a backend feature
  with its own deployment and failure surface. Full-body polling is used
  because the endpoint has no ETag/304 support (2 D1 reads per poll).
- **Schedule:** the API returns a published campaign regardless of
  `startsAt`/`endsAt`; `Campaign.isLiveAt` gates it in the client. Expiry
  clears the campaign and returns the shop's `defaultTheme` (or the shipped
  palette when the shop did not publish one).
- **Cache safety:** a successful `payload: null` is cached as a null payload,
  so unpublishing does not resurrect the last theme after relaunch. A failed
  refresh keeps the last known campaign instead of flickering.
- **Content:** Home renders the campaign hero plus `productCarousel`,
  `offerGrid`, `regularOffers` (members only), `textBlock` and `banner`
  sections using the already-loaded menu, prices and offers. Unknown section
  types are ignored.
- **Theme mapping:** primary/accent/surface drive the customer color scheme,
  buttons, chips, snackbars, navigation bar and scaffold; campaign
  `onSurface` is only used where its contrast is safe. The seed campaign's
  cream-on-cream `onSurface` is automatically replaced with ink.

### Live published campaign observed (dev API, 2026-12-16)

`GET /content/campaign` returns `camp-bakery` "Morning bakery" (version 3,
schedule 2024-01-01 → 2100-01-01), hero "Warm from the oven", and three
sections: `productCarousel` (sweet-bread-320, butter-rusk, veg-puff, egg-puff),
`offerGrid` (o-bakery-morning) and `textBlock` ("Baked here, daily"). The shop
default theme is published as `#7e1d2d/#d99a1e/#fbf3e3/#2a1a13`. All four
product IDs and the offer exist in the mobile seed/API catalogue, so the
device path does not depend on missing data.

## Verification

- [x] `flutter analyze` — No issues found (final run after the last edit)
- [x] `flutter test` — 58 tests passed, including the 10 campaign tests
- [x] `flutter build apk --release` — success in 118.0 s, 63.3 MB
- [x] Reinstall and re-run walkthrough
- [x] Re-run campaign propagation test

Final release artifact: `.qa-temp` session log; installed over adb
(`versionName 0.1.0`, `versionCode 1`, update time 01:31:15). Cold start
2.71 s; 60 s logcat `.qa-temp/mobile-2026-12-16/logcat-release-final.txt`
contains zero `FATAL EXCEPTION`, `E/flutter`, RenderFlex overflow, or host
lookup failures. Re-verified on the release build:

- landing at 1.0 — `40-release-landing.png` (white status icons on maroon);
- landing at 1.3 — `41-release-landing-1.3.png` (F-01 text now wraps inside
  24 px margins);
- auth at 1.3 — `42-release-auth-1.3.png` (header wraps, light status icons);
- back from auth to landing — `43-release-back-to-landing.png`;
- airplane-mode cold start — `44-offline-landing.png`,
  `45-offline-auth.png` (both render; no errors);
- online relaunch — `46-release-relaunch.png` (455 ms, no errors).

Device restored afterwards: font scale 1.0, auto-rotate on, airplane mode off,
app left installed and running on the landing page.

### Defect summary

| ID | Screen | Severity | Status | Evidence |
|----|--------|----------|--------|----------|
| F-01 | Landing hero at text scale 1.3 clipped | medium | fixed, verified | `06-landing-1.3.png` → `41-release-landing-1.3.png` |
| F-02 | Auth header Row without flexible copy | low (pre-emptive) | fixed, verified | `42-release-auth-1.3.png` |
| F-03 | Dark status icons on maroon landing/auth | medium | fixed, verified | `01-launch.png` → `40-release-landing.png` |
| F-04 | ListTile inside decorated card throws ink assertion | medium | fixed, verified | `flutter-run-debug.log` → clean debug log |
| F-05 | `setState` closure returned Future on refresh/retry | high (debug) | fixed, verified | debug log → `35-refresh-spinner.png`, clean logcat |
| F-06 | Grey scrim band above Menu/Card/Orders/Profile | low | fixed, verified | `18-tab-*.png` → `32`/`33-*-verified.png` |

### Remaining work / gaps

- Signed-in end-to-end paths were not exercised with a real account: product
  detail, cart/preorder (requires a signed-in member for checkout), offers
  page, visit page, privilege card with real data, order history with data,
  and the whole admin shell. The synthetic session covered shell, Home, Menu,
  Card/Orders error states and Profile only.
- Admin publish/edit was not triggered against the live API (no admin
  session); propagation was measured with a repository-boundary simulation
  against the real published campaign, and the published campaign itself was
  verified live and on-device.
- Landscape was only observed on Home; text scale 1.3 was only verified on
  signed-out screens (Auth/Landing) and not on the customer tabs or admin.
- The Supabase SDK logs `Session refresh failed: AuthSessionMissingException`
  after the synthetic empty-token session calls private endpoints; this is
  specific to the QA harness, not a signed-out or real-session state.
- No web or API contract was changed; the mobile client consumes the existing
  `GET /content/campaign` payload and `shop.defaultTheme`.

## Findings and fixes

Append dated entries below. Each defect: screen, severity, evidence path,
expected vs observed, fix, verification.

### 2026-12-16

**F-01 — Landing subtitle clipped at text scale 1.3 (medium).**
Evidence: `.qa-temp/mobile-2026-12-16/shots/06-landing-1.3.png`. The
two-line subtitle ran off both screen edges because the hero text had no
horizontal inset. Fix: wrapped the headline and subtitle in 24 px horizontal
padding (`landing_page.dart`). Expected result: text wraps inside the screen at
1.0 and 1.3; re-verified after the rebuild.

**F-02 — Auth header could overflow with long copy (low, pre-emptive).**
Evidence: code review of `auth_page.dart`; the logo plus a `Column` of title
copy sat in a `Row` with no flexible child. At larger text scales or a longer
translation the title would overflow. Fix: the copy column is now `Expanded`.
Confirmed rendering at 1.3 in `07-auth-1.3.png`.

**F-03 — Status-bar icons were dark on the maroon landing/auth header (medium).**
Evidence: `01-launch.png`, `06-landing-1.3.png`, `07-auth-1.3.png`, and the
landscape attempt `08-landing-landscape.png`. Expected light icons on the dark
header. Fix: landing and auth now set `SystemUiOverlayStyle.light`; the base
app bar uses dark icons on cream and the admin app bar stays light. Customer
Home sets light icons (maroon hero) and the other tabs dark icons. Verification:
device screenshots after rebuild.

**Observation — landscape.** An earlier attempt with `user_rotation=1` did not
rotate, but during the debug walk with auto-rotate on the device did rotate to
landscape and rendered the customer Home cleanly (hero, quick cards and
bottom navigation all reflowed; no overflow in logcat). Evidence:
`.qa-temp/mobile-2026-12-16/shots/26-landscape-home.png` (2340x1080). Only
Home was observed in landscape; other screens are untested there.

**F-04 — Ink/decorated card ListTiles throw a framework assertion (medium).**
Evidence: debug log `.qa-temp/mobile-2026-12-16/flutter-run-debug.log`
("ListTile background color or ink splashes may be invisible", repeated).
`profile_page.dart` `_Tile`, `admin_shell.dart` `_ToolTile` and the admin
product row put a `ListTile` directly inside a `Container` with a `paper`
`BoxDecoration`. In debug the framework throws on every build; ripple/ink is
painted behind the decoration, so taps give no visible feedback. Fix: each
card tile is wrapped in `Material(type: MaterialType.transparency)`, so ink
paints above the decorated container without changing the visual design.
Verification: re-ran the debug app on device and scanned the log.

**F-05 — Pull-to-refresh threw and skipped its rebuild in debug (high).**
Evidence: debug log (`setState() callback argument returned a Future`,
`_HomePageState._refresh`, `home_page.dart:88`). Every
`setState(() => _data = _load(...))` returned the Future from the setter
closure; Flutter's debug assertion rejects that and `markNeedsBuild` never
runs, so pull-to-refresh and retry did not repaint (release builds silently
tolerate it). Fix: converted all nine affected sites to block bodies
(`home_page.dart`, `menu_page.dart`, `card_page.dart`, `offers_page.dart`,
`orders_page.dart`, `admin_pages.dart`). Verification: debug run plus
`flutter analyze`/`flutter test`.

**Session access for QA.** No account credentials exist and the only Android
user has no signed-in session, so a synthetic in-memory `AuthUser`
(`role: regular`, empty token) was injected into the running debug isolate via
the Dart VM service (`evaluate`). No account was created, no credential was
typed and nothing ships: the injection exists only in the debug process. It is
enough to reach the customer shell and its public content; private endpoints
still reject the empty token, which is itself useful error-state coverage.
With it, Home, Menu, Card, Orders and Profile were walked on the device
(`12`–`18-*.png`). Card and Orders show honest unavailable states ("this is
not the same as a ₹0 balance / having none") rather than pretending the data
is empty, and Profile renders the member layout. Product detail, cart,
preorder, offers, visit and every admin screen remain unvisited because they
need either a real account or an admin session.

**F-06 — Grey band above the flat customer tabs (low, cosmetic).**
Evidence: `18-tab-menu.png`, `18-tab-card.png`, `18-tab-orders.png`,
`18-tab-profile.png`; sampled `#BCB6AA` over `#FBF3E3`, i.e. the platform's
25 % status-bar contrast scrim over the cream page. Home is unaffected because
the hero paints under the bar. Root cause took three attempts: setting an
opaque `statusBarColor` alone still showed grey (the scrim dims any light
bar), and the shell's `AnnotatedRegion` was overridden by each tab's `AppBar`
overlay style. A VM-service probe confirmed the mechanism
(`28-overlay-test.png` became pure cream only with the contrast flag off).
Final fix: `appTheme`, `adminTheme` and `campaignThemeFor` app-bar overlay
styles now carry an explicit `statusBarColor` matching the bar plus
`systemStatusBarContrastEnforced: false` (`core/theme.dart`), with the shell's
`AnnotatedRegion` covering tabs without an app bar
(`features/customer/customer_shell.dart`). Verification: `32`/`33-*-verified.png`
sample `#FBF3E3` at the status bar, identical to the page.

**Campaign integration.** See “Campaign architecture decision” above. Unit and
widget coverage was added in `apps/mobile/test/campaign_test.dart` (payload
parsing, schedule boundaries, invalid colours, contrast fallback, themed
chrome, section rendering, member-only sections, CTA routing); the whole suite
passes.



