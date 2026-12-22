# Mother India Food Shop — Phase 1 Plan

> **Superseded product rules (19 Dec 2026):** The customer privilege card, credit balance/ledger/statements, settlements, adjustments, member pricing, regular-only offers, account approval queues and regular-only campaign sections have been **removed** from the product (API, web, Android and migration `0005_remove_privileges.sql`). Every signed-in customer now has identical access: one menu price, all active offers/campaigns, preorders paid at the counter, order history and the notification center. New sign-ups are active immediately; admins can deactivate/reactivate accounts. References to those removed features below are historical Phase 1 design only.

**Status:** draft v3 · 27 Nov 2026
**Scope:** installable PWA (public + customer + admin) · Flutter Android (customer + admin) · shared Firebase
**Hard constraint:** Firebase **Spark (free)** plan
**Related:** [Feature map](./feature-map.md) · [Phase details](./phases.md) · [Implementation history](./implementation.md)

**How to use this plan:** This is the authoritative Phase 1 product and Firebase design baseline. Its provider-specific tasks and cost estimates describe that design. For the proposed replacement, see the [migration draft under review](./plans/firebase-migration/draft.md). It has not superseded this baseline or authorized new infrastructure.

---

## 1. What Spark actually allows

Spark is not "Firebase with quotas" — several products do not exist on it at all. Verified against current Firebase docs:

| Service | Spark | Impact | Replacement |
|---|---|---|---|
| Cloud Functions | Not available | No callables, triggers or server jobs | Next.js API routes |
| Cloud Storage | Not available (since Feb 2026) | No Firebase image uploads | Cloudinary free tier |
| Phone Auth (SMS) | Not available | No OTP login | Email + password (normal accounts) |
| App Hosting | Not available | No Firebase-hosted Next.js | Vercel (or Netlify) |
| Cloud Scheduler | Not available | No cron | GitHub Actions |
| Managed backups | Not available | No point-in-time recovery | Scheduled JSON export |
| Firestore | 1 GiB · 50k reads · 20k writes · 20k deletes per day | Hard daily caps | Public content snapshots + caching |
| Auth (email/password) | 50k MAU | — | — |
| FCM · Analytics · App Check | Included | — | — |

**Consequence:** Firebase supplies identity and data. **The backend is the Next.js server.** Every mutation goes through `/api`, never from a client SDK.

This is also the shape the money logic needs: one writer, server-side, transactional.

---

## 2. Surfaces and roles

| Surface | Who | Delivery |
|---|---|---|
| Landing page | Guests | Web, SEO-first |
| Customer web app | Regular customers | **Installable PWA** |
| Admin web app | Admin | **Installable PWA** (desktop and phone) |
| Customer Android | Regular customers | Flutter, Play Store |
| Admin Android | Admin | Same Flutter app, **full admin** |
| Public Android | Guests | Same Flutter app, browse without login |

The PWA and the Flutter app are both **full** admin surfaces. Every admin action — product CRUD with photo upload, offer audience, campaign publish, settlement, reports — works on Android. The mobile layouts are task-shaped, not shrunk desktop tables.

### What the admin controls

Everything customer-facing is configuration, not code. No festival, offer, audience or theme rule is hardcoded in either client.

| Area | Admin controls | Reaches clients via |
|---|---|---|
| Products | name, price, photo, availability, order | `content/menu` |
| Offers | audience (everyone / regular), discount, window, products | `content/offers`, `content/offers_regular` |
| Campaigns | theme, hero, sections, schedule, publish | `content/campaign` |
| Shop | hours, phone, address, app link, discount rate | `settings/shop` → `content/shop` |
| Credit | global credit cap | `settings/shop` — server-side only |
| Customers | create, approve, revoke, reset password | role + `regular` claim |
| Orders | confirm, ready, complete, reject | status + ledger charge |
| Money | settle, adjust | ledger |
| Access | admin accounts, active switch | API authorization |

Every mutation is written by the API and recorded in `auditLog`.

---

## 3. Architecture

```
┌──────────────────────────┐        ┌───────────────────────┐
│  Next.js — PWA           │        │  Flutter — Android    │
│  public · customer       │        │  customer + admin     │
│  admin                   │        │                       │
└──────────┬───────────────┘        └───────────┬───────────┘
           │                                    │
           │   writes: HTTPS + Firebase ID token
           └──────────────┬─────────────────────┘
                          ▼
           ┌──────────────────────────────────┐
           │  Next.js API routes              │
           │  auth · pricing · orders         │
           │  settlement · campaigns · upload │
           └───────┬──────────────────┬───────┘
                   │ Admin SDK        │ signed upload
                   ▼                  ▼
           ┌───────────────┐   ┌──────────────┐
           │  Firestore    │   │  Cloudinary  │
           └───────▲───────┘   └──────────────┘
                   │ direct reads: public content + own records
                   └────────── both clients ──────────
```

### Invariants

1. **No client writes.** Firestore rules deny all writes. Clients read only public content and their own records.
2. **One writer.** The Next.js API is the only component that mutates data.
3. **Money is integer paise.** No floats in the DB, API or UI.
4. **The ledger is append-only.** Corrections are new entries, never edits.
5. **Balances are derived.** `users.balancePaise` is a cache, rebuildable from `ledger`.
6. **Prices are computed server-side.** Clients send product IDs and quantities, never prices.
7. **One money format.** Amounts render as ₹ with `en-IN` grouping from integer paise. No raw hex in components — design tokens only. 44px minimum tap targets.
8. **Every screen has four states.** Loading, empty, error and offline. A screen without them is not done.
9. **One API contract.** Web and Flutter consume the same `/api/v1/*` contract. Business logic lives in the API, never duplicated in a client.

Rule 1 has a useful side effect for the PWA: because writes go through `fetch()` and not the Firestore SDK, **Firestore's offline write queue can never replay a financial write**. Offline means read-only, by construction.

---

## 4. Web as a PWA

### Why

- Installable on Android from the browser — no Play Store review for admin fixes.
- The full admin dashboard reaches the owner's phone without a second Flutter codebase.
- Offline menu and offers for customers on weak mobile data.
- Web push for order updates (P2, post-launch).
- One codebase for browser and installed app.

### What ships

| Piece | Implementation |
|---|---|
| Manifest | `app/manifest.ts` — name, icons 192/512 maskable, `display: standalone`, shortcuts (Menu, My Card, Admin) |
| Service worker | `app/sw.ts` via **Serwist** — precache shell, runtime caching, `/~offline` fallback |
| Install prompt | Capture `beforeinstallprompt`; show it after a meaningful action (first order or install page), never on first load; track `appinstalled` |
| Update flow | `skipWaiting` + toast "New version available"; never auto-reload mid-form |
| Offline banner | Connectivity state + "showing saved data" label |
| Web push | FCM for web (P2, post-launch), permission requested after a user action, not on load |
| Cache hygiene | Wipe SW caches and Firestore IndexedDB on logout |
| Headers | `/sw.js` → `Cache-Control: no-cache`; scope at root |

**Build caveat:** Next.js 16 defaults to Turbopack. `@serwist/next` classic mode needs Webpack (`next build --webpack`) or the `@serwist/turbopack` integration. Decide this in Phase 0 — it is the kind of thing that costs a day if discovered late.

### Two cache layers

| Layer | Caches | Does not cache |
|---|---|---|
| Service worker | HTML shell, JS, CSS, fonts, product images | `/api/*`, admin pages |
| Firestore IndexedDB | `content/*`, own user/orders/ledger | anything for other users |

Firestore web persistence is opt-in:

```ts
initializeFirestore(app, {
  localCache: persistentLocalCache({
    tabManager: persistentMultipleTabManager(),
  }),
});
```

### Caching policy

| Request | Strategy | Notes |
|---|---|---|
| App shell | Precache, cache-first | versioned per build |
| Navigations | Network-first, offline fallback | keeps ISR pages fresh |
| Product images | Cache-first, 30-day expiry | Cloudinary URLs |
| `content/*` docs | Firestore persistent cache | not the service worker |
| Own orders / ledger | Firestore persistent cache | read-only offline |
| `/api/*` | **Network-only** | `Cache-Control: no-store` |
| Mutations | **Network-only** | never queued |

### Offline behaviour

| Role | Offline can | Offline cannot |
|---|---|---|
| Guest | browse menu, offers, campaign, shop info | — |
| Customer | see cached balance, statement, order history | place an order, cancel |
| Admin | see an "offline" screen | anything — no admin data is cached |

### Security

- No admin HTML or API response enters the service worker cache.
- Logout wipes SW caches **and** the Firestore IndexedDB cache — important on a shared counter device.
- Admin session locks after 15 minutes idle; money and destructive actions require confirmation and re-authentication.
- The OS-level PWA theme colour is fixed in the manifest. Campaign themes only change in-app colours, not the installed icon or status bar.

---

## 5. Public content snapshots

A customer app that reads 40 product documents on every launch burns 40 reads. At 200 launches/day that is 8,000 reads — 16% of the daily cap for one screen.

Instead, the API maintains five public documents:

| Document | Contains |
|---|---|
| `content/menu` | categories + available products |
| `content/offers` | active offers visible to everyone, plus the count of member offers |
| `content/offers_regular` | active **member-only** offers — regular customers only |
| `content/campaign` | active campaign + theme + sections |
| `content/shop` | public projection of `settings/shop`: name, phone, address, hours, map link, app URL, discount rate, default theme |

A guest reads **4 documents**; a regular customer reads 5. Both the PWA and Flutter cache them offline for free. Web renders them with ISR. The admin still edits normal collections; the API rebuilds the snapshots in the same operation.

---

## 6. Data model

All money fields are **integer paise** (`₹450.00` → `45000`).

```ts
settings/shop
  name, phone, address, hours, mapUrl, appDownloadUrl
  discountRateBps          // 1000 = 10%
  creditLimitPaise
  defaultTheme: { primary, accent, surface, onSurface }
  updatedAt, updatedBy
```

```ts
content/{docId}            // public snapshots, written only by the API
  menu | offers | offers_regular | campaign | shop
  payload: object
  version: number
  updatedAt: Timestamp
```

`settings/*` is the admin-owned source. `content/*` is derived and rebuilt in the same transaction as the source change — never edited directly.

```ts
users/{uid}
  email, name, phone                 // email is the login; phone is optional
  role: 'regular' | 'admin'   // guests are unauthenticated
  isActive: boolean
  balancePaise: number        // cache, derived from ledger
  hasBalance: boolean         // for the aging query
  oldestUnpaidAt: Timestamp | null
  mustChangePassword: boolean
  fcmTokens: string[]         // web + Android devices
  lastActiveAt: Timestamp
  createdAt, updatedAt
```

```ts
products/{id}
  name, slug, description
  categoryId
  pricePaise
  imageUrl, imagePublicId
  isAvailable, sortOrder
  tags: string[]
  createdAt, updatedAt
```

```ts
categories/{id}
  name, sortOrder, isActive
```

```ts
offers/{id}
  title, description
  audience: 'public' | 'regular'   // who may see and use it
  kind: 'percent' | 'flat'
  percentBps: number | null        // 1000 = 10%
  flatOffPaise: number | null
  productIds: string[]
  startsAt, endsAt
  isActive
  bannerImageUrl
  sortOrder
```

`content/offers_regular` contains **only** the member-only extras. A regular client merges it with `content/offers`; a guest never receives the member document.

```ts
campaigns/{id}
  name, slug
  status: 'draft' | 'published'
  publishedAt, publishedBy
  startsAt, endsAt
  theme: { primary, accent, surface, onSurface }
  hero: { title, subtitle, imageUrl, ctaLabel, ctaHref }
  sections: Array<
    | { type: 'productCarousel', title, productIds[] }
    | { type: 'offerGrid',       title, offerIds[] }
    | { type: 'regularOffers',   title }          // resolved from the member snapshot
    | { type: 'banner',          imageUrl, href }
    | { type: 'textBlock',       title, body }
  >
  version, updatedAt
```

```ts
orders/{id}
  userId
  customerName, customerPhone        // snapshot at placement
  items: Array<{ productId, name, pricePaise, qty, lineTotalPaise }>
  totalPaise
  status: 'placed' | 'confirmed' | 'ready' | 'completed' | 'cancelled' | 'rejected'
  pickupAt, note
  ledgerEntryId: string | null
  idempotencyKey: string
  statusHistory: Array<{ status, at, by }>
  createdAt, updatedAt
```

```ts
ledger/{id}
  userId
  type: 'charge' | 'settlement' | 'adjustment'
  orderId: string | null
  chargePaise      // increases what is owed
  discountPaise    // reduces what is owed
  paidPaise        // reduces what is owed
  balanceAfterPaise
  method: 'cash' | 'upi' | null
  note
  createdBy
  createdByDevice: string | null   // Android device id or 'web'
  createdAt
  idempotencyKey?: string
```

```ts
auditLog/{id}
  actorUid, actorName
  action            // 'product.create' | 'offer.update' | 'customer.approve' | 'settlement.create' | ...
  entity            // 'product' | 'offer' | 'campaign' | 'customer' | 'order' | 'ledger'
  entityId
  summary           // human-readable, no secrets
  device            // Android device id or 'web'
  at
```

**Balance**

```
balance = Σ chargePaise − Σ discountPaise − Σ paidPaise
```

---

## 7. Security rules (sketch)

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {

    match /content/{doc} {
      // member-only offers require the regular claim
      allow read: if doc != 'offers_regular'
                    || (request.auth != null && request.auth.token.regular == true);
      allow write: if false;
    }

    match /users/{uid} {
      allow read: if request.auth != null && request.auth.uid == uid;
      allow write: if false;
    }

    match /orders/{id} {
      allow read: if request.auth != null && request.auth.uid == resource.data.userId;
      allow write: if false;
    }

    match /ledger/{id} {
      allow read: if request.auth != null && request.auth.uid == resource.data.userId;
      allow write: if false;
    }

    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

The API uses the Admin SDK, which bypasses rules. Admin authorization is enforced in code by reading `users/{uid}.role` on every request.

---

## 8. API surface

All routes are `/api/v1/*` and run on the **Node runtime**, never Edge — `firebase-admin` needs Node APIs. Auth is `Authorization: Bearer <Firebase ID token>`.

### Customer

| Method | Path | Purpose |
|---|---|---|
| PATCH | `/me` | update name |
| POST | `/devices` | register FCM token |
| DELETE | `/devices/:token` | unregister on logout |
| POST | `/orders` | place preorder (server prices it) |
| POST | `/orders/:id/cancel` | cancel before confirmation |

### Admin

| Method | Path | Purpose |
|---|---|---|
| GET | `/admin/dashboard` | counters + recent activity |
| GET/PATCH | `/admin/settings` | shop info, discount rate, credit cap |
| GET/POST | `/admin/products` | list / create |
| PATCH/DELETE | `/admin/products/:id` | update / delete |
| POST | `/admin/products/:id/availability` | quick sold-out toggle |
| GET/POST | `/admin/categories` | list / create |
| PATCH/DELETE | `/admin/categories/:id` | update / delete |
| GET/POST | `/admin/offers` | list / create |
| PATCH/DELETE | `/admin/offers/:id` | update / delete |
| GET | `/admin/customers?q=` | search by name or phone |
| GET | `/admin/customers/:uid` | profile + ledger + orders |
| POST | `/admin/customers` | create regular account |
| POST | `/admin/customers/:uid/approve` | grant regular status |
| POST | `/admin/customers/:uid/revoke` | remove regular status |
| POST | `/admin/customers/:uid/reset-password` | issue temp password |
| GET | `/admin/orders?status=` | order queue |
| POST | `/admin/orders/:id/status` | confirm / ready / complete / reject |
| POST | `/admin/settlements` | full or partial settlement; full applies the discount |
| POST | `/admin/adjustments` | manual ledger correction |
| GET/POST | `/admin/campaigns` | list / create |
| PATCH | `/admin/campaigns/:id` | update |
| POST | `/admin/campaigns/:id/publish` | publish; replaces the active campaign |
| POST | `/admin/campaigns/:id/unpublish` | revert clients to the default theme |
| GET | `/admin/campaigns/:id/preview?as=` | render a draft as guest or regular |
| GET | `/admin/reports/outstanding` | aging list |
| GET | `/admin/reports/sales?from=&to=` | totals |
| POST | `/admin/uploads/sign` | Cloudinary signature |
| GET | `/admin/audit?entity=&from=` | audit trail |

Offer create/update accepts `audience: 'public' | 'regular'`. Approve/revoke also sets the `regular` custom claim. A preview renders a draft without touching `content/campaign`.

### Rules for every mutating route

- Verify ID token.
- Load role from Firestore; reject if not admin (for `/admin/*`).
- Validate the body with Zod.
- **Require** an `Idempotency-Key` header on order and settlement creation; store it; return the existing result on replay.
- Write the document, the derived snapshot/cache and the `auditLog` row in **one** Firestore transaction.
- Return the standard error envelope `{ error: { code, message, details? } }`; never leak stack traces.

---

## 9. Auth, roles and admin device security

| Role | How the account exists | Can |
|---|---|---|
| Guest | none | browse menu, offers, campaigns |
| Regular customer | created by admin in person | preorder, view own ledger and balance |
| Admin | seeded by script | everything |

- **No OTP, no SMS.** Phone number is a username, not a verified identity.
- The customer's email in Firebase Auth is `<phone>@users.motherindia.shop`. It never receives mail; the admin resets passwords.
- Admin creates the account at the counter with a temporary password and `mustChangePassword: true`.
- Trust comes from the **in-person approval**, not from the login method.
- `regular: true` is a **custom claim** used only to gate member-only content. Money and ledger checks still read `users/{uid}.role` from Firestore on every request. Claims can lag one token refresh — acceptable for marketing content, never for money.

### Because admin now works from a phone

- 15-minute idle lock on admin sessions (PWA and Flutter).
- Destructive actions require an explicit confirmation **and** fresh re-authentication: settlement, adjustment, revoke, delete, rate change.
- The settlement screen shows the math first — balance, rate, discount, amount to collect — before the confirm button.
- Biometric unlock in Flutter (`local_auth`); password re-entry in the PWA.
- Every ledger row records `createdBy` and `createdByDevice`.
- Revoking an admin is one switch (`users.isActive = false`) and takes effect on the next request.
- Lost device: revoke the account, unregister its FCM token.

> If the client insists on phone OTP later, it requires the Blaze plan, per-SMS billing, and DLT-registered SMS in India. It is a paid upgrade, not a config flag.

---

## 10. Money rules — defaults pending sign-off

| # | Rule | Default | Lives in |
|---|---|---|---|
| A1 | Partial settlement | Allowed; the 10% is earned only on a full settlement that brings the tab to zero | `lib/settlement.ts` |
| A2 | Offer + privilege discount | Offer sets the price at order time; 10% applies to the resulting balance. No second discount | `lib/pricing.ts` |
| A3 | When a preorder becomes a charge | On fulfilment (`completed`), not on placement | `lib/orders.ts` |
| A4 | Shops | One shop, one Firestore project | `settings/shop` |
| A5 | Normal customer accounts | Email + password signup; approval still needed for regular prices | `lib/auth.ts` |
| A6 | Admin settlement from a phone | Requires fresh re-authentication | `lib/auth.ts` |
| A7 | Member-only offers | Visibility is not entitlement — the order API re-checks the role before applying a regular-only offer | `lib/pricing.ts` |

Settlement flow:

1. Admin opens the customer; the screen shows balance, rate, discount, full-settlement amount, and the oldest unpaid date.
2. Re-authenticate. The client sends either `mode: 'full'` or `mode: 'partial'` with `paidPaise`; it never sends the discount — the server computes it.
3. In a transaction: read user + current balance.
4. If balance is 0, return 409.
5. **Full:** `discount = floor(balance * rateBps / 10000)`; `paid = balance − discount`; `balanceAfter = 0`; set `users.balancePaise = 0`, `hasBalance = false`, `oldestUnpaidAt = null`.
6. **Partial:** `discount = 0`; `paid = paidPaise` (must be > 0 and < balance); `balanceAfter = balance − paid`; keep `hasBalance = true` and leave `oldestUnpaidAt` unchanged.
7. Write the `ledger` settlement row with `charge=0`, `discount`, `paid`, `balanceAfter`.
8. Write the audit row in the same transaction.
9. Return a receipt payload (printable / shareable).

---

## 11. Campaigns

- **One published campaign at a time.** `content/shop.defaultTheme` holds the default theme when none is active.
- **Five fixed section types**, not a page builder: product carousel, public offer grid, member offer block, banner, text block. Unknown types are ignored by clients, so old apps never crash on new content.
- **Draft → preview → publish.** A draft never enters `content/campaign`. Preview renders it in the admin UI as a guest or as a regular, without publishing.
- **Schedule is evaluated client-side** from `startsAt` / `endsAt` in the published payload — no cron job needed. Outside the window, clients fall back to the default theme.
- `version` increments on publish. Clients keep the last-known-good payload and fall back to it if the fetch fails.
- Publishing writes `campaigns/{id}` and `content/campaign` in one transaction, with an audit row.
- Unpublish is one click and reverts every client to the default theme.
- The same theme schema renders in the PWA and Flutter — four colour tokens, no platform-specific CSS.
- Explicit non-goal: arbitrary drag-and-drop page building.

---

## 12. Build phases

Estimates assume one developer familiar with the stack, in dev-days.

| Phase | Scope | Days | Exit criterion |
|---|---|---|---|
| 0 · Foundation | repo layout, Firebase config, emulators, schema, rules + tests, seed, API skeleton, backup workflow, Serwist vs Turbopack spike | 4 | seeded menu renders; rules tests green; PWA builds |
| 1 · Public site + PWA + auth | landing, menu, product detail, offers, login, admin bootstrap, manifest, service worker, offline page | 8 | a guest installs the PWA and browses offline; a regular logs in |
| 2 · Admin web | product/category CRUD, image upload, offer CRUD + audience, customer management, approval, order queue, settlement, dashboard, audit log | 10 | full tab lifecycle works end to end |
| 3 · Customer PWA | card, balance, statement, preorder, order history, offline read | 7 | a regular places a preorder and reads the ledger offline |
| 4a · Customer Android | auth, menu, offers, preorder, ledger, profile | 11 | the same flows work on a device |
| 4b · Admin Android | full admin parity: dashboard, products + image upload, categories, offers + audience, customers + approval, orders, settlement + biometrics, adjustments, reports, settings, audit, CSV share, tablet layout | 11 | every web admin action works on a phone and a tablet |
| 5 · Campaigns + download | campaign engine, web manager, Android manager, draft preview as guest/regular, theme, sections, publish/unpublish, install page, Play Store page | 9 | a campaign changes both clients without a redeploy |
| 6 · Launch | App Check, rate limits, restore drill, SEO, Play Store, monitoring, Lighthouse audit | 5 | launch checklist signed off |
| **Total** | | **65** | ~13 weeks solo |

Task-level breakdown for every phase: **[phases.md](./phases.md)**.

**Merge gate for every phase:** `pnpm lint`, `pnpm typecheck`, `pnpm test`, `pnpm build`, `flutter analyze`, `flutter test`, and the Firestore rules tests must pass. No phase is done with a red gate.

**Phase 1 definition of done:** a guest installs the PWA and browses the menu offline. A regular customer is approved at the counter, preorders, sees the order move to *ready*, and opens a statement that sums to the balance. The admin creates a product with a photo, publishes a festival campaign, and settles a tab from his phone with the 10% discount. Every flow works in both the PWA and the Flutter app.

---

## 13. Cost

| Item | Plan | Cost |
|---|---|---|
| Firebase | Spark | ₹0 |
| Hosting | Vercel Hobby during build → Pro at launch, or Netlify free | $0 → $20/mo |
| Images | Cloudinary free tier | ₹0 |
| Domain | .in / .com | ~₹1,000/yr |
| Play Store | one-time registration | $25 |
| Monitoring | Sentry free tier | ₹0 |

At launch: **₹0/month if hosted on Netlify free, or ~$20/month on Vercel Pro**, plus domain.

---

## 14. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Firestore daily read cap | Site/app stops until midnight | Content snapshots, ISR, persistent cache, no per-visitor Firestore reads |
| No managed backups | A bad write is permanent | Nightly JSON export via GitHub Actions; restore drill in Phase 6 |
| Vercel Hobby is non-commercial | Account can be paused | Hobby for build/demo only; Pro or Netlify at launch |
| Stale service worker | Users see an old UI | Versioned precache, update toast, test the update path |
| Cached data on a shared counter device | Customer data leak | No admin caching, cache wipe on logout, idle lock |
| Admin phone lost or stolen | Unauthorised settlement | Re-auth before settlement, idle lock, remote revoke, device id in audit |
| Admin misconfiguration | Wrong audience or price goes live | Draft preview, audit log, one-click unpublish |
| Full admin parity doubles Flutter work | Phase 4b grows to 11 days | Shared API, reusable form toolkit, tablet testing; PWA remains the fallback |
| Regular claim lag | Member offers appear up to 1h late | Token refresh on resume; content only, never money |
| Password login is weaker than OTP | Account sharing | Admin-provisioned accounts, forced password change, rate limits |
| Cloudinary is a second vendor | Image lock-in | Store `imagePublicId`; URLs are replaceable |
| Spark caps are per project | Web + app + admin share one budget | Usage dashboard; alert at 60% |
| Firestore region is permanent | High latency if chosen wrong | Create in `asia-south1` (Mumbai) before the first write |
| PWA push on iOS | Not available outside installed PWA | iOS is out of scope; revisit with the iOS app |

---

## 15. Open decisions

**Original Phase 1 decision register.** D1–D4 below are historical decision labels (D1 here is not Cloudflare D1). For migration review, preserve the established single-shop rules: only full settlement earns the configured discount on the outstanding balance, partial payment earns none, offers set the order price and the charge posts on completion.
- D1 Partial settlement and discount eligibility
- D2 Offer + privilege discount stacking
- D3 Charge on fulfilment vs placement
- D4 Single shop vs branches

**Technical:**
- D5 Launch host: Vercel Pro vs Netlify free
- D6 Image host: Cloudinary vs repository assets
- D7 Normal customer accounts: none vs optional
- D8 Firestore region — confirm before first write
- D9 Push: FCM for both clients vs WhatsApp deep links
- D10 **Resolved:** full admin parity on Android (Phase 4b)
- D11 Serwist integration: Webpack build vs Turbopack adapter
- D12 Guest teaser for member offers: show a locked count ("3 more for regulars"), or hide entirely?

---

## 16. Launch checklist

- [ ] Firestore rules reviewed and covered by tests
- [ ] App Check enforced for web and Android
- [ ] Service account key only in server env vars, never in the client bundle or a `NEXT_PUBLIC_` variable
- [ ] Web API key restricted by HTTP referrer; Android key by package + SHA-1
- [ ] Backup export running; one restore tested
- [ ] Rate limits on login, order creation and settlement
- [ ] SEO metadata, sitemap, local-business structured data
- [ ] Privacy policy and terms pages (Play Store requirement)
- [ ] FSSAI licence number displayed (client to provide)
- [ ] Play Store listing, screenshots, data-safety form
- [ ] PWA installs on Android Chrome and desktop
- [ ] Lighthouse installability + offline audit passed
- [ ] `/sw.js` served with `Cache-Control: no-cache`
- [ ] Update toast tested; no reload during a settlement
- [ ] Logout wipes SW caches and Firestore IndexedDB
- [ ] Admin idle lock and settlement re-auth tested
- [ ] Every screen has loading, empty, error and offline states
- [ ] Accessibility: contrast, labels, screen-reader names, reduced motion
- [ ] Device matrix passed: 6" phone, 10" tablet, desktop Chrome, installed PWA
- [ ] Campaign preview works as guest and as regular
- [ ] Unpublish reverts clients to the default theme
- [ ] Audit log records every admin mutation
- [ ] No secrets or generated files committed
- [ ] Daily usage dashboard for Spark quotas
