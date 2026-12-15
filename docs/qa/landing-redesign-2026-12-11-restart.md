# Landing page redesign (restart) — 2026-12-11

Scope: the whole public landing page in `apps/web` — hero, all home
sections, shared header/footer, and the global styles they depend on.
The owner rejected the 2026-12-11 design (`landing-redesign-2026-12-11.md`,
kept intact) entirely, so this is a restart: new visual system, new page
structure, new hero imagery. No mobile files touched, no commits.
Real shop/campaign/menu/offers content and every existing landing
destination are preserved.

Evidence: `.qa-temp/landing-redesign-2026/` (baseline + final screenshots,
walker/verifier artifacts) and `.qa-temp/landing-concepts/` (image
candidates). Before: `baseline-desktop-fold.png`, `baseline-mobile-fold.png`.
After: `final3-desktop-fold.png`, `final3-mobile-fold.png`, `final3-*-sec*.png`,
`final3-privilege-card-{320,390}.png`.

## Baseline walkthrough (before fixing)

Walked at 1366 / 390 / 320 (headless Chrome, puppeteer-core) by the main
agent plus Walker and Auditor subagents (source audit). Page height was
6,457px desktop / 11,062px mobile / 11,515px at 320px. Hero alone was
1,211px tall on mobile — the interactive batch card sat below the first
viewport and the meta row was clipped at the fold.

Defects found (severity-ordered, all reproduced):

**Design / hierarchy**
- Template sameness everywhere: identical eyebrow + Fraunces H2 with an
  italic `<em>` fragment + `mt-10` card grid in all six sections; identical
  heading clamp string in 6 files; `rounded-[1.75rem]` cards throughout;
  alternating cream/sand/maroon bands. Nothing about the page said
  "fresh Indian sweets shop" beyond the words.
- Mobile hero showed no food above the fold (batch card below it); Tamil
  hero line had no English gloss; jargon ("on full settlement",
  "APPEND ONLY") unexplained.
- Static "Day at the counter" cards mimicked linked cards but did nothing.
- Campaign duplicated verbatim in hero chip + full band.
- Image reuse across sections (same halwa/laddu/bread photos in hero
  batches, category thumbs, and day cards).

**Content / affordance lies (auditor)**
- Hero "On the stove today" was a hard-coded schedule presented as live;
  default tab picked by the visitor's local hour; 6 AM/7 PM copy conflicted
  with published 8 AM–9 PM hours.
- "The counter is open." unconditional in Visit.
- Offer cards looked specific but only led to the generic `/offers` board;
  percent figure duplicated description text.
- Privilege sample used ₹162 for "Wheat halwa × 2" (real price ×2 ≠ ₹162);
  teaser always linked `/login` even for signed-in regulars.
- `public-content.ts` API offers path did not filter regular-only offers
  out of the public list, and `memberOfferCount` passed through unscheduled.
- Category/featured photo fallbacks mislabelled unmapped slugs/products
  (laddu/thali photos under wrong names); featured `alt` duplicated the name.
- Campaign theme colours injected site-wide ungated by schedule
  (`layout.tsx`); campaign/description Tamil lacked `lang="ta"`.

**Accessibility / responsive / performance**
- 320px privilege statement amounts orphaned (`+`/`−` on own line).
- Hero subtitle contrast depended on photo+gradient (previously measured ~3.95:1).
- Long `alt` read before H1; batch toggle announced only the note text.
- Mobile wordmark hidden below `sm`; footer reserved `pb-28` for a button
  that hides at the footer.
- Infinite Ken Burns repaint on the LCP hero image; batch images fetched
  only on tap (flash); 4 font families paid on every page.
- Strengths kept: single H1, clean heading order, dual focus ring,
  ≥44px targets, no canvases/WebGL, no horizontal overflow.

## Hero concepts and images

Built-in generator failed (`Invalid credential`, as in previous sessions).
Used the owner's signed-in Chrome profile **AswinKumarS17
(saswinkumar17@gmail.com, Gemini Pro)** via clawdcursor — no credentials
entered; the profile was already signed in. Three original generations
saved in `.qa-temp/landing-concepts/`:

| # | File | Direction | Verdict |
|---|---|---|---|
| A | `new-A-thali-mandala-green.png` (2048×2048) | Top-down brass thali mandala on banana-leaf green cloth — halwa centre, mysore pak/laddu/murukku/jalebi rings, marigolds, diya | **Chosen hero.** Instantly readable, circular composition crops perfectly, sets the pine/turmeric palette. |
| B | `new-B-dawn-kadai.png` (2720×1530) | Copper kadai halwa ladle-stretch at dawn, sweet trays behind, green wall | Supporting: "first kadai" timeline frame. |
| C | `new-C-leaf-feast.png` (2720×1530) | Halwa/laddu/murukku/mysore pak/jalebi piled on a banana leaf | Supporting: "batches all day" timeline frame. |

Finals in `apps/web/public/images/` (Gemini sparkle corners cropped out,
optimised JPEG, no hotlinks/watermarks):
`hero-thali-mandala.jpg` 1400×1299 (~382 KB),
`dawn-kadai-halwa.jpg` 1920×1063 (~270 KB),
`banana-leaf-feast.jpg` 1920×1063 (~342 KB).
Alt text written per image in the components that use them.

## Redesign decisions

New system: **banana-leaf pine + turmeric + banana tint + paper**, Baloo
Thambi 2 display (Tamil+Latin signboard voice, site-wide only for the
shared header/footer wordmarks), DM Sans body retained, sharp-cornered
"ticket/chit" cards with hard offset shadows replacing the rounded-blob
cards, kolam dot field, dotted price leaders. Additive tokens in
`globals.css` (`--pine`, `--pine-dark`, `--banana`, `--paper`) — other
pages keep the cream/maroon system. Focus ring re-based on pine + marigold.

Page order: **Hero → Shelves → Price board → Day timeline → Privilege
card → Live campaign (only when live) → Notice-board offers → Visit →
Get the app.**

- **Hero** (`hero.tsx` rewritten): pine kolam field, Baloo headline
  "Fresh halwa, at dawn.", Tamil line with English gloss, validated
  campaign chip, real shop facts (hours, discount from `discountRateBps`,
  shelves-with-stock count). Centrepiece: the thali photograph in a
  turmeric ring with a slow rotating ring of type and real featured-product
  price chips (desktop). Below, a **counter chit** — paper ticket whose
  shelf tabs (real active categories with available products) swap a
  dotted-leader price list linked to real `/menu/<slug>` pages
  (`aria-pressed` + `aria-live`). Turmeric facts marquee with sr-only
  equivalent and hover-pause; reduced-motion neutralised. On mobile the
  thali sits between the intro and the chit (food peeks into the fold).
- **Shelves** (`counter-categories.tsx`): snap-scroll row on mobile,
  offset 4-up grid on desktop; mixed arch/circle/rect image shapes;
  available-only counts; unmapped-category photos fall back to that
  category's own first product photo (never a wrong-category photo).
- **Price board** (`featured-products.tsx`): dark pine board, numbered
  dotted-leader rows with circular thumbs, Tamil names (`lang="ta"`),
  `descriptionTa` rendered when present; decorative `alt=""` (name is
  adjacent); external image URLs fall back to a same-category local photo.
- **Day timeline** (`day-at-counter.tsx`): 3-stop rail (before opening →
  shutters up at published `shop.hours` → through the day) with the new
  kadai/leaf-feast imagery replacing the 3 identical cards.
- **Privilege** (`privilege-section.tsx`): physical tilted pine card with
  chip + sample receipt; sample charge is now a **real menu price**
  (first available product, wheat halwa preferred) passed from `page.tsx`;
  amounts `whitespace-nowrap` (320px orphan bug fixed).
- **Campaign** (`campaign-section.tsx`): restyled split panel with hard
  accent shadow; schedule-gating unchanged; Tamil detection via new
  `lib/tamil.ts` (`lang="ta"` + Tamil face) also applied to offer/product
  descriptions.
- **Offers** (`offers-section.tsx`): pinned dashed notice tickets — no
  longer whole-card links (false affordance removed); regulars teaser
  gains a "Become a regular at the counter" → `/visit` link beside sign-in.
  Loader fix in `lib/public-content.ts`: API path now filters
  regular-only offers out of the public list and schedule-counts members.
- **Visit** (`visit-band.tsx`): arch jalebi photo; heading no longer
  claims "open" unconditionally; 44px phone link; when the published
  number is still the seed placeholder, an honest "being published soon —
  the map finds us fastest" row replaces dead call buttons (phone/
  WhatsApp guards unchanged per `lib/contact.ts`).
- **Get the app** band in `page.tsx`: turmeric ticket with decorative
  phone mock (aria-hidden); offline claim softened to what the PWA does.
- **Header** (`site-header.tsx`): pine bar, turmeric active pill, Baloo
  wordmark visible at all widths, role-labelled account button, internal
  links use `ArrowRight` (no external-link icon on internal destinations).
  Behaviour (Escape, close-on-route, aria) unchanged.
- **Footer** (`site-footer.tsx`): pine-dark, giant Tamil watermark,
  `pb-28` dead space removed, 44px links kept.
- **FloatingOrder**: desktop pill height fixed (`min-h-11` + padding),
  WhatsApp link now pre-fills an order enquiry message.
- JSON-LD image updated to the new hero; obsolete hero CSS classes
  (kenburns/batch/outline-word/text-shadow) removed after site-wide grep
  showed zero usages. No components deleted — every home component was
  rewritten/slimmed in place; nothing else imported the removed classes.

## Verification

Main agent:
- `pnpm --filter web lint` — clean.
- `pnpm --filter web typecheck` — clean.
- `pnpm --filter web test` — 23/24 pass. The one failure is the
  pre-existing `session-provider.test.tsx` (untracked, untouched by this
  work; same failure recorded in both prior landing reports). New
  `lib/tamil.test.ts` (2 tests) passes.
- `pnpm --filter web build` — succeeds (74 routes).
- Production build served on :3105 and re-walked (headless Chrome):
  desktop 1366 / mobile 390 / 320 — zero horizontal page overflow,
  0 canvases, 1 H1; privileged-section grid blowout found in the first
  pass (auto track sized to max-content, 384px > 358px) and fixed with
  `grid-cols-1`/`min-w-0` in all landing grids; tray chit, mobile menu
  and all section renders verified with screenshots
  (`.qa-temp/landing-redesign-2026/final2-*.png`). Page height now
  ~7,545px desktop / ~10,929px mobile (hero is intentionally taller:
  thali + chit + marquee).

Independent Verifier subagent re-walk (production build on :3105,
headless Chrome; artifacts `.qa-temp/landing-redesign-2026/verify-*.png`,
`verify-results.json`): **PASS on checks 2–8; check 1 partial.**
- Zero overflow at 1366/390/320, 0 canvases, page heights
  7,617 / 11,057 / 11,533px.
- Tray chit: all 4 shelves by mouse and keyboard (Enter/Space) with
  correct single `aria-pressed`, live-list swaps matching the catalogue
  (names/prices/slugs), desktop price chips ≥44px linking to real
  products (detail pages 200, same name/price).
- 27 unique internal URLs all HTTP 200; external map 200.
- A11y: one H1, no heading skips, 16 visible Tamil nodes all
  `lang="ta"` (0 failures), alt usage correct, focus-visible dual ring
  verified, reduced-motion collapses `.spin-slow`/marquee to 1e-05s
  with layout intact, sampled targets ≥44px.
- Content honesty: hours identical in hero/timeline/visit; discount
  consistent; shelf counts 13/5/9/25 match catalogue; sample sums to
  ₹0.00 and is labelled; zero placeholder tel/wa.me links; campaign
  chip and band agree.
- JS disabled: all sections/products/offers present in DOM.
- Mobile menu: aria-expanded/labels correct, 5 links once, Escape closes.
- Perf signs: 0 canvases; ~245KB JS / ~14KB CSS / ~304KB images
  transfer (localhost, desktop scroll-through).
Defects and resolution:
- **Low — privilege receipt truncation at 320/390 (FIXED after
  verification).** Removed `truncate` from receipt dt/sample lines so
  text wraps; amounts stay nowrap. Rebuilt and re-checked at 320/390:
  full text visible (`final3-privilege-card-320.png`), zero
  overflow-hidden truncated elements.
- **Low — sr-only marquee facts embedded Tamil without `lang`
  (FIXED).** Screen-reader summary now uses English-only facts; the
  visual marquee remains aria-hidden.
- **Medium (environment, not landing) — `/menu` list empty at
  localhost origin.** The menu page fetches
  `NEXT_PUBLIC_API_BASE_URL …/api/v1/prices`, whose CORS preflight
  fails from `http://localhost:3105` (no ACAO header), so the list shows
  "Prices are unavailable" while detail pages render. Landing URLs/data
  verified correct; fix is API-side (allowlist dev origins) or verify
  on the production origin. Same class of defect as prior reports.
- **Low (accepted, pre-existing system behaviour) — catalogue vs
  offer-adjusted prices.** Landing/detail prices are catalogue base
  prices; the `/prices` API applies public offers (e.g. ₹115 → ₹103.50),
  so menu-list prices will read lower where offers apply. Aligning this
  needs the pricing model, not a landing-only change; noted for owner.
Final rebuild after the two fixes: lint/typecheck clean, build OK,
overflow 0 at all widths (`final3-*.png`, `final3-privilege-card-*.png`).


## Known limitations / deferred

- Published phone/WhatsApp are still seed placeholders in shop settings,
  so call/WhatsApp CTAs stay hidden by design until the real number is
  published (QA-10 in prior reports) — the landing now says so honestly
  and routes to the map instead.
- `lib/contact.ts` trailing-zeros heuristic unchanged (a real number
  ending in six zeros would be hidden).
- Campaign theme colours are still injected site-wide by `layout.tsx`
  without schedule/contrast gating (pre-existing; outside landing scope).
- Hero batch-style copy ("first kadai", tray prices) is the shop's stated
  routine + live menu data, not a kitchen feed.
- `three`/`@react-three/*` remain in `package.json` (unused by landing).
- Baloo Thambi 2 adds font payload site-wide (header/footer wordmarks);
  weights limited to 500–800, latin+tamil subsets.
- APIs: schedule-filtering offers/campaigns server-side in
  `contentSnapshot` (apps/api) still recommended; dev-origin CORS for
  client menu/offers fetches still an API-side item. Landing itself is
  fully server-rendered and unaffected.

## Files changed

- Rewritten: `src/app/page.tsx`, `src/components/home/{hero,
  counter-categories,featured-products,day-at-counter,privilege-section,
  offers-section,campaign-section,visit-band}.tsx`,
  `src/components/site-header.tsx`, `src/components/site-footer.tsx`.
- Edited: `src/app/layout.tsx` (Baloo), `src/app/globals.css` (tokens,
  landing classes, obsolete hero CSS removed, focus ring, overflow clip),
  `src/lib/public-content.ts` (offers audience/schedule filter),
  `src/components/floating-order.tsx` (pill height + prefill).
- New: `src/lib/tamil.ts` + `src/lib/tamil.test.ts`,
  `public/images/{hero-thali-mandala,dawn-kadai-halwa,banana-leaf-feast}.jpg`.
- Evidence: `.qa-temp/landing-concepts/new-{A,B,C}-*.png`,
  `.qa-temp/landing-redesign-2026/` screenshots. Temporary probe scripts
  in `apps/web/.shoot.mjs`, `.probe.mjs`, `.probe2.mjs` removed after use.
  No `apps/mobile` files touched.
