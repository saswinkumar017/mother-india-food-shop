# Landing page redesign — 2026-12-11

Scope: the whole public landing page in `apps/web` (all sections, shared
header/footer, and the global styles they depend on). The hero built on
2026-12-10 (`docs/qa/landing-hero-2026-12-10.md`) is kept as the
centerpiece. No mobile files touched, no commits.

## Baseline defects (walker + auditor + main-agent walk)

Evidence: `.qa-temp/landing-concepts/baseline2-*.png`; walker artifacts
in the session Temp `landing-walker/` folder. Page height was
**10,357px desktop / 13,359px mobile** with 10 sections and a live
WebGL canvas.

- **SweetExplorer halwa CTAs 404** against the live catalogue
  (`/menu/wheat-halwa`, `/menu/carrot-halwa` — real slugs are
  `…-sheet`); they only worked against the seed fallback.
- **CounterStory** was a 400vh scroll-jack: blank maroon entry frame,
  double-exposed text mid-transition, all four chapters present in the
  accessibility tree at once, chapter H3s larger than every H2.
- **Offers rendered empty** from any non-allowlisted origin: client
  fetch to the API fails CORS on `localhost` (worker sends no
  `Access-Control-Allow-Origin`), leaving an error sentence and no
  retry. Same failure mode hid the menu page products (walker).
- **Three.js on the landing page** for a hover effect: displacement
  gallery canvas rendered continuously, double-loading the same four
  photos; ~2.5 MB cold transfer.
- **Data lies by hard-coding:** "10%" in four places (only the hero read
  `shop.discountRateBps`), "Four shelves" sliced to 4 categories with
  positional (mislabelling-prone) photos and counts including
  unavailable products, a fake evergreen festival band when no campaign
  was live, JSON-LD `openingHours` hard-coded, and the placeholder
  phone `+91 431 000 0000` published as tel:/WhatsApp/JSON-LD.
- **Header:** duplicate mobile navigation (pill row **and** hamburger,
  links tabbable twice), 32–40px targets, bare-text sign-out (~18px),
  unverified "EST. 1998", untruncated account name.
- **Footer:** public "Admin" link, slogan as `<h2>`, ~18–20px links,
  infinite marquee, giant watermark type.
- **Global a11y:** marigold focus ring = 1.98:1 on cream; Tamil text
  missing `lang="ta"` almost everywhere; three marquees with
  hover-only pause; demo ledger showing ₹0.00 rows above a ₹162.00
  balance; privilege card mock presented as the visitor's own card.

## Redesign decisions

New page order (mobile-first, one honest job per section):
**Hero → Categories → Featured products → A day at the counter →
Privilege card → Live campaign (only when live) → Offers → Visit →
Get the app.**

- **Categories** (`counter-categories.tsx`): real menu data — active
  categories sorted by `sortOrder`, photos keyed by slug, counts of
  *available* products only, Tamil names with `lang="ta"`.
- **Featured products** (`featured-products.tsx`): real catalogue
  products (featured first, then shelf order), linked by actual
  `slug` — replaces the WebGL SweetExplorer and its 404s entirely.
- **A day at the counter** (`day-at-counter.tsx`): the old 4-scene
  scroll-jack becomes three static, readable cards in DOM order.
- **Privilege** (`privilege-section.tsx`): PrivilegeBand + LedgerTicker
  merged into one section. The sample statement is labelled as a
  sample and its lines sum correctly (+₹162.00 − discount − payment =
  ₹0.00, discount computed from `shop.discountRateBps`). CTA matches
  the visitor's role (guest → sign in, regular → card, admin →
  console) instead of showing a fake personal card to everyone.
- **Campaign** (`campaign-section.tsx`): rendered only when a
  published campaign is inside its schedule window (checked in
  `page.tsx` via `isWithinSchedule`); CTA href and image URL are
  validated to internal paths. No invented evergreen band.
- **Offers** (`offers-section.tsx` + `getOffersContent` in
  `lib/public-content.ts`): server-rendered from `/content/offers`
  with seed fallback. No client fetch, no skeleton, no CORS failure
  from localhost, works with JavaScript disabled. The loader
  re-filters by schedule/active because the API snapshot only filters
  by audience (API-side fix proposed below). Cards link to `/offers`;
  the regulars teaser hides at zero.
- **Visit** (`visit-band.tsx`): jalebi photo, real hours/address;
  phone/WhatsApp CTAs render only when the published number is not
  the seed placeholder (`lib/contact.ts`); always links onward to
  `/visit` and the map.
- **Header** (rewritten): one mobile pattern (hamburger panel with
  `aria-controls`, Escape-to-close, close-on-navigation), all targets
  ≥44px, logo image, no "EST. 1998", truncated account name.
- **Footer** (rewritten): slogan is a `<p>`, Explore is a labelled
  `<nav>` with a real `<h2>`, 44px links, no Admin link, no marquee,
  no watermark; placeholder phone omitted.
- **Global focus** (`globals.css`): dual indicator — marigold outline
  plus maroon ring — ≥3:1 on both cream and maroon surfaces.
- **Removed as obsolete** (verified zero importers outside `page.tsx`
  before deletion): `counter-bento`, `counter-story`, `sweet-explorer`,
  `privilege-band`, `ledger-ticker`, `festival-band`, `offers-strip`,
  `halwa-band` (already dead), `theme-switcher` (already dead),
  `fresh-ticker`, `wave-divider`, `kolam-draw`, and both
  `components/three/*` WebGL scenes. Landing now ships **zero
  canvases and no three.js**. CSS classes deleted only after a
  site-wide grep showed zero remaining usages (`marquee-track`,
  `float-slow`, `parallax-*`, `torn-top`, `type-breathe`, `reveal-up`,
  `kolam-path*`); classes still used by other pages were kept
  (`noise`, `kolam`, `tilt-card`, `campaign-theme`).
- **Images:** hero art from 2026-12-10 kept. The unused Gemini thali
  concept (`.qa-temp/landing-concepts/concept-thali-mandala.png`) is
  now the third day-at-the-counter card as
  `public/images/thali-festive.jpg` (1800px, 393 KB). Category thumbs
  keyed by slug; sweets thumb switched from the glare-affected
  Mysore-pak photo to laddu after screenshot review.

## Verification (main agent)

- `pnpm --filter web lint` — clean (after fixing two purity-rule
  findings in the new code: schedule check moved to a lib helper,
  header close-on-navigation uses render-time state adjustment).
- `pnpm --filter web typecheck` — clean.
- `pnpm --filter web test` — **21/22 pass**; the one failure is the
  pre-existing `session-provider.test.tsx` (untouched, unrelated
  stack in `session-provider.tsx:100`).
- `pnpm --filter web build` — succeeds.
- Production build re-walked with headless Chrome
  (`.qa-temp/landing-concepts/final2-*.png`,
  `redesign1-*-sec*.png`): page height **6,457px desktop /
  11,062px mobile** (was 10,357 / 13,359), **0 canvases**, no
  horizontal overflow at 1366/390/320, all sections render with
  imagery, offers + featured products present in initial HTML with
  JavaScript disabled, mobile menu opens/closes on Escape with panel
  links listed once, header/footer targets measured ≥44px, every
  landing href collected (featured links use real API slugs).
- Independent verifier subagent re-walk (production build on :3103,
  headless Chrome; artifacts in session Temp `landing-verify/`):
  **PASS on checks 1–4, 6, 7, 9; check 5 partial; check 8 failed on
  one Medium defect** — every section renders at 1366/390/320 widths
  with zero overflow, 0 canvases, no three.js resources (cold load
  1.33 MB: JS 241 KB transfer, fonts 415 KB, images 631 KB); offers
  and featured products present with JavaScript disabled; all 15
  internal hrefs return 200 (including real featured-product slugs);
  hero pills work by keyboard/touch with correct `aria-pressed` and
  live-region swaps; 22-stop Tab journey shows the dual focus ring;
  reduced motion collapses animations without breaking layout; one
  H1, no heading skips, 12 `lang="ta"` nodes and zero visible Tamil
  without the attribute; meta values consistent with shop data;
  campaign chip and band agree and are schedule-gated.
  Defects and their resolution:
  - **Medium — placeholder WhatsApp float (FIXED after verification).**
    `FloatingOrder` rendered `wa.me/914310000000` on the landing page
    with no placeholder guard. Added the same `isPlaceholderPhone`
    guard used by VisitBand (`floating-order.tsx` now returns null
    for placeholder numbers). Rebuilt and re-checked: zero `wa.me`
    links on the landing page. (The same unguarded pattern on
    `/visit` benefits from the shared-component fix.)
  - **Low — logo link 40px wide on mobile; footer "Offers" link
    40px wide (FIXED).** Added horizontal padding (`px-2`, negative
    margin on footer links to keep alignment): logo now ≥56px wide,
    footer Offers measured 56×44.
  - Perf observation (not a fail): 1.33 MB cold transfer, dominated
    by fonts (415 KB) and `noise.png` (101 KB, shared texture).

## Known limitations / deferred

- **API proposals (outside `apps/web`):** filter offers and campaigns
  by schedule in `contentSnapshot` (`apps/api/src/routes.ts`) instead
  of only in this loader; send `Access-Control-Allow-Origin` for
  dev/preview origins or the client menu/offers fetches stay broken
  off the production origin; publish the real shop phone (QA-10) —
  until then the landing honestly omits phone/WhatsApp CTAs.
- `lib/contact.ts` placeholder detection is a trailing-zeros
  heuristic; a real number ending in six zeros would be hidden.
- The hero batch schedule copy is the shop's stated routine, not a
  live kitchen feed; the default batch uses the visitor's local hour.
- `three`/`@react-three/*` remain in `package.json` (no longer
  imported by the landing page; removing deps was out of scope).
- Below-hero `Reveal` (framer-motion) is also used by other pages;
  the new landing sections intentionally use no scroll animations.

## Files changed

- Rewritten: `src/app/page.tsx`, `src/components/home/hero.tsx`
  (2026-12-10), `src/components/home/visit-band.tsx`,
  `src/components/site-header.tsx`, `src/components/site-footer.tsx`,
  `src/app/globals.css`, `src/lib/public-content.ts` (offers loader),
  `src/components/floating-order.tsx` (placeholder guard,
  post-verification fix).
- New: `src/components/home/{counter-categories,featured-products,
  day-at-counter,privilege-section,campaign-section,offers-section}.tsx`,
  `src/lib/contact.ts`, `public/images/thali-festive.jpg`.
- Deleted: 11 landing components + `kolam-draw` + both `three/*`
  scenes (listed above); dead CSS classes in `globals.css`.
- Evidence: `.qa-temp/landing-concepts/` (baseline + redesign
  screenshots, concept candidates). Temp screenshot scripts removed.
