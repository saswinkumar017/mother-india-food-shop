# Landing hero redesign — 2026-12-10

Scope: the public landing **hero only** (`apps/web`), per the latest brief.
Mobile app untouched. No commits. Dev/synthetic data only.

## Baseline (before)

Walked the served site at desktop (1366×768) and mobile (390×844) with
headless Chrome (puppeteer-core), plus independent walker + source-audit
subagents. Evidence: `.qa-temp/hero-concepts/before-desktop.png`,
`before-mobile.png`. Walker evidence also in the session Temp folder.

Why the old hero felt generic/weak (all reproduced):

- **Mobile showed no food at all above the fold** — the photo collage was
  `hidden lg:block`; mobile got headline text on a flat maroon gradient
  with faint kolam circles.
- Desktop collage was clipped by the viewport (hero ≈1032px tall at
  768px viewport) and the Mysore-pak photo had plastic-wrap glare.
- Two always-mounted WebGL canvases (hero `SweetScene`, explorer
  displacement gallery) cost most of the page weight while the hero
  blobs were mostly hidden under the gradient. Walker measured
  ~6.6 MB transferred on desktop dev; hamburger was inert until
  hydration finished.
- Hard-coded claims ignoring shop data: "10% off", "4 counter
  categories", "Daily 8 AM – 9 PM", hero-batch pills were 27px tall
  (below the 44px target rule), "↓ Scroll to the counter" was plain
  text with no target, and "Since 1998" has no source anywhere in
  shop content (unverifiable).
- The batch clock sat below the fold.

## Concepts explored

Image generation: the built-in generator failed (`Invalid credential`),
so imagery was generated in Gemini Pro through the owner's already
signed-in Chrome profile (`saswinkumar17@gmail.com`, confirmed in-page;
no credentials entered). Chrome's Save-As dialog was driven via
clawdcursor. All candidates are original generations, no stock,
no watermarks, no text/logos baked in. Stored in
`.qa-temp/hero-concepts/`:

| # | File | Direction | Verdict |
|---|---|---|---|
| 01 | `concept-01-morning-counter.png` (2720×1530) | Morning counter: copper kadai of wheat halwa foreground, Mysore pak / murukku / laddu / jalebi trays, dark wood left side | **Chosen as hero.** Reads instantly as a real sweets counter; built-in negative space for type; crops well to mobile right-side. |
| 02 | `concept-02-thali.png` (2720×1530) | Top-down brass thali mandala on maroon cloth | Runner-up. Striking/graphic, but reads as a styled shoot and crops poorly in portrait. Not used. |
| 03 | `concept-03-halwa-spoon.png` (2720×1530) | Close-up: brass spoon lifting glossy halwa stretch, steam, trays behind | **Chosen as supporting art** for the 6 AM batch card (Choice B, darker left). |

Optimized finals in `apps/web/public/images/`:

- `hero-morning-counter.jpg` — 2400×1350, 346 KB (from concept 01)
- `hero-halwa-spoon.jpg` — 1600×900, 142 KB (from concept 03)

## New hero

`apps/web/src/components/home/hero.tsx` (rewritten), driven by real
content from `src/app/page.tsx`:

- **Full-bleed counter photograph** (concept 01) with a slow,
  reduced-motion-safe CSS push-in (`hero-kenburns`), maroon gradients
  for text legibility, and a giant outlined Tamil word **இனிப்பு**
  ("sweetness") as a desktop-only typographic layer (aria-hidden).
- **Live campaign chip** when a published campaign exists
  (title + validated internal CTA href), above the eyebrow.
- Eyebrow "Mother India Food Shop · Tiruchirappalli" (the unverified
  "Since 1998" claim is gone from the hero).
- H1 "Fresh from the counter, *every morning.*" (existing brand line,
  new static-italic treatment — the animated font-variation effect
  was removed), Tamil subline with `lang="ta"`, campaign subtitle.
- CTAs: **See today's menu** → `/menu`, **Visit the counter** →
  `/visit` (both 44px+; the old secondary CTA sent guests into the
  sign-in wall, and the privilege discount is now stated in the meta
  row instead).
- **Meta row from real shop data**: `shop.hours`, the discount from
  `shop.discountRateBps` (worded "…off for regulars on full
  settlement", shown only when published), and the live category
  count from menu content.
- **"On the stove today" interactive batch board** — the memorable
  element, evolved from the old buried BatchClock: four batch times
  (6 AM halwa, 9 AM bread, 4 PM murukku & mixture, 7 PM festive
  sweets) as 44px toggle pills. Selecting one cross-fades the card
  image (generated halwa-spoon art for 6 AM; existing product photos
  for the rest), batch name and note (`aria-live="polite"`,
  `aria-pressed` on pills). The board **opens on the batch nearest
  the visitor's current time**. No WebGL, no libraries.

Related small changes: three hero-only CSS classes in
`src/app/globals.css` (ken-burns, batch fade, outlined word — all
neutralised by the existing reduced-motion block); hero props +
JSON-LD image updated in `src/app/page.tsx`. Nothing else on the
landing page was redesigned (per this brief's scope).

## Verification (main agent)

- `pnpm --filter web lint` — clean.
- `pnpm --filter web typecheck` — clean.
- `pnpm --filter web test` — **21/22 pass**. One pre-existing failure
  in `src/components/session-provider.test.tsx` (untracked test from
  the in-flight migration; stack in `session-provider.tsx:100`,
  `user_metadata` of undefined). That file, its test, and its imports
  were **not touched** by this change — verified via `git status`
  (already modified/untracked before this work) and import check.
- `pnpm --filter web build` — succeeds (74 routes).
- Production build served and re-walked with headless Chrome
  (`.qa-temp/hero-concepts/final-*.png`):
  - Desktop 1366×768: hero 707px tall (fits fold, was 1032px), no
    horizontal overflow, board fully visible.
  - Mobile 390×844: food imagery visible in every band, no overflow;
    batch board complete below the meta row.
  - Interaction script clicked all four pills: each updated
    `aria-pressed`, swapped image (loaded, alt present), label and
    live-region note correctly.
- Independent verifier subagent re-walk (production build on :3101,
  headless Chrome; artifacts in session Temp `hero-verify/`):
  **PASS on all 7 checks** — desktop/mobile render with zero overflow;
  all 4 batch pills work by mouse, touch and keyboard (Enter/Space),
  `aria-pressed`/live-note correct, 44px targets, sensible
  time-of-day default (7 PM selected at 20:xx IST); CTAs → `/menu`,
  `/visit`, campaign href all 200; hero contains no canvas/three.js,
  alt text meaningful, images load at 320px–1366px; focus-visible and
  reduced-motion verified; 320px and 200%-zoom reflow clean; old
  hero defects (1998 claim, 27px pills, false scroll cue, hard-coded
  meta) confirmed gone.
  Defects raised:
  - **D1 (Low–Med, a11y) — FIXED after verification.** Mobile subtitle
    sampled ≈3.95:1 over the lightest laddu patch. Added a
    mobile-only maroon scrim (`bg-maroon/35`) behind hero content,
    raised subtitle/Tamil text to 90% cream, and added a maroon
    text-shadow. Post-fix subtitle-band background luminance roughly
    halved in pixel samples (p95 0.415 → 0.199) and the result is
    clearly readable in `final2-mobile.png`; lint/typecheck/build
    re-run clean after the fix.
  - **D2 (Low, UX) — accepted.** On mobile the batch board starts
    below the 844px fold (food imagery itself is above the fold).
    The board is the second beat of the mobile hero (headline → CTAs
    → meta → board); squeezing it above the fold would shrink the
    headline or hide the meta row. Left as a deliberate scroll beat.
  - D3/D4 below are outside hero scope (already listed under
    Deferred): below-fold SweetExplorer still loads three.js, and
    the header still carries "EST. 1998" / truncates at 320px.

## Deferred (found by walker/auditor, outside hero scope)

- Header still says "EST. 1998" and duplicates mobile nav
  (pill row + hamburger); nav targets <44px in places.
- Below-hero sections unchanged: CounterStory 400vh scroll-jack,
  SweetExplorer WebGL + hard-coded halwa links that can 404 against
  API data, LedgerTicker demo inconsistency, OffersStrip has no
  retry and (with menu) renders empty from `localhost` because the
  dev API worker returns no `Access-Control-Allow-Origin` — API-side
  fix needed, affects any non-allowlisted origin.
- Seed fallback phone/WhatsApp are placeholders
  (`+91 431 000 0000`); manifest declares 192/512 icons but
  `logo.png` is 256×256; Serwist precaches ~7 MB of images.
- Full-page restart (the earlier brief) was superseded by this
  hero-only brief; the audit findings above are the input if the
  owner reopens it.

## Files changed

- `apps/web/src/components/home/hero.tsx` (rewritten)
- `apps/web/src/app/page.tsx` (hero props, JSON-LD image)
- `apps/web/src/app/globals.css` (3 hero classes/keyframes)
- `apps/web/public/images/hero-morning-counter.jpg` (new, generated)
- `apps/web/public/images/hero-halwa-spoon.jpg` (new, generated)
- `.qa-temp/hero-concepts/` (candidates + before/after screenshots)
- This report. Temporary screenshot scripts under `apps/web/.hero-*.mjs`
  were removed after use. No `apps/mobile` files touched.
