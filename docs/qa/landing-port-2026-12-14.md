# Landing port QA — Vanakkam-Woraiyur

- **Date:** 2026-12-14
- **Source of truth:** `docs/ref/Vanakkam-Woraiyur.html` (owner-approved landing)
- **Target:** Next.js route group `apps/web/src/app/(landing)`, served at `/`
- **Verdict:** Pass. The landing is a server-rendered, near-verbatim port of the reference at 1440 and 390 in English and Tamil. The only structural difference is the mandated live-offers block; the only sanctioned visual substitution is the crest logo. Live menu/offers/shop values are listed in §6 and §12.

## 1. What was ported

| Item | Reference | Port |
| --- | --- | --- |
| Markup | Client-rendered SPA shells + JS builders | Server-rendered React sections + three interaction islands |
| Stylesheet | 2,178-line pretty reference CSS | `landing.css`, 30,774 bytes, reference rules ported nearly verbatim |
| Fonts | 7 embedded WOFF faces | 7 local WOFF files, 7 `@font-face` rules, 0 data URIs |
| Sprite | 19 inline `<symbol>`s | 19 symbols, same ids, every `<use>` preserved |
| Images | 14 `offlineImages` entries | 13 byte-identical files shipped; `amma.svg` retained as evidence only |
| Routes | Hash SPA routes | Real app routes preserved: `/`, `/menu`, `/offers`, `/visit`, `/app`, `/login`, `/account/card` |
| Chrome isolation | Single SPA | `(landing)` owns its layout/CSS/fonts/sprite; `(site)` keeps all existing pages |

Sprite ids: `heart, pin, book, globe, menu, close, user, clock, card, phone, next, prev, search, flower, laddus, coil, glass, spark, rays`.

Reference inventory: 2,947,696 bytes total, 19 symbols, 14 embedded images, 7 WOFF faces, 2,178-line readable CSS, 323-line clean app JS.

## 2. Asset evidence

Every shipped file was compared against its embedded data URI by SHA-256; all match byte-for-byte.

### Images (`apps/web/public/images/`)

| File | Bytes | Dimensions | Shipped |
| --- | ---: | --- | --- |
| `ashoka.webp` | 275,276 | 1402×1122 | yes |
| `ashoka-compact.webp` | 94,956 | 790×632 | yes |
| `badam-milk.webp` | 39,120 | 442×443 RGBA | yes |
| `banquet.webp` | 558,678 | 1536×1024 RGBA | yes |
| `banquet-small.webp` | 116,650 | 786×524 RGBA | yes |
| `butter.webp` | 137,852 | 884×887 | yes |
| `jangiri.webp` | 70,104 | 444×443 RGBA | yes |
| `laddu.webp` | 69,300 | 444×444 RGBA | yes |
| `mixture.webp` | 71,762 | 444×443 RGBA | yes |
| `rose.webp` | 89,668 | 884×887 | yes |
| `trichy.webp` | 415,632 | 2172×349 RGBA | yes |
| `grain.svg` | 317 | vector | yes |
| `trim.svg` | 487 | vector | yes |
| `amma.svg` | 1,462 | vector | **no** — evidence only at `.qa-temp/landing-ref/extracted/amma.svg` |

Required dimensions confirmed: hero `banquet.webp` 1536×1024, `banquet-small.webp` 786w, visit skyline `trichy.webp` 2172×349.

### Fonts (`apps/web/public/fonts/`)

| File | Bytes |
| --- | ---: |
| `shop-regular.woff` | 28,748 |
| `shop-italic.woff` | 34,828 |
| `shop-bold.woff` | 29,280 |
| `sans-regular.woff` | 24,104 |
| `sans-bold.woff` | 24,256 |
| `tamil-regular.woff` | 34,112 |
| `tamil-bold.woff` | 35,444 |

Total fonts 210,772 bytes. No font is embedded as a data URI in shipped CSS.

### Crest logo evidence

| Check | Result |
| --- | --- |
| `apps/mobile/assets/logo.png` | 77,740 bytes, SHA-256 `110049e3f3198583d5e45ee429e395e7700dcaad1b4b8d751967c6e41b7ff1c0`, 256×256 RGBA |
| `apps/web/public/images/logo.png` | identical bytes and SHA-256 |
| Markup | `<img width="55" height="55" src="/images/logo.png">` in the header/footer lockup only |
| Computed size | 57.0156×57.0156 at 1440; 39×39 at 390 (matches the reference clamp geometry) |
| Decoration | `border-radius: 50%`, `box-shadow: none`; reference ring/shadow removed |
| Forbidden marks | `logo.svg`, `logo-mark.svg`, `logo-mono.svg` do not appear anywhere in the landing |

This is the **single sanctioned visual deviation**: `logo.png` replaces the reference's `amma.svg`. The reference `amma.svg` is not shipped to `public/`.

## 3. Architecture and delivery

- `apps/web/src/app/(landing)/` owns `/` with its own root layout, local reference fonts, sprite, header, footer, and `landing.css`.
- Existing routes were moved intact into `apps/web/src/app/(site)/`; all public URLs are unchanged.
- Server-rendered sections: welcome, trim, counter, strip, story, ledger, promos, visit, app strip, footer.
- Client islands only:
  - `landing-header.tsx` — burger and EN/TA toggle.
  - `counter.tsx` — featured photo, category stepper, keyboard support, `aria-live`.
  - `promos-window.tsx` — time-window filtering and boundary rescheduling.
- Language default is English on the server. A synchronous inline script runs before the body content and restores `mi-language=ta` from `localStorage`; CSS `html[lang=ta]` switches the `.lang-en`/`.lang-ta` nodes before paint.
- Cross-route links are plain `<a>` elements, so landing CSS cannot persist across client navigation.
- `/menu` keeps the existing `MenuBrowser` search input and category filters; the landing does not duplicate the reference SPA's catalogue page.

## 4. Geometry parity

All measured section heights/y-position values below match the reference exactly except the promos block, whose content is intentionally live.

### 1440×900

| Section | EN ref = next | TA ref = next |
| --- | --- | --- |
| Header | 96.47 | 96.47 |
| Welcome | 689.30 | 689.30 |
| Trim | 21 | 21 |
| Counter | 659.86 | 648.89 |
| Strip | 78 | 78 |
| Story | 697.03 | 697.03 |
| Ledger | 470.75 | 494.22 |
| Promos | 145.31 → **231.08** | 139.41 → **254.77** |
| Visit | 591.38 | 585.47 |
| App strip | 117 | 117 |
| Footer | 224.33 | 224.33 |
| Document height | 3,790 → **3,876** | 3,791 → **3,906** |

### 390×844

| Section | EN ref = next | TA ref = next |
| --- | --- | --- |
| Header | 68 | 68 |
| Welcome | 641.28 | 633.17 |
| Trim | 17 | 17 |
| Counter | 774.11 | 754.83 |
| Strip | 158 | 175.13 |
| Story | 881.13 | 870 |
| Ledger | 622.19 | 670.23 |
| Promos | 235.58 → **407.05** | 256.61 → **425.38** |
| Visit | 482.98 | 477.63 |
| App strip | 165 | 201 |
| Footer | 308.28 | 308.28 |
| Document height | 4,354 → **4,525** | 4,432 → **4,601** |

The promos block starts at the same y in both builds. Every later section shifts by exactly the promos height delta. Document-height delta equals the promos delta (rounding accounts for 1px).

### Computed styles

Checked `body`, `header`, `.head`, `.wrap`, `#welcome`, `.place`, `.intro p`, `.welcome-btn`, `#counter-title`, `.story h2`, `.ledger h2`, `.promos h2`, `.visit h2`, `.app-strip`, `footer`, `.base`, `.credit` for family, size, weight, style, line-height, letter-spacing, colour, backgrounds, width, height, padding, margin, borders, radius, display, position, top, z-index, text-transform and numeric font variant.

- No shared-property differences at 1440/390 in EN or TA.
- The two reported differences are:
  1. `body` height — the live-offers delta above.
  2. `TA .place` — the automated selector picks the hidden English `.place` node. The visible Tamil `.place` matches the reference exactly: 402.469×103.813 at 1440, 190.438×49.125 at 390; font-size 74.16/35.1; colour `rgb(165, 18, 31)`.

## 5. Visual diff

Final production captures were compared side-by-side and pixel-diffed above the promos block (where content must be identical).

| View | Changed pixels (>12/255) | Area | Share |
| --- | ---: | ---: | ---: |
| EN 1440 | 15,965 | 3,905,280 | 0.409% |
| TA 1440 | 15,823 | 3,922,560 | 0.403% |
| EN 390 | 3,013 | 1,232,790 | 0.244% |
| TA 390 | 3,046 | 1,243,320 | 0.245% |

- Story and ledger sections are pixel-identical in English (0 changed pixels).
- The TA ledger differs by 162 pixels (0.023% of the crop), confined to one or two Tamil glyph anti-alias/ligature marks; no layout or colour difference.
- Remaining differences are attributable to:
  - **Photo texture:** the reference preview's `resolveOffline()` removes `srcset`/`sizes` and swaps in full-resolution data URIs. The port preserves the reference `srcset`/`sizes`, so Chromium correctly selects `banquet-small.webp` (786w) and `ashoka-compact.webp` (790w) at these widths. This is a capture-environment difference, not a geometry or asset-quality defect.
  - **Crest:** `logo.png` vs `amma.svg`, the sanctioned deviation.
  - **One or two glyphs:** sub-pixel Tamil rendering differences with identical text and metrics.

Evidence images: `.qa-temp/landing-ref/final-cmp-{en,ta}-{1440,390}-{fold,full}.png`, `.qa-temp/landing-ref/final-diff-*-above-promos.png`.

## 6. Live content delta: offers

The reference preview has no live feed and renders `Ask at the counter for current offers.` The brief requires live public offers, so the port renders the two active public offers plus the live member count.

| View | Reference promos height | Port promos height | Delta |
| --- | ---: | ---: | ---: |
| EN 1440 | 145.31 | 231.08 | +85.77 |
| EN 390 | 235.58 | 407.05 | +171.47 |
| TA 1440 | 139.41 | 254.77 | +115.36 |
| TA 390 | 256.61 | 425.38 | +168.77 |

Rendered rows: `Festival sweetness`, `Bakery morning`, `3 offers for regulars`. TA keeps the reference's English offer titles because the reference's own offers builder prints only `offer.title`; the Tamil heading, member-count label and CTA still switch. `titleTa` and descriptions are still passed through the QA/placeholder safety guard.

## 7. Interaction checks (production)

All checks passed on `next start` at `http://127.0.0.1:3110`.

| Check | Result |
| --- | --- |
| Counter initial state | `aria-pressed=true,false,false`; Ashoka halwa; `/images/ashoka.webp` |
| Counter pointer click | Butter murukku; correct image and price |
| Counter pointer hover | Rose milk; correct image and price |
| Counter keyboard | Focus moves with ArrowDown, selection follows |
| Counter prev/next controls | Advances as the reference does; `aria-label` updates |
| `aria-live` | `#focus-photo` is `polite`/`atomic` |
| Focus outline | `rgb(230, 164, 28) solid 3px` on keyboard focus |
| Sticky header | `position: sticky`, top 0 at scroll 1200 |
| Visit image | `complete=true`, `naturalWidth=2172`, `trichy.webp` served 200 |
| Skip link | First Tab reveals `.skip`; Enter focuses `#main` |
| Burger closed/open | `aria-expanded` toggles; 5 nav links visible |
| Burger Escape | Closes and returns focus to the burger |
| Burger outside click | Closes |
| Language toggle | EN→TA; 54 Tamil nodes visible, 0 English; `localStorage.mi-language=ta`; no overflow |
| Language persistence | Reload starts in TA before paint; hero starts வணக்கம் |
| Tamil labels | Counter label, group label and burger label all switch |

## 8. Responsive and zoom matrix

Width sweep (device scale 1):

| Width | Overflow | Header | Nav | Header overlap | Hero |
| --- | ---: | ---: | --- | --- | --- |
| 360 | 0 | 68 | hidden (burger) | none | 322.5×215 |
| 390 | 0 | 68 | hidden (burger) | none | 349.4×233 |
| 768 | 0 | 75 | hidden (burger) | none | 378.5×252.3 |
| 1440 | 0 | 96.47 | visible | none | 721.1×480.7 |

Reference and port hero/header/logo/nav boxes are identical at every width.

Zoom sweep (1440×900 at 100%):

| Zoom | CSS viewport | Overflow | Header overlap | Header | Hero |
| ---: | ---: | ---: | --- | ---: | --- |
| 60% | 2400 | 0 | none | 102 | 778×518.7 |
| 80% | 1800 | 0 | none | 102 | 778×518.7 |
| 100% | 1440 | 0 | none | 96.47 | 721.1×480.7 |
| 125% | 1152 | 0 | none | 82 | 595.7×397.2 |
| 150% | 960 | 0 | none | 75 | 481.7×321.1 |

At 150% the CSS width crosses the burger breakpoint and the burger appears; that matches the reference breakpoint. Fold screenshots at 360, 768, 60%, 125% and 150% show the full hero crop intact.

## 9. Link audit

| Destination | Result |
| --- | --- |
| `/` | 200 |
| `/menu` | 200; search input and category filters present |
| `/offers` | 200 |
| `/visit` | 200 |
| `/app` | 200 |
| `/login` | 200 |
| `/account/card` | 200 |
| `/menu/ashoka-halwa` | 200 |
| `/menu/home-murukku` | 200 |
| `/menu/rose-milk` | 200 |
| Google Maps | live `mapUrl` from shop content; opens in a new tab |
| Swiggy | reference source URL, `rel=noopener`, new tab |
| `tel:+919629870690` | reference number and label preserved |

No in-page hash links remain except the skip link (`#main`). No reference `#/route` href is rendered.

## 10. Quality gates

| Gate | Result |
| --- | --- |
| `pnpm --filter web lint` | pass |
| `pnpm --filter web typecheck` | pass |
| `pnpm --filter web build` | pass, 74 pages |
| `pnpm --filter web test` | 39 pass, 1 fail (pre-existing) |
| New landing tests | `landing-data.test.ts` 4/4, `landing-promos.test.ts` 4/4 |
| Production parity | repeated on the final `next start` build |

The one test failure is pre-existing and unrelated: `src/components/session-provider.test.tsx` expects `admin` but receives `guest` in the mocked Supabase session. No landing code touches it.

## 11. Fix passes

1. **App-strip bilingual markup.** The reference's generic `.app-strip span` rule styled every nested span, so wrapping both languages inside one chip produced extra pills and 48px of extra height. Fixed by duplicating whole nodes; 1440 height returned to 117 and 390 to 165, matching the reference.
2. **Crest decoration.** The reference logo CSS carried a ring/shadow. Kept the reference's `border-radius:50%` but removed only the shadow/ring, then verified computed geometry (57.0156 at 1440, 39 at 390) against the reference. Also removed the `icons` metadata entry so `logo.png` is not used as a favicon outside the header/footer lockup.

## 12. Known deltas and owner-review items

1. **Offers block** — intentional live content; height delta table above.
2. **Crest** — `logo.png` instead of `amma.svg`, the only sanctioned visual deviation.
3. **Favicon 404** — the landing requests `/favicon.ico` and gets 404. The reference's inline favicon is the amma emblem; shipping it would conflict with the crest/logo rule, and using `logo.png` as a favicon would violate "header/footer lockup only". Non-visual, no layout effect. Decide separately if a neutral favicon is wanted.
4. **Phone number** — the reference CTA `+91 96298 70690` / `tel:+919629870690` is preserved. The live shop record still contains the placeholder `+91 431 000 0000`; owner should confirm the public number before launch.
5. **Address/hours/discount** — reference full address retained; live map URL used; live hours `Daily, 8:00 AM - 9:00 PM` normalised to the reference's en-dash/period style; live 10% settlement discount used.
6. **Menu overlay** — live values replace reference values by slug/alias. `badam-milk` now shows the live ₹50 (reference ₹60); `ras-malai` has no live match and keeps the reference ₹60 and `/menu` link; live marketing prefixes in product names are not imported, preserving the owner-approved landing copy.
7. **TA offer titles** — English because the reference builder prints only `title`; changing this would be a new behaviour, not a port.
8. **Photo texture** — expected `srcset` selection delta, explained in §5.
9. **TA glyph anti-alias** — 162 pixels in the ledger, no metric change.
10. **`.place` selector artifact** — hidden English node captured by the automated selector; visible Tamil node matches exactly.

## 13. Evidence index

All under `.qa-temp/landing-ref/`:

- `asset-manifest.json` — image/font/logo bytes + SHA-256.
- `verify/ref-{en,ta}-{1440,390}-info.json`, `verify/next-{en,ta}-{1440,390}-info.json`.
- `verify/summary.json` — section heights, overflow, broken images, errors.
- `verify/parity.txt` — computed-style comparison.
- `verify/textdiff-{en,ta}-{1440,390}.txt` — body-text diffs (one offers hunk each).
- `verify/interactions.json` — all interaction results.
- `verify/matrix/matrix.json` — width/zoom matrix.
- `verify/netcheck.txt` — only 404 is `favicon.ico`; visit image decodes 2172.
- `verify/routecheck.txt` — route status and `/menu` search/filter evidence.
- `verify/test-final.txt` — full test output.
- `verify/*.png` — 96 reference/port captures, folds, full pages, and section crops.
- `final-cmp-*.png`, `final-diff-*.png`, `final-ledgerdiff-ta.png`, `final-ta-glyph*.png` — final side-by-side and diff images.
- `ref-readable.css`, `ref-app.js`, `ref-ta.html` — readable reference extracts.
- `scripts/` — the temporary Puppeteer/Python drivers, moved out of `apps/web`.

## 14. Blockers

None for the landing port. The owner-review items in §12 are decisions, not blockers. No commits, pushes or production deployments were made.
