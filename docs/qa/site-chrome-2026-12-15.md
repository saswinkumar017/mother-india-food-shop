# Unified site chrome + full-site QA — 2026-12-15

- **Verdict:** Pass. `/` remains the pixel-ported landing; every public `(site)` route now shares the same auth-aware reference chrome. All required routes, auth states, journeys and responsive checks pass.
- **Scope:** `apps/web` only. No mobile app files were changed in this pass; pre-existing mobile work in the working tree was left intact. No commits or pushes.
- **Server:** production build (`pnpm --filter web build`) served at `http://127.0.0.1:3110`.
- **Evidence:** `.qa-temp/e2e/` (screenshots, JSON logs, harnesses), plus preserved before/after captures in `.qa-temp/chrome/`.

## 1. Decision

1. **One header component, two render variants.** `BrandHeader` owns navigation, active state, auth state, language toggle (landing only), mobile panel and sign-out. `variant="landing"` renders the exact reference classes; `variant="site"` renders `mi-chrome-*` classes. The auth/nav logic is shared; only presentation differs.
2. **Keep both root layouts.** `(landing)` keeps its reference fonts, `landing.css`, sprite and markup. `(site)` keeps the app fonts, Tailwind/global styles, footer and service-worker shell. `site-chrome.css` is scoped to `.mi-chrome`, so landing CSS cannot leak into shop/admin pages.
3. **Accept a full document reload when crossing `/` ↔ `(site)`.** This is the cost of keeping the reference landing isolated. It also guarantees no shared styling or provider state leaks between the two trees. Documented in both layouts.
4. **Auth must never guess.** `SessionProvider` exposes `ready` (stored session read) and `roleReady` (`/me` role confirmed). The header renders a neutral pulse until `ready`; admin gates wait for `roleReady`. A stored session immediately renders the authenticated identity, so “Sign in” never flashes.
5. **Same-origin browser API.** Browser calls use `/api/v1`, proxied by the existing Next rewrite to the Worker. Server-rendered public content keeps the environment base URL. This removes CORS from the browser path.

## 2. Files central to the change

### New

| File | Purpose |
| --- | --- |
| `apps/web/src/components/brand-header.tsx` | Shared auth-aware header with `landing`/`site` variants, active nav, mobile panel, sign-out. |
| `apps/web/src/components/site-chrome.css` | Scoped `.mi-chrome` styles and breakpoints aligned to the landing. |
| `apps/web/src/components/brand-sprite.tsx` | Shared icon sprite for site chrome. |
| `apps/web/src/components/brand-icon.tsx` | Sprite `<use>` wrapper. |
| `apps/web/src/components/brand-language.ts` | Landing language state/announcement helpers. |
| `apps/web/src/components/brand-header.test.tsx` | Header variant, active-state and auth-state tests. |
| `apps/web/src/components/session-provider.test.tsx` | Resolving, authenticated fallback and sign-out tests. |
| `apps/web/src/lib/api-config.ts` | Same-origin browser API base. |

### Changed

| File | Change |
| --- | --- |
| `apps/web/src/app/(landing)/layout.tsx` | Mounts `SessionProvider`, renders `BrandHeader variant="landing"`, declares crest icons. |
| `apps/web/src/app/(site)/layout.tsx` | Renders shared sprite and `BrandHeader variant="site"`, imports scoped chrome CSS. Documents the cross-tree reload trade-off. |
| `apps/web/src/app/(landing)/landing.css` | Appended auth/mobile styles only; reference desktop geometry preserved. |
| `apps/web/src/components/menu-browser.tsx` | Renders catalogue cards immediately, shows a small live-price status instead of skeleton cards, uses `--mi-head` for sticky offset. |
| `apps/web/src/components/session-provider.tsx` | `ready`/`roleReady`, immediate authenticated fallback, race handling, 4s settle, cache/IDB wipe on sign-out. |
| `apps/web/src/components/admin/admin-shell.tsx` | Waits for `roleReady`, updated gate copy, sticky offset follows `--mi-head`. |
| `apps/web/src/app/(site)/login/login.css` | Header-aware minimum height. |

### Removed

| File | Reason |
| --- | --- |
| `apps/web/src/components/site-header.tsx` | Replaced by shared `BrandHeader`. |
| `apps/web/src/components/landing-header.tsx` | Replaced by shared `BrandHeader`. |
| `apps/web/src/components/site-header.test.tsx` | Replaced by `brand-header.test.tsx`. |

## 3. Header states

| Visitor | `/` (landing) | `(site)` pages | `/admin` |
| --- | --- | --- | --- |
| Guest | “Sign in” pill → `/login`; icon-only at ≤735px | Same pill, English labels | Shared header + “Admin access only” gate |
| Regular | Name pill → `/account` + sign-out | Same | Shared header + gate; “Sign in as admin” |
| Admin | “Admin console” pill → `/admin` + sign-out | Same | Shared header + `AdminShell` |
| Resolving | Neutral pulse, never “Sign in” | Neutral pulse, never “Sign in” | Gate waits for `/me` role |

The site variant is English-only by design, matching the legacy site header. The bilingual toggle remains a landing feature.

### Header parity

| Width | Landing height | Site height | Result |
| ---: | ---: | ---: | --- |
| 1440 | 96.5px | 96.5px | Logo, nav, sign and computed type/padding/gap match. |
| 768 | 75px | 75px | Match. |
| 390 | 68px | 68px | Match; both show icon-only auth and burger. |

Only intentional computed differences remain:

- Active nav color in the parity diff is the first link (Home): it is red on `/` because it is active, and ink on `/menu` because it is inactive. The active treatment itself matches.
- Landing has the language toggle; site does not, so utilities width differs.
- Landing shows the globe icon; site hides it.

Evidence: `.qa-temp/e2e/shots/headers/landing-*.png` and `site-*.png`.

## 4. Route coverage

`21 routes × 3 widths = 63 page loads`, plus the signed-in auth passes. Every load was checked for status, document overflow, broken images, console warnings/errors, page errors and failed requests.

| Route | 390 | 768 | 1440 | Notes |
| --- | --- | --- | --- | --- |
| `/` | 200 | 200 | 200 | Landing variant, h1 guardrail checked. |
| `/menu` | 200 | 200 | 200 | 52 cards, filters, search, basket. |
| `/menu/ghee-mysore-pak` | 200 | 200 | 200 | Detail, add to basket, breadcrumb. |
| `/offers` | 200 | 200 | 200 | Public cards + member CTA. |
| `/visit` | 200 | 200 | 200 | Map CTA; phone placeholder note. |
| `/app` | 200 | 200 | 200 | Install guidance. |
| `/login` | 200 | 200 | 200 | Tabs, Google entry, error path. |
| `/account` | 200 | 200 | 200 | Guest gate / signed-in card. |
| `/account/card` | 200 | 200 | 200 | Card view. |
| `/preorder` | 200 | 200 | 200 | Empty basket + guest block. |
| `/admin` | 304 | 304 | 304 | Access gate when signed out; 200 signed in. |
| `/admin/orders` | 304 | 304 | 304 | Gate when signed out; queue signed in. |
| `/admin/products` | 304 | 304 | 304 | Gate signed out. |
| `/admin/offers` | 304 | 304 | 304 | Gate signed out. |
| `/admin/customers` | 304 | 304 | 304 | Gate signed out. |
| `/admin/campaigns` | 304 | 304 | 304 | Gate signed out. |
| `/admin/settings` | 304 | 304 | 304 | Gate signed out. |
| `/admin/settlements` | 304 | 304 | 304 | Gate signed out. |
| `/admin/audit` | 304 | 304 | 304 | Gate signed out. |
| `/~offline` | 200 | 200 | 200 | Offline guidance. |
| `/this-page-does-not-exist` | 404 | 404 | 404 | Expected 404 page. |

Across all 63 loads:

- **Horizontal overflow:** 0 on every route and width.
- **Page errors:** 0.
- **Console errors/warnings:** 0 after the favicon fix.
- **Failed requests:** none except the intentional 404 document.
- **Max CLS:** 0.0484 (`/menu` at 390), below the 0.1 “good” threshold.
- **Broken images:** 0 after decode; one lazy `trichy.webp` instance can read as incomplete if sampled before decode (both copies decode to 2172×349).

Screenshots: `.qa-temp/e2e/shots/{390,768,1440}/` — one per route, with `/menu` split into top/mid/bottom because its document height exceeds 5200px.

## 5. Auth verification

Signed-in runs used a stubbed Supabase session plus intercepted `/me` and admin endpoints. See limitations in §8.

| Check | Result |
| --- | --- |
| “Sign in” ever visible while a stored session resolves | **0 occurrences** across 9 regular routes, 80–105 samples per route |
| Guest header | Sign-in pill, no account/sign-out |
| Regular header | “Avery” → `/account`, sign-out visible |
| Admin header | “Admin console” → `/admin`, sign-out visible |
| Account data | Name, balance, order history and statement all rendered |
| Regular `/admin` | “Admin access only”, “Sign in with an admin account…”, no admin tools |
| Admin routes | All 9 admin pages rendered for the admin role |
| Admin order queue | Active/Completed/Cancelled/All filters work; “Mark confirmed” sent `POST /api/v1/orders/ord-qa-1/status` with `{status:"confirmed"}` and refreshed |
| Sign-out from every route | `/`, `/menu`, `/offers`, `/visit`, `/app`, `/account`, `/login`, `/admin`: all clicked, session cleared, header returned to “Sign in” |
| Mobile sign-out | Panel button cleared session and restored guest header |
| Mobile admin panel | Shows “Admin console” link → `/admin` |
| Admin gate flash | Gate waits for `roleReady`; no access-gate flash while role resolves |

Evidence: `.qa-temp/e2e/auth.json` and `.qa-temp/e2e/shots/auth-1440/`, `auth-390/`.

## 6. Interaction journeys

`38/38` checks passed (`node .qa-temp/e2e/journeys.mjs`).

| Area | Checks and result |
| --- | --- |
| Landing chrome | Active nav = Home only; reference header; crest `/images/logo.png`; 0 overflow; h1 box exact. |
| Landing footer | All footer destinations resolve. |
| Language | EN→TA, labels swap, `mi-language=ta` persists after reload, h1 becomes Tamil. |
| Header links | Landing header reaches `/menu`, `/offers`, `/visit`, `/app`. |
| Active state | `/`, `/menu`, `/menu/[slug]`, `/offers`, `/visit`, `/app` each expose exactly one `aria-current`, derived from pathname. |
| Menu | 52 cards immediately, 0 skeletons; 0 broken images; search 52→5; Bakery chip 52→25; card links to product. |
| Product / basket | Detail renders; add persists one line at ₹103.50; “Added” confirmation; “Go to basket” reaches `/preorder`. |
| Guest preorder | “Sign in as a regular customer to preorder” message. |
| Offers | 2 public cards; member sign-in CTA reaches `/login`. |
| Visit | Safe map CTA (`_blank`, `noreferrer`); phone placeholder policy shown; WhatsApp hidden while the number is a placeholder. |
| App | Install guidance and link to menu. |
| Login | Email, password, Google entry and both tabs; bad credentials show “Email or password is incorrect”; sign-up asks for name. |
| 404 / offline | Unknown route returns 404 with a way back; `/~offline` shows saved-data guidance. |
| Keyboard | Tab order starts at “Skip to content”, reaches the header, 9 visible focus stops, all with outlines. |
| Back/forward | `/menu` → detail → back → forward preserves history. |
| Zoom / widths | 0 horizontal overflow at 2400, 1920, 1440, 1280, 960, 768, 480, 390, 360 and 320px. |

### Dead links and assets

- Crawled all 21 routes: **60 unique same-origin links**, including all 52 product pages. **0 returned ≥400.**
- `/manifest.webmanifest`, `/sw.js`, `/images/logo.png`, `/images/banquet.webp` all return 200.
- External map/WhatsApp destinations were not fetched; map URL is well-formed and opens safely.

## 7. Landing guardrail

Fresh-context measurements (no language leakage between runs):

| Case | Document height | H1 box | Overflow | Broken images |
| --- | ---: | --- | ---: | ---: |
| EN 1440 | 3876 | `103.69, 213.09, 603.97 × 201.03` | 0 | 0 after decode |
| TA 1440 | 3906 | `103.69, 210.72, 603.97 × 208.36` | 0 | 0 |
| EN 390 | 4525 | `51.91, 107, 286.17 × 109.89` | 0 | 0 after decode |
| TA 390 | 4601 | `93.70, 107, 202.58 × 98.94` | 0 | 0 |

The reference h1 geometry is unchanged (`103.69, 213.09, 603.97 × 201.03` at EN 1440). Hero and section positions match the signed-off port. The only section delta remains the sanctioned live-offers block: `.promos` is taller than the static reference (EN 1440 145→231px, TA 1440 139→255px). This was documented in `docs/qa/landing-port-2026-12-14.md`.

The landing now declares `icons: /images/logo.png`, removing the intermittent `/favicon.ico` 404 and its console error. No visual change.

## 8. Defects

### Fixed during this work

| # | Severity | Defect / repro | Evidence | Fix |
| --- | --- | --- | --- | --- |
| 1 | Medium | At 390px the guest “Sign in” and admin “Admin console” labels wrapped inside the 44px circle and clipped. Repro: `/menu` at 390, or signed-in admin at 390. | Before: `.qa-temp/chrome/m390-menu.png`; after: `.qa-temp/e2e/shots/390/menu.png`, `.qa-temp/e2e/shots/auth-390/mobile_admin_panel.png` | Wrapped the labels in spans so the existing mobile rule hides them; icon-only circle now matches landing. Accessible name remains from `aria-label`. |
| 2 | High | Menu live prices failed in the browser because the API was called cross-origin. | `/api/v1/prices` now 200; `/api/v1/me` 401 as expected. | Browser API base switched to same-origin `/api/v1`; existing Next rewrite proxies to the Worker. |
| 3 | High | `/menu` showed six blank beige `animate-pulse` cards at 1440 while `/prices` loaded. | Cause: skeleton grid keyed to price fetch. After: 52 cards, 0 skeletons. | Render catalogue cards immediately at catalogue prices; show a small “Live prices…” status and update in place. |
| 4 | Medium | A stored signed-in session could flash “Sign in” before storage/role resolved. | 0 flashes across 9 routes, 80–105 samples each. | `SessionProvider.ready`; immediate authenticated fallback from the stored session; `/me` confirms role; 4s settle guard. |
| 5 | Medium | Admin pages could flash the access gate while `/me` resolved. | Gate waits for `roleReady`; admin pages render after role confirmation. | Added `roleReady` and made `AdminShell` wait for it; header shows the resolving pulse meanwhile. |
| 6 | Low | Sticky offsets were stale after the header height changed (`/menu` filter bar, `/login` minimum height, admin sidebar). | Menu/login/admin layouts align below the 68–96.5px header at all widths. | Use `var(--mi-head)` for dependent offsets. |
| 7 | Low | Stale admin gate copy referenced the removed demo role switcher. | Copy now: “Sign in with an admin account to open the counter tools.” | Updated `admin-shell.tsx`; removed demo-role language. |
| 8 | Low | Landing requested `/favicon.ico` and logged a 404. | Final sweep: 0 console errors, 0 failed requests. | Declared `icons` in the landing metadata, matching the site layout. |

### Open / accepted

| Item | Severity | Status and rationale |
| --- | --- | --- |
| Phone and WhatsApp CTAs hidden on `/visit` | Low (data) | The bundled shop number is a placeholder (`...000 0000`). `contactActions` deliberately suppresses fake `tel:`/`wa.me` targets. `/visit` shows “Our phone number is being published soon” and keeps the map CTA. Owner must publish a real number in shop settings to unlock call/WhatsApp. |
| `/` ↔ `(site)` navigation is a full reload | Low (accepted) | Deliberate isolation trade-off. Removes CSS/provider leakage without merging two very different roots. Revisit only if a future layout merge can preserve the landing pixel port. |
| Live promos section taller than the static reference | Low (accepted) | Live offers replace the static promo cards; sanctioned in `docs/qa/landing-port-2026-12-14.md`. |
| 280px viewport overflows by 19px on `/` | Out of scope | Below the supported 320px minimum. 320–2400px all pass; changing it would disturb the signed-off landing geometry. |
| `trichy.webp` can read as “broken” in immediate image counts | Not a defect | Lazy image below the fold. Both copies decode to 2172×349; no failed requests. |
| Real Supabase email/Google auth with live credentials | Test limitation | Auth states and error paths were tested with a stubbed session and intercepted `/me`/admin endpoints. The Google button and error messaging were verified; a full OAuth round-trip needs a non-production test account. |
| Full admin CRUD | Test limitation | All admin pages render; order filtering and the status mutation were exercised. Products/offers/campaigns/settings/settlements forms were inspected but not every mutation was submitted. |
| PWA install prompt / true offline network loss | Test limitation | Manifest, service worker, icons and install guidance return 200; `/~offline` renders. The browser install prompt and physical network-offline state were not automated. |

## 9. Validation commands

| Command | Result |
| --- | --- |
| `pnpm --filter web lint` | Exit 0, no warnings. |
| `pnpm --filter web typecheck` | Exit 0. |
| `pnpm --filter web test` | 12 files, 43 tests passed. |
| `pnpm --filter web build` | Exit 0; 74 static pages generated. |
| `node .qa-temp/e2e/auth.mjs` | Exit 0; 0 flashes, 0 page/console errors, all sign-outs clear. |
| `node .qa-temp/e2e/journeys.mjs` | 38 passed, 0 failed. |
| `node .qa-temp/e2e/header.mjs` | Heights 96.5/75/68 match; only intentional diffs. |
| `node .qa-temp/e2e/landing-final.mjs` | H1 exact; overflow 0; doc heights 3876/3906/4525/4601. |
| `node .qa-temp/e2e/sweep.mjs` | 63 loads; 0 overflow, 0 page errors, 0 console errors, 0 failed non-404 requests. |

## 10. Evidence index

| Path | Contents |
| --- | --- |
| `.qa-temp/e2e/sweep.json`, `sweep.log` | Final 390/768/1440 route matrix and logs. |
| `.qa-temp/e2e/auth.json` | Header states, flash samples, account/admin/sign-out results. |
| `.qa-temp/e2e/journeys.json` | 38 interaction checks, zoom rows, tab order, nav results. |
| `.qa-temp/e2e/landing-final.json` | Fresh-context landing measurements and per-case console/network logs. |
| `.qa-temp/e2e/shots/{390,768,1440}/` | One screenshot per route per size (menu split top/mid/bottom). |
| `.qa-temp/e2e/shots/auth-1440/`, `auth-390/` | Signed-in regular/admin routes, mobile panel, mobile admin. |
| `.qa-temp/e2e/shots/headers/` | Landing vs site header crops at 1440/768/390. |
| `.qa-temp/e2e/shots/final-landing/` | Fresh EN/TA landing fold and full-page captures. |
| `.qa-temp/chrome/before-menu-1440.png`, `after2-menu-1440.png` | Old maroon site header vs unified cream chrome. |
| `.qa-temp/chrome/m390-menu.png` | Preserved before capture of the clipped mobile sign-in label. |
| `.qa-temp/landing-ref/verify/` | Signed-off landing reference captures and parity data. |
| `docs/qa/landing-port-2026-12-14.md` | Prior landing port sign-off and sanctioned deviations. |

## 11. Remaining work

1. Publish the real shop phone/WhatsApp number so `/visit` can expose call and WhatsApp CTAs.
2. Optionally run a real-credential email/OAuth round-trip once a non-production account is available.
3. Optionally exercise the remaining admin mutations (product/offer/campaign/settings/settlement forms) with seeded data.
4. Defer any layout merge until it can preserve the landing pixel port; the current full reload is intentional.
