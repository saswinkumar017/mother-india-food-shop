# Phase Details — Phase 1 Build

> **Superseded product rules (19 Dec 2026):** Customer privileges — privilege card, credit balance/ledger/statements, settlements, adjustments, member pricing, regular-only offers, approval queues and regular-only campaign sections — have been **removed** from the product. Every active customer has identical access and pays at the counter; notifications and Android FCM push are implemented. References to removed features below are historical Phase 1 milestones only.

Companion to [plan.md](./plan.md) and [feature-map.md](./feature-map.md). Implementation status: [implementation.md](./implementation.md).

**Scope:** These phases define the original Firebase build milestones and product exit demos. Use the demos as acceptance references; unchecked tasks and estimates are not the migration backlog. The [migration draft](./plans/firebase-migration/draft.md) is awaiting owner approval.
Estimates are dev-days for one developer familiar with the stack. Total: **65 days (~13 weeks)**.

**Critical path:** 0 → 1 → 2 → 3 → 4a → 4b → 5 → 6.
With two developers, web (2, 3, 5-web) and mobile (4a, 4b, 5-mobile) can run in parallel after Phase 1.

---

## Phase 0 — Foundation · 4 days

**Goal:** a running skeleton with the data shape, rules, seed data, API auth and a deployable PWA shell.

**Depends on:** nothing.

### Tasks
- [ ] Repo layout: `apps/web`, `apps/mobile`, `firebase/`, `docs/`; pnpm workspace; TypeScript strict.
- [ ] Flutter project with `dev` and `prod` flavors.
- [ ] Firebase project: email/password auth, Firestore in `asia-south1`, indexes.
- [ ] Emulator suite: auth + Firestore.
- [ ] Firestore schema and composite indexes.
- [ ] Security rules + emulator tests — deny writes, own reads, member-offer claim.
- [ ] Seed script: categories, ~20 products, shop content, admin account.
- [ ] API skeleton: `/api/v1/health`, token verification, role guard, Zod validation, error envelope.
- [ ] Admin bootstrap script (Auth user + `users/{uid}.role = admin`).
- [ ] Cloudinary account + signed-upload stub.
- [ ] GitHub Actions: full merge gate (`lint`, `typecheck`, `test`, `build`; `flutter analyze`, `flutter test`; rules tests) + nightly export.
- [ ] Serwist vs Turbopack spike — pick one and document it.
- [ ] `.env.example`; secret handling documented.

### Deliverables
- Seeded emulator.
- Green rules tests.
- `GET /api/v1/health` returning build info.
- Admin login reaching an empty shell.

### Exit demo
Fresh clone → install → emulator → seeded menu visible → admin login works.

---

## Phase 1 — Public site + PWA + auth · 8 days

**Goal:** a guest can install the app and browse the menu offline; a regular customer and an admin can log in.

**Depends on:** Phase 0.

### Tasks
- [ ] Design tokens: colour, type, spacing; responsive shell; bottom nav on mobile.
- [ ] Landing page: hero, about, hours, location, featured products, offers strip, app CTA, footer.
- [ ] Menu: categories, search, product cards, product detail.
- [ ] Offers page: public offers; member-offer teaser (D12).
- [ ] Auth: login, first-login password change, logout, route guards.
- [ ] Admin shell: layout, nav, empty dashboard.
- [ ] PWA manifest: name, icons 192/512 maskable, shortcuts.
- [ ] Service worker via Serwist: precache, runtime caching, `/~offline` fallback.
- [ ] Install prompt + `appinstalled` tracking.
- [ ] Update toast + versioned precache.
- [ ] Offline banner.
- [ ] SEO: metadata, OG, sitemap, local-business JSON-LD.
- [ ] Deploy preview on Vercel.

### Deliverables
- Installable PWA.
- Public menu and offers readable offline.
- Working login for regular and admin.

### Exit demo
Install the PWA on an Android phone, switch to airplane mode, reopen, browse the menu. Log in as a regular and change the password.

---

## Phase 2 — Admin web · 10 days

**Goal:** the full money and content lifecycle works from the admin dashboard.

**Depends on:** Phase 1.

### Tasks
- [ ] Dashboard: today's orders, outstanding total, pending approvals, recent settlements.
- [ ] Products: list, search, create/edit, image upload, availability, archive, sort order.
- [ ] Categories: CRUD, order.
- [ ] Offers: CRUD, **audience**, kind, value, window, products, banner, sort, preview.
- [ ] Customers: search, detail, create account, approve/revoke (custom claim), reset password, ledger view.
- [ ] Orders: queue with filters, detail, transitions, charge on completion, reject reason.
- [ ] Settlement: full + partial, outstanding, re-auth, discount, method, receipt, idempotency.
- [ ] Adjustments: reason required, append-only.
- [ ] Aging report: customers with a balance, oldest first.
- [ ] Settings: shop info, discount rate, credit cap.
- [ ] Audit log: filter by entity and date.
- [ ] Sensitive-action re-auth: settlement, adjustment, revoke, delete, rate change.

### Deliverables
- Full admin web surface.
- Immutable ledger rows with `createdBy` and `createdByDevice`.
- Audit trail for every mutation.

### Exit demo
Create a product → approve a customer → take a preorder → complete it → settle ₹2,000 with 10% → receipt shows ₹1,800 → balance zero → audit lists every step.

---

## Phase 3 — Customer PWA · 7 days

**Goal:** a regular customer can preorder and read their privilege card, online and offline.

**Depends on:** Phase 2.

### Tasks
- [ ] Privilege card: status, balance, discount rate, oldest unpaid date.
- [ ] Statement: paginated ledger, running balance, filters.
- [ ] Preorder: cart, pickup slot, note, server pricing, confirmation, idempotency.
- [ ] Orders: list, detail, live status, cancel before confirmation.
- [ ] Receipt: view and share.
- [ ] Profile: name, password change, logout.
- [ ] Firestore persistent cache + offline banner.
- [ ] Cache wipe on logout (SW + IndexedDB).
- [ ] FCM token registration + permission flow.
- [ ] Member offers visible only to regulars.

### Deliverables
- Customer PWA complete.
- Offline read of balance, statement and orders.
- No offline writes.

### Exit demo
Place a preorder, watch it move to *ready*, open the statement offline, log out and confirm the cache is empty.

---

## Phase 4a — Customer Android · 11 days

**Goal:** the customer experience reaches Play Store parity with the PWA.

**Depends on:** Phase 3.

### Tasks
- [ ] Flutter architecture: `go_router`, Riverpod, Dio, `intl`, theme.
- [ ] Auth: login, first-login change, guards, token refresh.
- [ ] Content: menu, offers, campaign, shop — with offline cache.
- [ ] Cart and preorder.
- [ ] Ledger and statement.
- [ ] Orders and status.
- [ ] Profile.
- [ ] FCM + notification handling.
- [ ] Play Store internal testing track.

### Deliverables
- Android build with every customer flow.
- Internal testing build distributed.

### Exit demo
On a real device: log in, preorder, read the statement offline, receive a *ready* notification.

---

## Phase 4b — Admin Android · 11 days

**Goal:** every admin action available on the web works on a phone and a tablet.

**Depends on:** Phase 4a (app shell, auth, API client).

### Tasks
- [ ] Admin shell: role routing, bottom nav, tablet layout.
- [ ] Dashboard.
- [ ] Products: list, create/edit, camera/gallery image upload, availability, archive, sort.
- [ ] Categories: CRUD.
- [ ] Offers: CRUD, audience, window, products, banner.
- [ ] Customers: search, detail, create, approve/revoke, reset password, ledger.
- [ ] Orders: queue, detail, transitions, reject reason.
- [ ] Settlement: re-auth/biometrics, discount, method, receipt share.
- [ ] Adjustments with reason.
- [ ] Reports: aging + basic sales.
- [ ] Settings.
- [ ] Audit log.
- [ ] CSV export via share sheet.
- [ ] Sensitive-action re-auth + idle lock.

### Deliverables
- Full admin parity on Android.
- Phone and tablet layouts.
- Biometric unlock and re-auth.

### Exit demo
On a phone: create a product with a photo, approve a customer, complete an order, settle the tab, share the receipt. Repeat the risky actions and confirm re-auth fires.

---

## Phase 5 — Campaigns + download · 9 days

**Goal:** the admin can publish a festival campaign and both clients change without a redeploy.

**Depends on:** Phase 2 and Phase 4b.

### Tasks
- [ ] Campaign model + API: draft, publish, unpublish, preview.
- [ ] Web manager: theme picker, hero, sections (add/edit/reorder), schedule.
- [ ] Android manager: same, stepper layout, up/down reorder.
- [ ] Preview as guest and as regular.
- [ ] Rendering: PWA + Flutter theme tokens and section components.
- [ ] `regularOffers` section resolved from the member snapshot.
- [ ] Client-side schedule evaluation + fallback to default theme.
- [ ] Download page: Play Store link, PWA install, QR code.
- [ ] Publish/unpublish audit rows.

### Deliverables
- Campaign lifecycle on both admin surfaces.
- Both clients render the campaign.
- Install page with both paths.

### Exit demo
Publish a Pongal campaign with a member-offers block. Guest sees the public theme and a locked teaser; a regular sees the extra offers. Unpublish and both clients revert.

---

## Phase 6 — Launch · 5 days

**Goal:** production-ready, monitored and recoverable.

**Depends on:** all phases.

### Tasks
- [ ] App Check enforced for web and Android.
- [ ] Rate limits on login, order creation and settlement.
- [ ] Backup export verified; one restore drilled.
- [ ] Lighthouse installability + offline audit.
- [ ] Play Store production listing, screenshots, data-safety form.
- [ ] Privacy policy, terms, account deletion path.
- [ ] FSSAI number and contact details on the site.
- [ ] Error monitoring (Sentry) + Spark usage alerts at 60%.
- [ ] Read-budget sanity test: 200 simulated app launches in a day.
- [ ] Accessibility audit: contrast, labels, screen-reader names, reduced motion.
- [ ] Device matrix: 6" phone, 10" tablet, desktop Chrome, installed PWA.
- [ ] Launch checklist signed.

### Deliverables
- Production deployment.
- Store listing live.
- Monitoring and backup running.

### Exit demo
Install from Play Store and from the browser, place an order, settle it, restore yesterday's backup into staging.

---

## Test coverage required before launch

**Unit**
- Settlement math: zero balance, rounding, partial payment, full close.
- Pricing: offer eligibility, member-only rejection, no double discount.
- Balance derivation from ledger rows.
- Idempotency replay returns the same result.

**Integration**
- Approve → preorder → complete → charge → settle → balance zero.
- Revoke regular → claim removed → member offers inaccessible.
- Campaign publish → snapshot updated; unpublish → default theme.
- Product change → menu snapshot rebuilt.

**Rules**
- Client writes denied on every collection.
- Own-record reads allowed; other users denied.
- `content/offers_regular` denied without the regular claim.
- Public content readable without auth.

**Security**
- API authorization matrix: guest, regular, admin.
- Rate limits on login, order and settlement.
- Service account absent from client bundles.
- Backup restore drilled once before launch.

## What can slip without blocking launch

| Item | Phase | Why it can wait |
|---|---|---|
| Sales report | 6 | Aging + dashboard cover daily needs |
| CSV export | — | Manual copy from the dashboard |
| Favourites / reorder | — | Not part of the privilege card loop |
| Push notifications | Post-launch | In-app status is enough for week one |
| Admin user management | — | One admin at launch |

## Fixed points — do not compress

- Ledger append-only and integer paise.
- Server-side pricing and role checks.
- Idempotency on order and settlement.
- Re-auth before money actions.
- Loading, empty, error and offline states on every screen.
- Backup restore drill.
- Rules tests.
