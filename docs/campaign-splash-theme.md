# Campaign splash and theme

The entry screen and the app-wide campaign palette are driven by one registry
and one authoritative campaign state. Default (heritage maroon/gold) is the
permanent built-in fallback and is never a campaign row; Christmas is currently
the only activatable festival campaign. The next planned design is New Year
(midnight navy / royal purple / champagne) once its artwork arrives.

## How the pieces connect

| Layer | File | Role |
|---|---|---|
| Entry screen + design registry | `apps/mobile/lib/features/landing/entry_screen.dart` | `SplashDesign`, `SplashButtonStyle`, `splashRegistry`, `EntryScreen`, `EntryButton`, `SnowLayer`. |
| Campaign state | `apps/mobile/lib/core/campaign_scope.dart` | `CampaignHost` polls every 8 s, on resume and on pull-to-refresh; exposes `CampaignScope` (campaign, palette, `ready`) and drives `AnimatedTheme`. |
| Cache | `apps/mobile/lib/core/content_repository.dart`, `apps/mobile/lib/core/splash_artwork_cache.dart` | The last authoritative campaign payload stays cached until a successful online read replaces it (including a null unpublish answer); the campaign schedule still decides liveness. Uploaded `splash` artwork bytes are downloaded to app-support storage and reused offline, so the festival splash opens without a connection. |
| Theme | `apps/mobile/lib/core/theme.dart` | `CampaignPalette`, `campaignThemeFor` (brand chrome only: buttons, links, inputs, selected states, snackbars), `adminChromeThemeFor` (admin command bar). Page/card/sheet surfaces stay fixed cream/paper. |
| Campaign editor | `apps/mobile/lib/features/admin/campaign_editor.dart` | Full customisable mobile editor: campaign details, schedule, main banner, opening screen, main/highlight colours (presets, colour code entry, colour picker), device image upload, friendly page pickers, and add/edit/reorder/remove for every section type. The UI uses plain-language labels (Campaign code, Main banner, Opening screen, Extra sections). |
| Media upload | `apps/api/src/routes.ts`, `apps/api/migrations/0009_media.sql` | `POST /api/v1/admin/media` stores compressed JPEG/PNG/WebP bytes in D1 (admin only, ≤ 950 KB); `GET /api/v1/media/:id` serves them publicly with immutable caching. |
| App wiring | `apps/mobile/lib/app.dart` | `CampaignHost` sits above `MaterialApp`; `RootGate` opens every cold launch on the `EntryScreen` splash, then switches in place to `AuthPage`, `AdminShell`, `CustomerShell` or `AccountStatusPage`; `AdminShell` ↔ `CustomerShell` switches in place. |
| Assets | `apps/mobile/assets/campaigns/` | `default-splash.webp`, `christmas-splash.webp` (already registered in `pubspec.yaml`). |

The artwork is full-bleed (`BoxFit.cover`), so it zooms to fill the screen and
crops the sides on tall phones instead of leaving bands at the top or bottom.
The button placement is expressed as fractions of the screen, with
`SafeArea(bottom)` clearance.

## Launch splash behaviour

Every cold launch opens on the campaign `EntryScreen` splash, including when a
saved signed-in session is restored. `main()` paints the first Flutter frame
immediately with the splash while preferences, Firebase, the saved session and
push restore behind it. The entry button shows **Enter Shop** only after restore
confirms the visitor is signed out; tapping it opens sign-in (`AuthPage`).
While restore is pending or a session is signed in, the button reads
**Entering into shop...** and is inactive. Restored active sessions then open
their shell automatically after about three seconds:

- restored `admin` and `regular` accounts enter `AdminShell` or `CustomerShell`;
- `pending` / `unknown` roles open `AccountStatusPage`, never a shell.

Returning from the background, switching internal pages or updating campaign
theme/chrome never replays the splash. Signing out returns to the signed-out
entry shopfront with **Enter Shop**. A notification that launches the app is
held behind the splash and opens after the splash hands off for active members;
notification taps while the app is already in use route directly.

### Offline launch

- **Festival splash:** cached campaign metadata (schedule, slug/theme and the
  `splash` section) and the cached uploaded artwork file render the same
  festival entry screen with no network. `CampaignHost` prefetches a newly
  published campaign's uploaded artwork while online; an offline refresh keeps
  the last good payload, while a later online `payload:null` unpublish clears
  it. Expired schedules still fall back to the bundled Default splash by time,
  not by cache age.
- **Saved session:** `AuthService` restores the last confirmed role and
  profile from local preferences immediately for the same Firebase identity, so
  a returning customer/admin enters their shell offline and the entry screen's
  cached content renders. The auth stream revalidates `/me` in the background
  when reachable (and on resume); an authoritative role change or revocation
  still replaces the role, resets cached content and clears private chat.
- **Signed out:** the entry splash still opens sign-in (`AuthPage`) offline.
  Only operations that genuinely need the server (sign-in, writes, live
  refresh) surface an offline error; locally cached public content and saved
  private snapshots remain readable.

## Campaign offer popup

A campaign can also open as an app-entry offer popup. In the admin campaign
editor, turn on **Offer popup** under the campaign content; it stores an
`{"type":"offerPopup"}` section alongside the other sections, so no API or
database migration is needed. (The web admin can add the same section in its
Sections JSON.)

- The popup reuses the campaign's main banner content: headline, message,
  banner image, discount badge and button destination (`/menu`, `/offers` or
  `/visit`). Closing it leaves the customer on the page they entered.
- It appears at most once per cold app entry for a signed-in customer, after
  the splash and only once the startup update check has settled.
- A pending app update modal always takes priority: no campaign popup is
  shown or counted until the update modal is resolved.
- Resuming from recents or returning from the admin view never replays it.
- The first three app opens show it without an opt-out. From the fourth open
  onward the popup includes **Don't show again**; choosing it hides that
  campaign's popup on that device permanently. Counts and opt-outs are stored
  per campaign in SharedPreferences (`campaign_popup.shown.<id>` and
  `campaign_popup.dismissed.<id>`).

## Adding a new festival design

One asset plus **one registry entry**. No screen, routing or theme code changes.

1. Export the artwork at 1152×2048 as WebP into
   `apps/mobile/assets/campaigns/<visual-id>.webp`.
2. Add a `SplashDesign` constant in `entry_screen.dart` and list it in
   `splashRegistry`:

   ```dart
   const newYearSplash = SplashDesign(
     id: "new-year-midnight",
     asset: "assets/campaigns/new-year-splash.webp",
     background: Color(0xFF0B1030), // midnight navy
     tabletop: Color(0xFF6E5236),
     slugAliases: ["new-year"], // matched against the campaign slug
     button: SplashButtonStyle(
       right: 0.04,
       bottom: 0.022,
       widthFactor: 0.58,
       maxWidth: 240,
       heightFactor: 0, // 0 = size to content, minimum 48 dp tap target
       radius: BorderRadius.all(Radius.circular(50)),
       border: Color(0xFFE6D2A4), // champagne rim
       gradient: [Color(0xFF5B2E91), Color(0xFF3B1A66), Color(0xFF1F0E3A)],
       labelColor: Color(0xFFFFF6E0),
       arrowBackground: Color(0xFFD9B97A),
       arrowColor: Color(0xFF2A1650),
     ),
   );

   const splashRegistry = {
     "default-heritage": defaultSplash,
     "christmas-winter": christmasSplash,
     "new-year-midnight": newYearSplash,
   };
   ```

3. Publish a campaign whose `slug` (shown in the editor as **Campaign
   code**) contains one of the aliases (for example `new-year-2027`) and whose
   theme palette is the festival palette (`primary` / `accent` / `surface` /
   `onSurface`). A demo campaign can be seeded with a new migration, or created
   in the admin console.
4. To use bespoke artwork for one campaign instead of the bundled design, open
   the campaign in the editor and choose a photo under **Opening screen →
   Opening screen photo** (or open the **Opening screen** section). That image
   is stored as the `imageUrl` of the campaign's `splash` section and replaces
   the picture on the entry screen; the slug-matched registry design still
   supplies the `Enter Shop` button geometry and effects such as snow. Removing
   the photo falls back to the bundled artwork.

`slugAliases` is case-insensitive and substring-based; designs are checked in
registry order and the entry with no aliases (`default-heritage`) is the
fallback. No alias match, no live campaign, or an out-of-window campaign all
resolve to Default.

### Effects

Optional effects are flags on `SplashDesign` (see `snow`). `SnowLayer` draws
sparse drifting flakes and automatically renders nothing when the device asks
for reduced motion (`MediaQuery.disableAnimations`). Any future effect must do
the same and must not intercept taps (`IgnorePointer`).

### What the campaign palette re-skins automatically

- **Brand chrome only.** `campaignThemeFor` takes the campaign's `primary`
  and `accent` and applies them to the elements that carry the heritage
  maroon and marigold: filled/outlined/text buttons, focused input borders,
  selected chips and nav items, snackbars, FABs/containers, price text,
  section icons, the customer home hero and campaign banner, the sign-in
  header/toggle, and the admin command bar and bottom navigation via
  `adminChromeThemeFor`.
- **White/cream surfaces never change.** Scaffold/page background, app bars on
  customer inner pages, navigation bar background, cards, bottom sheets,
  dialogs, pickers and cream `paper` panels stay the fixed Default palette
  with dark `ink`/`muted` text. Switching to Christmas turns maroon items green
  without tinting the page.
- The API still accepts the four key `theme` object (`primary`, `accent`,
  `surface`, `onSurface`) for compatibility; `surface`/`onSurface` are stored
  and echoed to older clients but no longer paint page surfaces. In the editor
  the two visible colour controls are **Main colour** (`primary`) and
  **Highlight colour** (`accent`); the other two keys are preserved on save.
- Destructive actions, errors, and order-status colours stay intentionally red
  or status-coded.
- The editor accepts a campaign without a `splash` section: the entry screen
  uses the bundled artwork matched by the campaign slug (Default when nothing
  matches). Choosing an **Opening screen photo** in the editor creates a
  `splash` section when needed with that `imageUrl`; leaving it blank uses the
  bundled artwork for the code. Adding a festival design only needs the registry
  entry above; creating/editing the campaign (colours, main banner, sections,
  images, opening screen photo) needs no code.

### Campaign editor and image upload

`Admin → Campaigns → New campaign / Edit` opens the full-screen editor sheet.
All campaign fields are editable using plain-language labels: **Campaign
details** (name, **Campaign code**, start/end date and time), **Main banner**
(headline, short message, button text, page picker, banner photo), **Opening
screen** (photo + live built-in design label), **Colours** (six descriptive
presets such as "Classic maroon" and "Christmas green", `#RRGGBB` colour code
entry with validation, colour picker, quick swatches), and the ordered
**Extra sections** list. Button and banner destinations are chosen from a
friendly list (Menu, Offers, Visit us, Another link) instead of typing paths.
Sections support add, edit, reorder (up/down) and remove for **Text**, **Photo
banner**, **Product row** (pick menu products), **Offers** (pick active offers)
and **Opening screen** (same photo picker); unknown section types keep their
extra fields. Saving a published campaign updates every customer immediately;
saving a draft keeps it off the customer app until published.

Banner, banner-section and opening-screen photos can be uploaded directly from
the phone via **Choose from phone**: the picker resizes/compresses
on-device, `CampaignImageField` posts the bytes to the admin media endpoint,
and the returned root-relative `/api/v1/media/<id>` path is resolved against
the API origin by `mediaUrl()`. Raw hosted paths or URLs remain available
behind **Or use an image link instead**. Each field shows a compact thumbnail
and status, and the opening screen previews the bundled artwork first so
admins can see what customers get until they choose their own photo. The
editor is grouped into paper cards with fixed field labels and a docked save
bar, so long forms stay scannable on a phone.

Because `CampaignHost` wraps `MaterialApp`, every route, dialog, bottom sheet
and pushed admin tool inherits the same theme. Admin ↔ Customer view is a
`setState` swap inside `RootGate`, so the palette is never re-initialised and
there is no flash. Deactivating or expiring the campaign restores Default
everywhere on the next poll (≤ 8 s, immediately on resume or pull-to-refresh).

## Tests and checks

```powershell
cd apps/mobile
flutter analyze
flutter test test/campaign_theme_test.dart test/campaign_host_test.dart test/campaign_editor_test.dart test/entry_screen_test.dart test/widget_test.dart test/notification_navigation_test.dart
cd ../api
npm run typecheck
npm test
```

- `campaign_theme_test.dart` locks Default/Christmas admin chrome contrast,
  fixed cream/paper page/card/sheet surfaces, navigation selection contrast,
  chip checkmark contrast, and registry aliases.
- `campaign_host_test.dart` proves foreground polling applies a publish → theme
  switch, unpublish → Default fallback, republish without restart, survives a
  transient `inactive` lifecycle state, and keeps the last good campaign when a
  poll fails.
- `campaign_editor_test.dart` covers hex validation, presets, image upload
  success/rejection/oversize/picker failure, splash image create/prefill/clear,
  friendly button/banner destination pickers, saving custom colours and
  reordered sections, and section editors for text, products, offers, splash,
  banner and unknown types.
- `entry_screen_test.dart` covers full-screen cover, single-entry button,
  double-tap guard, snow on/off, reduced motion, uploaded splash artwork
  overriding the bundled image with fallback, and the saved offline artwork
  file path.
- `splash_artwork_cache_test.dart` covers downloading uploaded splash bytes,
  avoiding duplicate downloads, and restoring the persisted file on a cold
  offline instance. `auth_service_test.dart` covers restoring the cached
  role/identity only for the matching Firebase account.
- `widget_test.dart` covers the cold-launch splash for signed-out visitors,
  restored customers/admins and inactive roles, the inactive
  **Entering into shop...** state with automatic entry, back from sign-in,
  sign-out, and no replay on app resume or while notifications route.
  `startup_update_test.dart` covers the pending-update modal appearing one
  second after the splash, **Later** closing it for the current launch while a
  fresh launch prompts again, quiet up-to-date/offline launches, no recheck on
  recents resume, install completion closing it, and the browser fallback on
  install failure.
- `notification_navigation_test.dart` covers menu/offer/campaign/chat routing
  and holding, releasing, dropping or cancelling a launch notification behind
  the splash.
- API tests cover admin-only media upload, magic-byte validation, public
  retrieval and immutable cache headers.

## Device notes

- Build with the current API tunnel:
  `flutter build apk --release --dart-define=API_BASE_URL=<url>/api/v1`
- Customer device (`340159549f0b3667`, Galaxy M20) has no WhatsApp/UPI apps, so
  those actions must fall back to copy sheets.
- Admin device (`9db68d65`, Redmi 13 5G) has WhatsApp installed.
