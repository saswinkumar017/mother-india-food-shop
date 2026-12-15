# Landing explore — “Lean on the Counter” — 2026-12-12

Owner verdict on the previous landing: rejected as generic. This mission
was forced exploration, not a restyle: walk the current page, research
distinct directions, prototype the strongest in the real site, and keep
it only if a zoom walkthrough (60–150%, plus 360/390/768/1440px) proves
it holds. Brand rule kept throughout: mobile maroon family
(`#430B12` primary, `#A5121F` brand, `#E6A41C` marigold, `#FBF4E6`
cream) — innovation in layout/motion/interaction, not palette. Real
shop/menu/offers data only; no invented facts, prices or phone numbers.
No commits, no mobile edits.

Evidence: `.qa-temp/landing-explore/` (baseline + prototype + zoom
matrix), walker captures in `.qa-temp/landing-explore/walker/`.

## Baseline defects (what felt generic/flat/forgettable)

Walked at 1440 desktop + 390 mobile (`baseline-*-full.png`, notes in
`baseline-notes.md`). Page height 7,617px / 10,916px, overflow 0.

1. **Static poster hero.** Headline column + circular thali + chit card.
   Motion limited to a barely-visible rotating ring and a marquee —
   generic award-template furniture. The thali mandala reads as a styled
   shoot, not a working counter: no scale, hands, heat or process.
2. **Brochure stack.** Nine headed sections in checklist order
   (shelves → price board → timeline → privilege → campaign → offers →
   visit → app); each eyebrow + H2 + grid. Sections don't connect
   spatially; the visitor scrolls *past* content instead of moving
   *through* the shop.
3. **Three price lists, no hierarchy** (hero chit, shelf counts, price
   board repeat the same job in the first viewports).
4. **No sense of place/process** — the kadai craft is a garnish in the
   thali centre; the timeline is three disconnected equal cards.
5. **One-note mobile rhythm** — 10.9k px of full-width stacked sections;
   hero alone is text → full circle → chit.
6. Privilege card stranded mid-page; campaign/offers repeat one idea;
   Tamil watermark is decoration only, never structural.

What had to survive: all real destinations/data, campaign gating,
privilege sample maths, phone guards, 44px targets, zero overflow,
one H1, `lang="ta"`, maroon identity.

## Three directions (Concept Scout)

Researched references: Bernice Bakery (scroll trail), UND NY
(ingredient/layer scroll assembly), Fern “Dawn ’till Dusk”
(time-framed fullscreen menu), Welling “Creative Crumbs” (workshop
walk-through), KHOYA/Pistabarfi (sweets as designed objects).

### A — “Lean on the Counter” (chosen)
Core idea: *the page is the shop counter at Woraiyur — you arrive at
the glass, lean in over the trays, and scroll your way behind the
counter to the kadai, the chit book and the ledger.* Signature: a
scroll-linked “lean” (counter photo band and tray tags drift at
different rates) over a counter-front hero — painted signboard +
verbatim hours board above, glass counter band below, real tray tags
pinned along its edge. Every section becomes a station of the counter
visit (price tape → day stamps → ledger → garland campaign → pillar
offers → threshold visit). Risks: absolutely-positioned tags clipping
at zoom (mitigated: tags are in-flow flex, lean translates only
decorative layers, reduced-motion off).

### B — “The Batch Clock” (rejected)
A kolam clock whose hand follows the shop’s batch rhythm; scrubbing
time morphs hero/tray/prices. Rejected: circular type is the worst
failure mode at 150–200% zoom, and a clock implies parsed times —
`shop.hours` is free text that must never be fabricated into ticks
(the codebase already refuses this for schema.org). Most poetic,
most fragile.

### C — “Served on the Leaf” (runner-up/fallback)
Sticky leaf stage where sweets are served one by one on scroll
(UND-style assembly), ending in the folded-leaf bill = privilege
settlement. Rejected as first prototype: visually adjacent to the
rejected circular-thali hero, implies a sit-down thali meal the shop
does not serve, and sticky-stage overlays are the classic zoom
failure. Kept imagery (serving halwa on leaf) is reused inside A’s
day-stamp section instead.

**Why A won:** built only from verifiably true things (counter, trays,
tags, chit book, ledger, threshold), reuses existing photos/data
shapes, signature motion is optional enhancement over a static-coherent
layout, and it directly answers “brochure stack” by making the page a
place you move through. Fallback if A failed zoom testing was C in
static form (no sticky stage).

## Prototype (Concept A, in the real landing)

- **Hero = counter front** (`hero.tsx` rewritten): maroon signboard
  (shop name, place, H1, Tamil line + gloss, validated campaign chip/
  subtitle with empty-subtitle fallback), verbatim hours board with
  real discount, full-bleed counter photograph band (new Gemini image,
  below), real featured-product tray tags pinned along the counter
  edge (in-flow snap rail, links to `/menu/<slug>`), CTAs + “Lean in”
  anchor to `#shelves`. Lean parallax via rAF scroll listener
  (photo +22px, tags −12px over 700px scroll; disabled under
  `prefers-reduced-motion`; direct style writes, no re-renders).
  Cut: circular thali, rotating ring text, shelf-picker chit, marquee.
- **Shelves** → “Behind the glass” (id anchor for Lean-in), same real
  counts/links.
- **Price board** → printed price tape: serrated paper strip
  (CSS zigzag edges), dotted-leader rows, real featured prices.
- **Day story** → “Passed behind the counter”: dashed stamp badges on
  a rail, first stamp now uses the new serving-halwa photo; copy and
  hours string unchanged (qualitative moments only).
- **Privilege** → open ledger: ruled lines, red margin rule, stamped
  “Regulars” tag; sample maths/labels/CTA logic unchanged.
- **Campaign** → garland dots draped over the panel top (gating and
  validation unchanged).
- **Offers** → unchanged pinned tickets (already counter-pillar-like).
- **Visit / Get app** → visit unchanged in behaviour; app band slimmed
  to a counter strip.

### Images (Gemini Pro, owner’s signed-in Chrome profile, no credentials entered)

Built-in generator unavailable in this environment; used the owner’s
already-signed-in profile as in prior missions. Candidates in
`.qa-temp/landing-explore/hero-counter-{A,B}.png` (2720×1530), judged
full-size:

- **A** — wide eye-level counter: glass display, brass trays, steaming
  kadai, marigold garlands on a deep maroon wall. **Chosen hero**
  (reads instantly as a working sweets counter; maroon wall matches
  brand). Final: `counter-wide-maroon.jpg` (1920w, bottom sparkle
  cropped).
- **B** — hands serving halwa onto a banana leaf amid trays.
  **Chosen for the day-stamp “first kadai” card.** Final:
  `serving-halwa-leaf.jpg` (1600w, corner cropped).

Existing `hero-thali-mandala.jpg` is retained only as a campaign-panel
fallback image; it no longer carries the hero.

## Zoom walkthrough

Method: physical window 1440×900; zoom z% ⇒ CSS width
`round(1440·100/z)`, height `round(900·100/z)`, DSF `z/100` (PNG stays
1440 wide); widths 360/390/768/1440 at DSF 1. Fold + full-page at each
level, scroll-through preload for lazy images. Main-agent matrix:
`zoom/zoom1-*.png` + `zoom1-results.json`; independent Zoom Walker
matrix: `walker/` (post-fix, production build).

Findings on the prototype (pre-fix headlines):
- Overflow 0 at every zoom/width; header maroon exact everywhere;
  tray tags and CTAs remain ≥44px and in-flow at all levels.
- z60–110: full counter composition in the fold — signboard, hours
  board, counter band, tags, CTAs all visible.
- z125–150: layout reflows (CSS 1152→960) without crowding; counter
  band slips below the fold (expected at high zoom — signature intact
  on scroll); H1 wraps 3→2 lines cleanly.
- 360/390: signboard stacks, hours board full-width, tags rail
  snap-scrolls horizontally by design (no page overflow).
- Defects fixed in the responsive layer: empty campaign subtitle now
  falls back to the shop line (found in prototype shots); counter
  photo crop raised (`object-[50%_42%]` keeps garland + trays in
  band); price-tape serration contrast strengthened
  (`#ead9b0` teeth vs cream). Sticky-header stitch repeats in
  full-page captures are a capture artifact (also present in
  baseline), not a site defect; `#shelves` anchor has `scroll-mt-24`.

After fixes (main-agent `zoom2` matrix on the production build +
independent Zoom Walker matrix on the same build, `walker/`):
**overflow 0 at every zoom (60–150%) and width (360–1440)**; header/
hero/footer compute to `#430B12` family throughout; all CTAs ≥44px;
lean parallax verified (vars move on scroll, reset at top,
reduced-motion safe); `#shelves` anchor lands 21px clear of the
sticky header. Remaining soft spots, all accepted/stacked-by-design:
at 150% the counter band sits below the fold (reflow, signature
intact on scroll); at 60–90% the 1280px column floats in wide maroon
margins; tray rail is a designed snap-scroller on mobile.
Walker defects fixed after its report: 768px tape squeeze (leader/
arrow now `lg`-only), tray-rail snap eating container padding
(`scroll-px`), signboard wrap at 960px CSS (headline column steps
`max-w-xl → 2xl → 3xl`), plus fold-height trims so the counter band
and tags enter the 100% fold. <!-- VERIFIER -->

## Checks run

- `pnpm --filter web lint` — clean.
- `pnpm --filter web typecheck` — clean.
- `pnpm --filter web test` — 31/32 (only the pre-existing
  `session-provider.test.tsx` failure, untouched).
- `pnpm --filter web build` — OK; zoom matrix repeated on the
  production build (this section + walker captures).

## Still weak / untested

- Lean parallax is subtle by design; at 150% zoom the counter band is
  below the fold (reflow, not breakage) — signature relies on scroll.
- Tray-tag rail is horizontally scrollable on mobile (by design);
  keyboard users tab through tags in DOM order (no arrow-key rail
  pattern).
- Campaign garland uses campaign accent colours from admin data —
  contrast depends on campaign theme values (pre-existing, ungated).
- Regular-customer (non-admin) signed-in header not re-verified this
  mission (same component/branch as admin; tested last mission).

## Files changed

- Rewritten: `src/components/home/hero.tsx` (counter hero),
  `src/components/home/featured-products.tsx` (price tape),
  `src/components/home/privilege-section.tsx` (ledger).
- Edited: `src/app/page.tsx` (hero props/JSON-LD/slim app strip),
  `src/components/home/{counter-categories,day-at-counter,
  campaign-section}.tsx`, `src/app/globals.css` (tape serration).
- New images: `public/images/counter-wide-maroon.jpg`,
  `public/images/serving-halwa-leaf.jpg` (Gemini-generated, above).
- Evidence: `.qa-temp/landing-explore/` (baseline, candidates,
  prototype + zoom matrices, walker/).
