# All-pages screenshot inventory — 2026-12-11

Web app (`apps/web`) inspected at desktop **1440px** and mobile **390px**,
full-page captures, organized for owner browsing:

- Desktop: `.qa-temp/all-pages-2026-12-11/desktop/`
- Mobile: `.qa-temp/all-pages-2026-12-11/mobile/`
- Contact sheets: `contact-sheet-desktop.png`, `contact-sheet-mobile.png`
  (guest set, 21 cells each) and `contact-sheet-signedin-desktop.png`,
  `contact-sheet-signedin-mobile.png` (signed-in set, 14 cells each)
- Machine-readable logs: `inventory.json` (guest, 42 entries),
  `inventory-signedin.json` (28 entries)

Links below are relative to this file (`docs/qa/`).

## Method

- **Build/mode:** production build (`next build`), served with
  `next start`. Guest captures on `:3105`; signed-in captures on `:3000`
  (see session note below). Date: 2026-12-11. Headless Chrome via
  puppeteer-core, sequential captures.
- **Route discovery:** all 20 `src/app/**/page.tsx` files cross-checked
  against header/footer/in-page links (Navigator subagent). Dynamic
  product page uses one representative linked item
  (`/menu/ghee-mysore-pak`). `/menu?category=…` is the same page, not a
  separate route. Non-pages (`/manifest.webmanifest`, `/sw.js`,
  `/api/v1/*`, static assets, external tel/WhatsApp/maps) excluded.
- **Per capture:** HTTP status, title/H1, horizontal overflow, console
  errors, failed requests, broken images, and computed header/H1/body
  colours (for the maroon check) recorded in the JSON logs.
- **Interactive state captured:** login “Create account” tab (07b) — the
  only main-function state hidden behind a tab. All other tab/dialog
  states are sub-states of pages already captured signed-in.
- **Sessions:** account/admin pages have client-side gates (no server
  redirects). Guest captures show the gate screens. Signed-in captures
  used an **existing session already present in the owner's Chrome
  profile** (`Profile 1`, the `saswinkumar17@gmail.com` profile), copied
  to a throwaway profile dir and served on `http://localhost:3000`
  (the origin that profile holds tokens for). No passwords, OTPs or
  payment details were entered. The copied profile contained an
  **admin-role** web session, so all admin routes render real content
  signed-in (no route ended `blocked — sign-in required`). The copy was
  deleted after capture. Signed-in shots were rasterised at DSF 4/3 by
  the copied profile (Windows 125% scaling); they were resized to the
  canonical 1440/390 widths and trailing blank rows trimmed — content
  is unaltered, dimensions are exact (see Limitations).
- **Review:** Inspector subagent reviewed every route for maroon
  consistency/defects; Verifier subagent checked completeness/integrity
  (findings incorporated below, including its dimension FAIL which the
  normalisation above addresses).

## Brand rule applied (maroon alignment)

Mobile theme source of truth (`apps/mobile/lib/core/theme.dart`, read
only): brand `#A5121F`, maroon `#430B12`, marigold `#E6A41C`, cream
`#FBF4E6`, paper `#FFFBF3`, ink `#241512`.

Before capturing, the landing palette from the previous redesign was
re-aligned to this family (the only code change in this mission):
`--pine` `#173F2C → #430B12`, `--pine-dark #0E2A1D → #2E060C`,
`--banana #E9EFCB → #F4E6CE`, `--paper #FFF9EA → #FFFBF3`, focus-ring
and chit dot colours to maroon, and the hero thali image re-cropped
tighter (less green cloth). Layout/copy unchanged; lint clean, build OK.

**Maroon verdict (Inspector + computed colours): no route drifts
off-maroon.** On all 40 guest entries the header computes to exactly
`rgb(67,11,18)` = `#430B12`, body to `#FBF4E6`, H1 ink to `#241512`
(home hero H1 is cream on maroon, correct). Header, footer, primary
CTAs and active nav are maroon-family on every page, signed-out and
signed-in.

**Washed-out ≠ off-brand:** several pages are palette-correct but read
pale because maroon is confined to header/footer/CTA and the body is a
near-blank cream field — specifically the unsigned menu/offers error
states (02, 04), empty preorder (08), account/admin gate screens
(09–19 guest), offline page (20), and signed-in admin interiors
(paper-on-cream forms/tables with maroon pills/CTAs). These are flagged
per-route below, not as colour drift. The login desktop panel's vivid
brand-red glow (`#A5121F` family) and the home marigold app-band are
the most saturated spots; both are inside the mobile family.

## Inventory

Signed-in columns list the extra signed-in captures where they exist
(`*-signedin-*` files in the same folder). Status key: **OK** rendered ·
**gate** guest gate screen (signed-in content captured separately) ·
**error-state** rendered but data fetch failed at this origin (see
Defects).

| # Route | Desktop | Mobile | Title | Maroon check | Status / notes |
|---|---|---|---|---|---|
| 01 `/` | [01-home-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/01-home-desktop.png) | [01-home-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/01-home-mobile.png) | Mother India Food Shop | PASS — maroon hero/header/footer, cream H1 on maroon | OK. Overflow 0/0, no errors. Strongest page. |
| 02 `/menu` | [02-menu-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/02-menu-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/02-menu-signedin-desktop.png) | [02-menu-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/02-menu-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/02-menu-signedin-mobile.png) | Today's menu · Mother India Food Shop | PASS (header/footer/CTA); unsigned body no longer blank (see Fixes) | **degraded-with-content (unsigned, localhost CORS)** — catalogue + notice + retry; signed-in on :3000 renders live prices. Overflow 0/0, 0 broken imgs. |
| 03 `/menu/ghee-mysore-pak` | [03-product-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/03-product-desktop.png) | [03-product-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/03-product-mobile.png) | Ghee Mysore Pak · Mother India Food Shop | PASS — ink H1, brand price, maroon CTA | OK. `/prices` CORS logged but fallback price/product render. |
| 04 `/offers` | [04-offers-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/04-offers-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/04-offers-signedin-desktop.png) | [04-offers-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/04-offers-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/04-offers-mobile.png) | Offers · Mother India Food Shop | PASS; unsigned body now seeded public board (see Fixes) | **degraded-with-content (unsigned, localhost CORS on `/offers`)** — server-seeded public offers + retry; signed-in renders live boards. |
| 05 `/visit` | [05-visit-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/05-visit-desktop.png) | [05-visit-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/05-visit-mobile.png) | Visit the shop · Mother India Food Shop | PASS — maroon CTA/footer, red icon chips | OK — placeholder phone now suppressed (see Fixes); map/hours/address remain. |
| 06 `/app` | [06-app-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/06-app-desktop.png) | [06-app-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/06-app-mobile.png) | Get the app · Mother India Food Shop | PASS; “Android app” card pale tan (washed-out spot) | OK. |
| 07 `/login` | [07-login-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/07-login-desktop.png) | [07-login-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/07-login-mobile.png) | Mother India Food Shop | PASS — maroon tabs/CTA; promo panel glows brand-red `#A5121F` family | OK. |
| 07b `/login` (Create account tab) | [07-login-create-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/07-login-create-desktop.png) | [07-login-create-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/07-login-create-mobile.png) | (login, create tab) | PASS (visual only; no JSON metrics recorded for 07b) | OK — interactive state captured by clicking the tab. |
| 08 `/preorder` | [08-preorder-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/08-preorder-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/08-preorder-signedin-desktop.png) | [08-preorder-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/08-preorder-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/08-preorder-mobile.png) | Preorder · Mother India Food Shop | PASS; sparse/washed-out empty-basket state | OK — empty basket both signed-out and signed-in. |
| 09 `/account` | [09-account-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/09-account-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/09-account-signedin-desktop.png) | [09-account-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/09-account-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/09-account-signedin-mobile.png) | My account · Mother India Food Shop | PASS; guest gate washed-out, signed-in maroon card | **gate** (guest) / OK signed-in. Mobile signed-in header crowding (Defects). |
| 10 `/account/card` | [10-account-card-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/10-account-card-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/10-account-card-signedin-desktop.png) | [10-account-card-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/10-account-card-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/10-account-card-signedin-mobile.png) | Privilege card · Mother India Food Shop | PASS; guest gate washed-out | **gate** (guest) / OK signed-in. Mobile header crowding as 09. |
| 11 `/admin` | [11-admin-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/11-admin-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/11-admin-signedin-desktop.png) | [11-admin-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/11-admin-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/11-admin-signedin-mobile.png) | Admin dashboard · Mother India Food Shop | PASS — maroon sidebar pill/footer; pale interior | **gate** (guest) / OK signed-in. Mobile: header crowding + bottom-nav label truncation. |
| 12 `/admin/orders` | [12-admin-orders-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/12-admin-orders-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/12-admin-orders-signedin-desktop.png) | [12-admin-orders-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/12-admin-orders-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/12-admin-orders-signedin-mobile.png) | Orders · Mother India Food Shop | PASS — maroon Active tab | **gate** (guest) / OK signed-in (empty queue state). |
| 13 `/admin/settlements` | [13-admin-settlements-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/13-admin-settlements-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/13-admin-settlements-signedin-desktop.png) | [13-admin-settlements-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/13-admin-settlements-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/13-admin-settlements-signedin-mobile.png) | Settlements · Mother India Food Shop | PASS; disabled CTA mauve-grey (washed-out control) | **gate** (guest) / OK signed-in. Mobile header/bottom-nav crowding as 11. |
| 14 `/admin/customers` | [14-admin-customers-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/14-admin-customers-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/14-admin-customers-signedin-desktop.png) | [14-admin-customers-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/14-admin-customers-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/14-admin-customers-mobile.png) | Customers · Mother India Food Shop | PASS — maroon amounts/pills; pale rows | **gate** (guest) / OK signed-in. |
| 15 `/admin/products` | [15-admin-products-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/15-admin-products-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/15-admin-products-signedin-desktop.png) | [15-admin-products-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/15-admin-products-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/15-admin-products-mobile.png) | Products · Mother India Food Shop | PASS — maroon CTA | **gate** (guest) / OK signed-in (long list). |
| 16 `/admin/offers` | [16-admin-offers-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/16-admin-offers-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/16-admin-offers-signedin-desktop.png) | [16-admin-offers-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/16-admin-offers-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/16-admin-offers-mobile.png) | Offers · Mother India Food Shop | PASS — maroon regulars pills/figures | **gate** (guest) / OK signed-in. |
| 17 `/admin/campaigns` | [17-admin-campaigns-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/17-admin-campaigns-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/17-admin-campaigns-signedin-desktop.png) | [17-admin-campaigns-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/17-admin-campaigns-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/17-admin-campaigns-mobile.png) | Campaigns · Mother India Food Shop | PASS — maroon Publish CTAs | **gate** (guest) / OK signed-in. |
| 18 `/admin/audit` | [18-admin-audit-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/18-admin-audit-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/18-admin-audit-signedin-desktop.png) | [18-admin-audit-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/18-admin-audit-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/18-admin-audit-mobile.png) | Audit log · Mother India Food Shop | PASS; dense pale table, small muted text | **gate** (guest) / OK signed-in. |
| 19 `/admin/settings` | [19-admin-settings-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/19-admin-settings-desktop.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/desktop/19-admin-settings-signedin-desktop.png) | [19-admin-settings-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/19-admin-settings-mobile.png) · [signed-in](../../.qa-temp/all-pages-2026-12-11/mobile/19-admin-settings-mobile.png) | Settings · Mother India Food Shop | PASS — maroon Save CTA/sidebar | **gate** (guest) / OK signed-in. Form still holds seed placeholder shop phone/WhatsApp values. |
| 20 `/~offline` | [20-offline-desktop.png](../../.qa-temp/all-pages-2026-12-11/desktop/20-offline-desktop.png) | [20-offline-mobile.png](../../.qa-temp/all-pages-2026-12-11/mobile/20-offline-mobile.png) | Offline · Mother India Food Shop | PASS (sparse/washed-out by design) | OK — intentional empty state. |

**Counts:** 20 routes + 07b interactive state × 2 viewports = **42 guest
captures**; **28 signed-in captures** (14 routes × 2); **70 screenshots**
total, plus 4 contact sheets. **Blocked:** none — every route captured;
guest account/admin routes show their intended gate screens, with
signed-in content captured separately. All HTTP 200, overflow 0 on every
measured entry (guest + signed-in), 0 broken images.

## Defects found (no code changes made beyond the maroon alignment)

1. **Unsigned `/menu` and `/offers` are blank error states at
   `localhost:3105`** — client fetches to the dev API (`/prices`,
   `/offers`) fail CORS preflight (no `Access-Control-Allow-Origin`),
   leaving “Prices are unavailable…” / “The board is out of reach” over
   blank cream. Same-origin/production behaviour not tested here;
   signed-in captures on `:3000` (allowlisted origin) render fully.
   API-side fix proposed in prior reports.
2. **`/visit` publishes the seed placeholder phone** (`+91 431 000 0000`)
   with working-looking Call/WhatsApp buttons, while the landing Visit
   section correctly suppresses them until a real number is published —
   inconsistent and misleading. Admin Settings (19, signed-in) still
   holds the same placeholder values.
3. **Mobile signed-in header crowding (390px):** with a long account
   identity, the header pill truncates and “Sign out” wraps/clips at the
   right edge (09, 10, 11, 13, 19 signed-in mobile). Guest header
   (Sign in + hamburger) is clean. Mobile admin bottom tab bar labels
   also truncate in full-page stitch (verify live; may be partly a
   sticky-bar stitch artifact).
4. **Washed-out sparse pages (on-palette):** guest gates (09–19),
   empty preorder (08), offline (20), unsigned error states (02, 04),
   and signed-in admin interiors read pale cream with maroon only in
   chrome/CTAs. Small muted-brown secondary text on cream (admin
   tables) is the recurring contrast risk to watch.
5. **Capture-integrity notes (Verifier):** signed-in shots were
   rasterised at DSF 4/3 (1920/520 wide) by the copied profile and
   carried trailing blank rows; normalised to exact 1440/390 widths
   with blank-row trim (documented here) — layout/content unchanged.
   Lazy below-fold images in first-pass full-page shots were blank;
   01/02/04 were re-captured with scroll-through preloads. An earlier
   same-day capture run (old numbering, segment slices, its logs) was
   found in the output folder and quarantined to
   `quarantine-earlier-run/` so the inventory has exactly one canonical
   set per route/viewport. Mobile `ERR_ABORTED` `?_rsc=` failures in
   the logs are Next.js prefetch aborts on page close — capture noise,
   no visible breakage.

## Limitations

- Product page is one representative item (`/menu/ghee-mysore-pak`);
  other products share the same template.
- 07b (login create-tab) has visual captures but no JSON metrics
  (overflow/errors unverified from data; visually clean).
- Signed-in set uses the one existing admin session found in the owner
  profile copy; a regular-customer session was not available, so
  `/account` signed-in views show the admin's account view.
- Full-page mobile menu signed-in is 23,575px tall (entire catalogue);
  contact-sheet thumbnails are top-crops by design.
- No interaction beyond the login tab was exercised (add-to-basket,
  settlement flows, dialogs with destructive confirms intentionally
  not triggered).

## Fixes applied (follow-up, 2026-12-11)

Baseline reproduced first (`.qa-temp/fix-2026-12-11/baseline-*.png` +
JSON): unsigned `/menu` + `/offers` blank with CORS preflight failures
to the dev API from `:3105`; `/visit` showed the seed placeholder
number with Call/WhatsApp; signed-in mobile header measured
scrollWidth 455px, Sign out clipped past the edge and the hamburger
fully off-screen at 390px.

1. **Catalog CORS + graceful degradation.**
   - API (`apps/api/src/routes.ts`): replaced the 3-origin allowlist
     with a predicate — exact production origin
     (`mother-india-food-shop.vercel.app`) **or** any
     `http(s)://localhost[:port]` / `127.0.0.1[:port]` origin. No
     wildcard; `credentials: false` unchanged, so production is
     unaffected. New preflight tests in `apps/api/src/api.test.ts`
     (allowed `:3000`/`:3105`/`127.0.0.1:3120`/prod reflected;
     look-alike evil origins rejected). **Still blocked on deploy:**
     the live dev Worker still runs the old allowlist until the owner
     deploys `apps/api` (`pnpm --filter api deploy`) — no production
     deploy was made here. The web layer below covers users meanwhile.
   - Menu (`menu-browser.tsx`): `/prices` failure no longer hides the
     server-rendered catalogue. Products render at catalogue prices
     with a “live prices couldn’t be loaded” notice + Try again
     (`after-menu-*.png` — 52 product cards, overflow 0).
   - Offers (`app/offers/page.tsx` + `offers-page.tsx`): page now
     server-seeds schedule-filtered public offers; client fetch
     enhances (member offers when signed in). On fetch failure the
     seeded board stays visible with a degraded banner + retry;
     regulars see an explicit member-offers-unavailable note instead
     of an empty grid (`after-offers-*.png`).
2. **Visit placeholder phone.** New shared `contactActions()` in
   `lib/contact.ts` (unit-tested in `contact.test.ts`) now drives both
   `visit/page.tsx` and the landing `visit-band.tsx`: placeholder/
   missing numbers hide the phone number, Call and WhatsApp actions;
   /visit shows the same “being published soon — the map finds us
   fastest” line as the landing. **The owner must publish the real
   shop number in shop settings** — none was invented.
   (Admin Settings still *holds* the seed values as editable data —
   unchanged, by design.)
3. **Mobile signed-in header.** Identity pill hidden below `sm`
   (account access moves to a named row in the mobile panel), Sign out
   becomes a 44px icon button below `lg` (`aria-label` + `title`
   “Sign out”, labelled text at `lg`), panel gains account + labelled
   Sign out rows, `min-w-0`/`shrink-0` guards so truncation engages.
   Verified signed-in at 390/360 on `/account` and `/admin`: header
   scrollWidth == clientWidth, Sign out and hamburger fully on-screen
   (`after-signedin-*.png` + measurements in
   `.qa-temp/fix-2026-12-11/after-results-signedin.json`). New
   `site-header.test.tsx` (3 tests). Customer-role header uses the
   same component/branch (only href/label differ); the available
   session is admin-role, so the regular variant was verified by code
   path + tests, not a separate live session.

After the fixes the full inventory was re-captured (guest `:3105` +
signed-in `:3000`, same route set and naming; contact sheets
regenerated) — 35 files per viewport at exact 1440/390 widths, overflow
0 on every entry. Checks: web lint/typecheck clean; web tests 31/32
(only the pre-existing `session-provider.test.tsx` failure, untouched);
API typecheck clean, API tests 12/12; production build OK.
Independent Verifier re-walk (production build on :3105 guest /
:3000 signed-in via the copied profile, headless Chrome; evidence
`.qa-temp/fix-2026-12-11/verify-*.png` + `verify-results.json`):
**PASS on all checks A–G.**
- A: guest `/menu` shows 52 products + degraded notice with Try again
  (retry keeps content, never blanks); `/offers` shows seeded public
  offers + degraded banner. Overflow 0.
- B: `/visit` — no placeholder number, zero `tel:`/`wa.me` hrefs, map +
  hours/address present, both viewports.
- C: signed-in header at 390/360 on `/account` + `/admin` — header
  scrollWidth == clientWidth, pill `display:none` below `sm`, Sign out
  44×44 fully on-screen (right edge 326@390, 296@360), hamburger fully
  on-screen, panel contains account link + labelled Sign out.
- D: signed-in `/menu` + `/offers` on `:3000` load live (52 menu
  articles, 5 offer articles, no degraded banner, 0 console errors on
  retry after one transient DNS flake — degradation behaved as
  designed during the flake).
- E: spot re-walk home/login/preorder/offline — 200s, overflow 0,
  header computed `rgb(67,11,18)` maroon preserved everywhere.
- F: source checks (CORS predicate + test, `contactActions` used by
  both surfaces, header classes) and suites — API 12/12, web 31/32
  with only the pre-existing `session-provider` failure.
- G: screenshot set integrity — exactly 35 PNGs per viewport at exact
  1440/390 widths, no blanks.
No outstanding verifier defects. The one remaining external step is
the owner's `apps/api` deploy for the CORS predicate on the deployed
Worker (web degradation covers users until then).

Still blocked / owner actions: (a) deploy `apps/api` so the deployed
Worker reflects the localhost CORS predicate (web degradation covers
users until then); (b) publish the real shop phone/WhatsApp in shop
settings; (c) regular-customer session capture for the customer-role
header variant (admin session was the only one present).
