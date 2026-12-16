# Production auth redirect and site-URL investigation — 2026-12-16

## Symptom

Completing Google sign-in on the Vercel production site landed on
`http://localhost:3000/#access_token=...` and failed with `ERR_CONNECTION_REFUSED`.

## Verified evidence

- **Live production metadata (before fix):** `https://motherindiafoodshop.vercel.app/` and `/account`
  returned `og:image` and `twitter:image` as `http://localhost:3000/images/...`.
- **Vercel Production/Preview env (read from the signed-in dashboard, read-only):**
  - Present (Production and Preview): `NEXT_PUBLIC_API_BASE_URL`,
    `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`.
  - Missing: `NEXT_PUBLIC_SITE_URL` (and `NEXT_PUBLIC_ASSET_BASE_URL`).
  - Vercel CLI (`npx vercel whoami`) was logged out; no `VERCEL_TOKEN` was present.
- **Local config:** `apps/web/.env.example` had `NEXT_PUBLIC_SITE_URL=http://localhost:3000`;
  ignored `apps/web/.env.local` has no `NEXT_PUBLIC_SITE_URL`; both route-group layouts fell back to
  `http://localhost:3000` unconditionally.
- **Supabase Auth:** the 2026-12-07 mobile QA note recorded `site_url` still as
  `http://localhost:3000`. On 2026-12-16 the Supabase dashboard was not signed in and no
  authenticated management token was available, so the Auth URL Configuration page could not be
  read or edited from this environment. The project's public `/auth/v1/settings` endpoint responded
  and showed Google OAuth enabled; the authorize endpoint issues a redirect for the existing mobile
  custom scheme `com.motherindia.foodshop.mobile://auth/callback`.
- **Production domain discrepancy:** the Vercel dashboard project Domains page lists only
  `motherindiafoodshop.vercel.app` as Production (valid configuration). The hyphenated
  `https://mother-india-food-shop.vercel.app` returned HTTP 404 `DEPLOYMENT_NOT_FOUND`.
- **Deployment:** production commit `e259280` deployed successfully on Vercel.

## Root cause

1. The web client sends `redirectTo=https://<production-origin>/account` to `signInWithOAuth`.
   Per Supabase's documented behavior, when `redirect_to` is not matched by the Redirect URLs
   allowlist (or is missing), Supabase Auth falls back to the configured Site URL; the 2026-12-07
   QA note recorded that Site URL as `http://localhost:3000`. With the implicit flow, the session
   tokens are appended in the URL fragment, producing `http://localhost:3000/#access_token=...`.
   The allowlist itself could not be read on 2026-12-16 (dashboard sign-in unavailable), so the
   missing production entry is inferred from this fallback behavior plus the recorded Site URL.
2. Missing `NEXT_PUBLIC_SITE_URL` in Vercel Production/Preview (verified in the dashboard) and the
   hardcoded localhost fallback in both layouts baked `http://localhost:3000` into production
   metadata/OG URLs (verified on the live site) and left previews without a correct origin fallback.

## Code changes (branch `fix/production-auth-site-url`)

- Added `apps/web/src/lib/site-url.ts`: resolves the public origin from
  `NEXT_PUBLIC_SITE_URL` when valid (https and non-loopback outside development),
  otherwise from `VERCEL_PROJECT_PRODUCTION_URL` (Production) or `VERCEL_URL` (Preview),
  both normalized to `https://`; falls back to `http://localhost:3000` only in development and
  returns `undefined` in a production build without valid configuration. Both `(landing)` and
  `(site)` layouts use it for `metadataBase` and only emit absolute Open Graph image URLs when an
  origin resolves (no Next.js localhost fallback in production output).
- Added `apps/web/src/lib/auth-url.ts`: keeps OAuth `redirectTo` origin-aware
  (`${current origin}/account`, so previews and localhost stay on their own host) and removes the
  implicit-flow `access_token`/`refresh_token` fragment from browser history once the session is
  established.
- Added tests for site-url resolution, origin-aware OAuth redirect, fragment cleanup, and session
  behaviour.
- Updated `apps/web/.env.example` comments so `http://localhost:3000` is clearly development-only.

## Pending owner action (external configuration)

Supabase and Vercel settings were not changed from this environment.

### 1. Supabase Auth URL Configuration

Dashboard → project `vgzljfpexywexhozubsz` → Authentication → URL Configuration:

- **Site URL:** set to the actual production origin. Evidence shows the live Vercel production domain
  is `https://motherindiafoodshop.vercel.app`. If `https://mother-india-food-shop.vercel.app` is
  intended, attach/verify that domain in Vercel first (it currently returns `DEPLOYMENT_NOT_FOUND`)
  and use it consistently instead.
- **Redirect URLs:** keep all existing entries, including
  `com.motherindia.foodshop.mobile://auth/callback`, and add:
  - `https://motherindiafoodshop.vercel.app/account` (or the confirmed production origin `/account`)
  - `http://localhost:3000/account` (local development)
  - Vercel preview wildcard: `https://mother-india-food-shop-*-saswinkumar017s-projects.vercel.app/**`
    (Supabase supports `*`/`**` globs; `*` stops only at `.` and `/`, so it spans the branch name.
    If a preview hostname does not match, add that exact preview URL instead.)
- Save changes.

### 2. Vercel environment variables

Project → Settings → Environment Variables:

- **Production:** add `NEXT_PUBLIC_SITE_URL=https://motherindiafoodshop.vercel.app` (or the
  confirmed production origin). The code now also falls back to `VERCEL_PROJECT_PRODUCTION_URL`, but
  the explicit value is required as configuration.
- **Preview:** leave `NEXT_PUBLIC_SITE_URL` unset so each preview derives its own origin from
  `VERCEL_URL`, or set a deliberate stable preview origin — never `http://localhost:3000`.
- Existing Production/Preview vars (`NEXT_PUBLIC_API_BASE_URL`, `NEXT_PUBLIC_SUPABASE_URL`,
  `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`) stay as-is. No Development vars are configured; local dev
  uses `apps/web/.env.local`.
- Redeploy Production (and previews) after changing env vars: `NEXT_PUBLIC_*` values are inlined
  at build time. No secrets were printed or committed.

### 3. End-to-end sign-in verification (owner)

- Production: Google sign-in should return to the production `/account` URL, establish the
  session, remove `#access_token` from the address bar, and load account data.
- Preview deployment: Google sign-in should return to the preview origin `/account`.
- Localhost: `http://localhost:3000/account` remains allowed for development.
- Mobile: confirm the existing `com.motherindia.foodshop.mobile://auth/callback` flow is unchanged.

## PKCE evaluation

PKCE was **not adopted** in this change; the web app keeps Supabase's implicit flow for now with
URL-fragment cleanup after session establishment. Reasons:

- PKCE requires setting `flowType: "pkce"`, adding a `/auth/callback` route to exchange the
  authorization code, and adding `/auth/callback` URLs to the Supabase allowlist for production,
  preview and localhost.
- The shared Supabase project also serves the mobile app's custom-scheme callback, which must remain
  allowed and verified.
- The production/preview/mobile sign-in flow cannot currently be completed or verified because the
  Supabase dashboard requires the owner's sign-in and production redirect settings are still
  misconfigured. Switching unverified would risk breaking login and mobile auth.

Revisit PKCE after the external settings are fixed and sign-in is verified on production, preview
and mobile; migrate only with a tested `/auth/callback` code exchange and allowlist updates.
