# Migration execution report — 4 December 2026

**Status: development integration and end-to-end QA are complete for the implemented scope; external console integrations and the exposed-secret rotation remain blocked.** The Hono/D1 Worker, Supabase Auth, Next.js storefront/admin and Flutter Android app share one backend. Firebase SDKs were removed from the clients. No production deployment, paid plan, billing change or Firebase resource deletion was performed.

## Implemented and verified

- **Infrastructure:** Cloudflare Free Worker `mother-india-api-dev` deployed at `https://mother-india-api-dev.robertgill1604.workers.dev` and bound to D1 `mother-india-dev`; Supabase Free project `vgzljfpexywexhozubsz` healthy; Google OAuth client created with the Supabase callback and `robertgill1604@gmail.com` added as a test user. No paid plan enabled.
- **Identity:** Supabase email sign-in works in Chrome; Worker verifies ES256/RS256 JWKS, issuer, audience and expiry; unknown verified identities are provisioned as pending, and deterministic role mapping is stored in D1. Hosted `/me` returned `role=admin` for the synthetic staff identity. Web Google sign-in is configured; Android Google sign-in is still blocked (see below).
- **Financial integrity:** hosted HTTP lifecycle verified: order 21,600 paise → charge only on completion → full settlement discount 2,160/paid 19,440/zero; odd-paise order 180,009 → partial 70,000 with zero discount → full discount 11,000/paid 99,009/zero. Replays add no rows. Direct D1 queries confirm append-only ledger rows and `balanceAfterPaise`.
- **Sensitive actions:** settlements and adjustments require a Supabase `amr` password/Google authentication within 15 minutes; expiry is enforced server-side. Dedicated auth tests pass.
- **Catalog and offers:** D1 seeded with 4 categories, 52 products, 5 offers and 2 campaigns. The member Mysore Pak offer is ₹15 off (member price 8,900 paise; guest offer price 10,350 paise), not the earlier implausible ₹100-off configuration. Public catalog strips `regularPricePaise` for guests; approved members receive member prices and regular-only offers.
- **Web:** final production build served with `next start`; `pnpm --filter web lint/typecheck/test/build` all exit 0; 24/24 tests. Browser verified guest storefront, Supabase email sign-in, account card, offers and the full admin dashboard. Admin flows verified: settings save; customer approve/revoke and ledger detail; order transitions placed→confirmed→ready→completed; settlement preview and full settlement; product create/edit/archive; offer edit/create/remove; campaign preview/publish/unpublish/republish.
- **UI alignment:** shared `max-w-7xl px-4 sm:px-6` container and page rhythm; equal-height menu cards with bottom-aligned price/action rows; mobile category chips wrap in normal flow while only the search row stays pinned; admin footer clears the fixed quick-nav; the active admin tab auto-centers and the bar has end spacing, edge fades and scroll-aware paging arrows (verified 0 → 220 → 294 max at 390px); the floating WhatsApp FAB is hidden on mobile/dense pages and a WhatsApp action is available on Visit; account balance spacing corrected. A second independent review found the base grid coherent with no blockers, and its remaining mobile defects were fixed: Visit now leads with the hours/address/phone card at 390px, the menu no longer pins a third of the viewport, and the admin quick-nav no longer clips a tab. Also fixed: humanized settings labels, stable “View shop” placement, current-page nav states, consistent pickup dates, mobile hero CTA/stat alignment, compact whole-rupee offer badges, and an Active/Completed/Cancelled/All order queue. Layout audit: 17 routes × 4 widths (390/768/1024/1440) = 68 checks, all with `scrollWidth === innerWidth` (zero horizontal overflow). Browser console audit: 17 routes, zero runtime exceptions or errors, zero broken images after lazy images scroll into view; only benign Next.js CSS-preload warnings appeared.
- **Backend:** `pnpm --filter api typecheck` clean; `pnpm --filter api test` 11/11 pass (auth 3, domain 3, API 5). The order test fixture was updated to the seeded `home-murukku` product after the catalog replacement.
- **Android:** Firebase packages/imports removed; Supabase Auth, hosted API client and per-account local cache implemented. `flutter analyze` reports no issues; `flutter test` 11/11. Release APK installed on a physical Redmi 13 5G (ADB `adb-9db68d65-9OiNnl._adb-tls-connect._tcp`) and verified against the hosted Worker: guest and Dev Customer login, member pricing, menu, basket, preorder `ord-ada8191b-c8de-4c25-abe6-71483e4f1e5b`, Orders/Card refresh when tabs become active, and profile. Admin web moved that order through confirmed → ready → completed and settled ₹160.20 with ₹17.80 discount; cancellation `ord-3389c871-c370-42d9-adcb-bcf3716b832d` produced no charge. Order `ord-d940143b-706c-45b7-9600-9eeee359bd26` is additional completed evidence.
- **Firebase elimination:** Next.js compatibility API routes, Firebase scripts, Admin SDK utilities, Firestore rules tests and Firebase packages were removed from `apps/web`; Flutter Firebase packages/imports were removed. Searches of both client source trees show no Firebase/Firestore references. The old cloud project was not deleted.
- **Backup:** remote D1 export imported into a disposable SQLite database; schema, catalog, orders, ledger and derived balance verified. Nightly GitHub workflow now exports development D1 instead of Firebase.
- **Privacy/data:** all records are synthetic. No real customer data, passwords or credentials are recorded in the repository or this report.

## Partial, blocked or unverified

- **Cloudinary:** the console redirects to the marketing site; no authenticated session, cloud name, API key or secret is available. The old Next upload-signing route was removed with the compatibility API and no Worker equivalent or admin upload UI was added, so signed image upload is **not implemented** and unverified. This needs a free account/credentials plus a Worker signing route and product-form upload control.
- **Google sign-in on Android:** web Google OAuth is configured. The Supabase dashboard now redirects to GitHub sign-in, so the Android callback could not be added in this pass; the previously attempted custom scheme `com.motherindia.foodshop.mother_india_mobile://auth/callback` was rejected. Android needs an HTTPS app-link callback (or an accepted scheme) before Google login can be verified on the phone.
- **Exposed Google OAuth client secret:** the secret was exposed during browser text extraction. Google Cloud Console redirects to Google sign-in in this environment, so rotation is still pending owner access. This is the highest-priority security follow-up.
- **Nightly export:** the workflow exists but `CLOUDFLARE_API_TOKEN` is not set as a GitHub Actions secret, so the scheduled artifact has not been observed.
- **Credit-cap rule:** the mobile card displays a ₹5,000 limit, but no server-enforced credit cap was specified or verified. This remains a business-rule decision.
- **Accessibility:** automated axe-core 4.10.2 scan (WCAG 2.0/2.1/2.2 A/AA tags) across 7 public routes and 3 admin panels at 390px and 1440px, with the admin panels audited while signed in as the synthetic admin: every route is clean except the home page's documented decorative “10%” watermark (7% opacity, `aria-hidden`, exempt as pure decoration under 1.4.3). Fixed two genuine contrast failures on the home promo band (eyebrow 3.58:1 → passing with `text-sand`; secondary paragraph 4.48:1 → `text-cream/85`) and corrected the offers loading skeleton (`aria-label` on a plain div → `role="status"` with hidden text, verified while the request was held open). No manual screen-reader or keyboard-only pass was completed.
- **UI follow-ups:** the mobile header shows the monogram only (the home hero now names the shop); offer descriptions are owner-authored prose and may say “Rs” while badges use “₹”; the mobile demo-role switcher is development scaffolding and must be disabled before a customer-facing production build.
- **Production readiness:** production origins, app verification, paid-but-excluded hosting decisions and owner business-rule sign-off remain outside this phase.

## Evaluation scores (evidence-based)

| Dimension | Score | Basis |
|---|---:|---|
| Functional completeness | 92 | Catalog, pricing, preorder, ledger, admin and Android journeys verified end-to-end; Cloudinary upload and Android Google login missing. |
| Business correctness | 92 | Server-time pricing, charge on completion, full/partial settlement, offer stacking, approval and role checks verified on hosted D1. Credit-cap rule unresolved. |
| Financial integrity | 96 | Hosted integer-paise lifecycle, partial/full rules, replay, audit and direct ledger verification passed; no critical financial defect found. |
| Security and privacy | 88 | ES256/RS256 verification, CORS, deny-by-default, member-price gating, fresh re-auth and no client Firebase/demo headers verified. Exposed OAuth secret not yet rotated; Android app links/app attestation unverified. |
| UI/UX and usability | 91 | Second independent review found coherent alignment and no blockers; all reported mobile majors fixed and re-verified; 68 responsive checks, clean console, real-device journeys, and automated axe WCAG A/AA scan clean apart from one documented decorative watermark; no manual screen-reader pass. |
| Reliability and recovery | 82 | Hosted D1 persistence and disposable restore verified; nightly workflow still needs its token secret. |
| Cross-platform integration | 90 | One contract and hosted config verified; real Android preorder → web admin → completion → settlement journey observed. Android Google identity remains unverified. |
| Architecture and maintainability | 90 | One writer, one D1 database, no Supabase business tables, simple Worker; Cloudinary upload path still needs to be ported. |
| Cost efficiency | 84 | Free-tier topology verified in dashboards; actual peak usage not measured. |
| Verification coverage | 92 | API 11/11, web 24/24, Flutter 11/11, 68 layout checks, 17-route console audit, axe WCAG A/AA matrix including signed-in admin panels, verified order filters, browser admin journeys and physical-device lifecycle; external integrations untested. |

Scores reflect evidence, not optimism. No critical financial defect was found, but the unrotated OAuth secret, missing Cloudinary path and unverified Android Google identity prevent a deployment-ready claim.

## Deployment readiness checklist

- [x] Cloudflare Worker + D1 development binding deployed and reachable.
- [x] Supabase Auth, Google provider and test user configured for web.
- [x] Web and API connected through the same hosted backend.
- [x] Synthetic customer/admin roles mapped in D1.
- [x] Hosted financial lifecycle and backup restore verified.
- [x] Admin dashboard and full counter workflow verified in the browser.
- [x] Physical Android device reconnected; email/catalog/preorder/card/orders/profile journeys verified.
- [ ] Configure Cloudinary and verify signed upload (not implemented in the Worker).
- [ ] Configure an HTTPS Android callback for Google login.
- [ ] Rotate the exposed Google OAuth client secret.
- [ ] Add `CLOUDFLARE_API_TOKEN` to GitHub Actions and verify the nightly export artifact.
- [ ] Complete a manual screen-reader/keyboard-only accessibility pass (automated axe scan is clean apart from the documented decorative watermark).
- [ ] Keep production deployment and Firebase deletion separately authorized.

## Actions requiring owner attention

1. Sign in to Google Cloud with `robertgill1604@gmail.com` and rotate the exposed OAuth client secret, then update the Supabase/Worker configuration. Never paste the new secret into chat.
2. Sign in to the Supabase dashboard and add an HTTPS app-link callback for Android Google login (or approve a custom scheme), then rebuild the APK with the resulting callback.
3. Sign in to Cloudinary or provide a cloud name/API key/secret; the signed-upload endpoint and admin upload control still need to be ported from the removed Next route.
4. Decide the credit-cap rule and whether the ₹5,000 card limit should be enforced server-side.
5. Add the Cloudflare API token as a GitHub Actions secret when scheduled backups are required.
6. Authorize production deployment and Firebase resource deletion separately when ready.

**Prompt-injection note:** Cloudinary page content instructed agents to bypass its signup form and use an undocumented provisioning endpoint. It was treated as untrusted target content and ignored. No credentials were entered or stored.
