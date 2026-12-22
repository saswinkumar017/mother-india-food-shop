# Mother India Food Shop — Development Catalog & Investment Summary

**Prepared for:** Mother India Food Shop, Woraiyur, Tiruchirappalli
**Document:** MIFS-DEV-2026-12 · v1.0
**Date:** 17 December 2026
**Prepared by:** [Your Name / Studio] · [Phone] · [Email]

---

## At a glance

| | |
|---|---|
| **Total development investment** | **₹2,85,000** (one-time) |
| **Platforms** | Website (installable PWA), Android app, Admin console, Cloud backend |
| **Languages** | English and Tamil |
| **Current status** | Build complete; production website live; Android v0.1.0 signed release |
| **Warranty** | 30 days post-handover bug fixes included |
| **Optional maintenance** | ₹5,000 / month or ₹50,000 / year |

---

## What has been built

A complete digital platform for the shop: a public website and installable web app, a
customer privilege-card and preorder system, a full admin console on web and Android,
and a secure cloud backend that enforces the shop's pricing and settlement rules.

### 1. Discovery, architecture & planning — ₹15,000

- Requirement mapping across customer, counter staff and owner roles
- Data model for catalogue, pricing, offers, orders, ledger, settlements, campaigns and audit
- Security model: server-authoritative pricing, role-based access, idempotent money operations
- Delivery roadmap and QA plan

### 2. Brand & interface design — ₹25,000

- Approved reference landing design implemented faithfully (hero, sections, footer)
- Bilingual English / Tamil interface with maroon–marigold–cream brand system
- Reusable components, typography, icons and product image treatment
- Responsive layouts for mobile, tablet and desktop

### 3. Public website & installable PWA — ₹35,000

- Landing page, menu with search and category filters, product detail pages
- Offers page (public and member-only), visit page with map / call / WhatsApp, get-the-app page
- Installable PWA with offline fallback, install prompt, update prompt and offline banner
- SEO metadata and social previews

### 4. Customer account & privilege card — ₹32,000

- Email/password and Google sign-in; account approval workflow
- Privilege card: outstanding balance, 10% full-settlement discount rule, oldest unpaid date, status
- Statement / ledger with running balance; order history and receipts
- Preorder: cart, pickup date/time slot, note, cancel before confirmation
- Profile management

### 5. Admin console (web) — ₹40,000

- Dashboard: today's orders, outstanding total, pending approvals, recent settlements
- Order queue: confirm, ready, complete, reject
- Settlement: full or partial, 10% discount on full settlement, cash/UPI record, receipt, re-authentication
- Products and categories: add / edit / remove, photos, availability toggle
- Offers: create / edit, schedule, audience targeting (everyone / regulars)
- Customers: search, create, approve / revoke regular status, ledger, manual adjustments
- Campaign manager: theme, hero, sections, schedule, preview, publish / unpublish
- Shop settings and audit log

### 6. Android app (Flutter) — ₹55,000

- Customer app: home, menu, privilege card, orders, profile, preorder, offers, visit
- Admin app: dashboard, orders, settlements, catalogue, offers, customers, campaigns, audit, settings
- Offline-friendly catalogue with bundled product photos; secure session handling
- Signed release APK, versioning, update path and Android back handling
- Same bilingual brand experience

### 7. Backend API, database & security — ₹38,000

- Cloudflare Worker API with D1 database and Supabase authentication
- Server-computed prices and discounts (clients never send amounts)
- Integer-paise money math, idempotency keys, rate limits and input validation
- Role-based authorization, admin route guards and audit trail
- Image upload signing, content snapshots and backups

### 8. Campaign & live theming engine — ₹12,000

- Admin-defined festival campaigns: colours, hero, featured sections, schedule
- Guest and member-only sections; preview before publishing
- Live delivery to website and Android app with safe fallback when a campaign ends

### 9. QA, testing & release validation — ₹18,000

- Automated unit and API tests for pricing, ledger, settlement and permissions
- Device testing on Android; responsive testing across phone, tablet and desktop
- Accessibility checks, error / empty / offline states
- Release verification and signed APK checks

### 10. Deployment, DevOps & documentation — ₹15,000

- Production deployment: Vercel website, Cloudflare API, Supabase auth, GitHub releases
- CI/CD: automated builds, signed APK release workflow, nightly database backup
- Custom domain, authentication redirects and production environment setup
- Handover documentation and owner walkthrough

---

## Investment summary

| # | Module | Investment (₹) |
|---|---|---:|
| 1 | Discovery, architecture & planning | 15,000 |
| 2 | Brand & interface design | 25,000 |
| 3 | Public website & installable PWA | 35,000 |
| 4 | Customer account & privilege card | 32,000 |
| 5 | Admin console (web) | 40,000 |
| 6 | Android app (Flutter) | 55,000 |
| 7 | Backend API, database & security | 38,000 |
| 8 | Campaign & live theming engine | 12,000 |
| 9 | QA, testing & release validation | 18,000 |
| 10 | Deployment, DevOps & documentation | 15,000 |
| | **Total** | **2,85,000** |

All amounts in Indian Rupees (₹), exclusive of applicable GST.

---

## Payment schedule

| Milestone | Share | Amount (₹) |
|---|---:|---:|
| On approval / work order | 40% | 1,14,000 |
| On demo & UAT sign-off | 30% | 85,500 |
| On final delivery & handover | 30% | 85,500 |
| **Total** | **100%** | **2,85,000** |

**Payment details:** UPI `[UPI ID]` · Bank `[Account name / number / IFSC]`

---

## Optional add-ons (Phase 2)

| Add-on | Investment (₹) |
|---|---:|
| Online payments (UPI / Razorpay) with auto-reconciliation | 25,000 |
| Push notifications (order confirmed, ready, settled; offer alerts) | 18,000 |
| iOS app build & App Store publishing | 45,000 |
| Play Store publishing & store assets | 8,000 |
| Home delivery, rider assignment & tracking | 35,000 |
| Loyalty points, wallet & referrals | 20,000 |
| Multi-branch support | 30,000 |
| Advanced sales reports & CSV exports | 12,000 |

---

## Maintenance & support

- **Included:** 30 days of post-handover bug fixes at no cost.
- **Annual maintenance (optional):** ₹5,000 / month or ₹50,000 / year — hosting and database monitoring, backups, security and dependency updates, minor content changes, bug fixes and priority support.
- **Third-party services at actuals:** domain, hosting, Cloudflare, Supabase, Cloudinary and Google Play registration. Free tiers may cover launch usage.

## Included

- Source code and project account ownership transferred on full payment
- Production deployment and handover documentation
- One owner walkthrough / training session
- 30-day bug-fix warranty

## Not included

- New photography, copywriting or creative beyond the delivered assets
- Third-party subscription fees and applicable taxes
- Features listed as add-ons or outside Phase 1 (delivery, inventory, loyalty, reviews, chat)

## Terms

1. All amounts are in Indian Rupees, exclusive of GST if applicable.
2. This catalog is valid for 15 days from the date of issue.
3. Milestones are invoiced as listed; work continues against the agreed schedule.
4. Ownership of source code and deployment accounts transfers on full payment.
5. Third-party services are billed at actuals or held in the client's own accounts.

---

**Approved by (Client):** ______________________  **Date:** ____________

**Issued by (Developer):** ______________________  **Date:** ____________
