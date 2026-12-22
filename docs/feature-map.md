# Feature Map — Phase 1

**Product:** Mother India Food Shop
**Platforms:** Next.js **installable PWA** (public + customer + admin) · Flutter Android (customer + admin) · shared Firebase
**Companion:** [Product requirements](./plan.md) · [Phase details](./phases.md) · [Migration draft under review](./plans/firebase-migration/draft.md)

This is the reference for feature IDs, platform coverage, priorities and exclusions. A checkmark identifies a required surface, not proof that the feature works there. Provider names describe the Firebase baseline.

> **Current product update (19 Dec 2026):** Customer privileges have been removed. Every signed-in customer has identical access: one menu price, every active offer and campaign section, preorders paid at the counter, order history and notifications. Privilege cards, credit balances, statements, ledgers, settlements, adjustments, member pricing, regular-only offers and account approval queues are **removed**. New sign-ups start as active customers; admins can deactivate or reactivate an account. The notification center and Android FCM push are implemented. Rows below retain their original Phase 1 IDs; items marked **Removed** are superseded.

> **Web = PWA.** Every web feature below is available in the browser *and* in the installed app on Android/desktop.

## Priority

| Code | Meaning |
|---|---|
| **P0** | Launch blocker |
| **P1** | Should ship with launch; may slip one week |
| **P2** | Post-launch; Phase 6 work only if time allows |

## Customer-facing

| ID | Feature | Actor | Web | App | Pri | Phase |
|---|---|---|---|---|---|---|
| C01 | Landing page — hero, about, hours, location, contact | Guest | ✓ | — | P0 | 1 |
| C02 | Menu browse by category + search | Guest | ✓ | ✓ | P0 | 1 |
| C03 | Product detail — photo, price, description | Guest | ✓ | ✓ | P0 | 1 |
| C04 | Offers list | Guest | ✓ | ✓ | P0 | 1 |
| C05 | Festival campaign — theme, hero, featured sections | Guest | ✓ | ✓ | P1 | 5 |
| C06 | Login / logout (email + password; demo fallback) | Customer | ✓ | ✓ | P0 | 1 |
| C21 | Create account with email + password; active immediately | Guest | ✓ | ✓ | P1 | 1 |
| C22 | Google sign-in (Firebase OAuth popup) | Guest | ✓ | ✓ | P1 | 1 |
| C07 | First-login password change | Customer | ✓ | ✓ | P0 | 1 |
| C08 | Privilege card status | — | **Removed** | **Removed** | — | — |
| C09 | Outstanding balance | — | **Removed** | **Removed** | — | — |
| C10 | Statement / running balance | — | **Removed** | **Removed** | — | — |
| C11 | Preorder — cart, pickup date/time, note; pay at the counter | Customer | ✓ | ✓ | P0 | 3 / 4a |
| C12 | Order history + live status | Customer | ✓ | ✓ | P0 | 3 / 4a |
| C13 | Cancel preorder before confirmation | Customer | ✓ | ✓ | P1 | 3 / 4a |
| C14 | Settlement receipt view | — | **Removed** | **Removed** | — | — |
| C15 | Get the app — Play Store link + PWA install | Guest | ✓ | — | P1 | 5 |
| C16 | Profile — view / edit name | Customer | ✓ | ✓ | P1 | 3 |
| C17 | Notification center + Android push (FCM) — announcements, offers, festivals | Customer | ✓ | ✓ | P1 | 5 |
| C18 | Reorder / favourites | Customer | ✓ | ✓ | P2 | — |
| C19 | Account deletion request (Play Store requirement); preserve order history | Customer | ✓ | ✓ | P1 | 6 |
| C20 | Member-only offers | — | **Removed** | **Removed** | — | — |

**Done when (C09–C12, current):** any customer opens the app, sees the same menu, prices and orders, places a preorder, watches it move to *ready*, and can view order history offline. There is no balance or statement.

## Admin

The PWA and the Flutter app are both **full** admin surfaces. Every admin action works on Android; the mobile layouts are task-shaped, not shrunk desktop tables.

Every customer-facing rule — offer window, campaign sections, theme, schedule and notification — is set here, not in code. Every customer sees the same active offers and campaigns.

| ID | Feature | Web | App | Pri | Phase |
|---|---|---|---|---|---|
| A01 | Admin login + route guard | Full | Full | P0 | 1 / 4b |
| A02 | Dashboard — today's orders and revenue, active customers | Full | Full | P0 | 2 / 4b |
| A03 | Product CRUD | Full | Full | P0 | 2 / 4b |
| A04 | Product image upload — camera / gallery | Full | Full | P0 | 2 / 4b |
| A05 | Category CRUD | Full | Full | P1 | 2 / 4b |
| A06 | Offer CRUD + scheduling | Full | Full | P0 | 2 / 4b |
| A07 | Customer search by name / phone | Full | Full | P0 | 2 / 4b |
| A08 | Create customer account | Full | Full | P0 | 2 / 4b |
| A09 | Deactivate / reactivate customer account | Full | Full | P0 | 2 / 4b |
| A10 | Customer ledger view | — | **Removed** | — | — |
| A11 | Order queue — confirm, ready, complete, reject | Full | Full | P0 | 2 / 4b |
| A12 | Settlement — full or partial, discount, cash/UPI, receipt | — | **Removed** | — | — |
| A13 | Manual ledger adjustment with reason | — | **Removed** | — | — |
| A14 | Outstanding / aging report | — | **Removed** | — | — |
| A15 | Sales report — by day, product, category | Full | Full | P2 | 6 |
| A16 | Campaign manager — theme, hero, sections, schedule | Full | Full | P1 | 5 |
| A17 | Shop settings — hours, phone, address, map link, app link, theme | Full | Full | P1 | 2 / 4b |
| A18 | Admin user management | Full | Full | P2 | — |
| A19 | Export customers to CSV | Full | Full | P2 | — |
| A20 | Quick availability toggle (mark sold out) | Full | Full | P1 | 2 / 4b |
| A21 | Notification center — send in-app alert + FCM push to all active customers or one customer, delivery outcomes | Full | Full | P1 | 5 |
| A22 | Offer audience targeting | — | **Removed** | — | — |
| A23 | Member offers section in a campaign | — | **Removed** | — | — |
| A24 | Campaign preview as guest / regular | — | **Removed** | — | — |
| A25 | Publish / unpublish campaign | Full | Full | P0 | 5 |
| A26 | Audit log — read-only, filter by entity and date | Full | Full | P1 | 2 / 4b |

**Mobile admin rules:** tables become cards; long forms become steppers; campaign sections reorder with up/down, not drag-and-drop; image upload uses camera/gallery plus the signed Cloudinary endpoint; destructive actions require confirmation and re-auth.

**Done when (A12, current):** admin creates a product with a photo, publishes a festival campaign, sends a notification to all active customers or one chosen customer, and sees per-device delivery outcomes. Every customer sees the same offer and campaign sections.

## Platform / operations

| ID | Feature | Pri | Phase |
|---|---|---|---|
| P01 | Firestore schema + composite indexes | P0 | 0 |
| P02 | Security rules + emulator tests | P0 | 0 |
| P03 | Seed script (categories, products, shop) | P0 | 0 |
| P04 | API skeleton — auth middleware, validation, error format | P0 | 0 |
| P05 | Idempotency for order creation | P0 | 2 |
| P06 | Nightly backup export + restore script | P0 | 0 |
| P07 | CI — lint, typecheck, rules tests | P1 | 0 |
| P08 | App Check — reCAPTCHA (web), Play Integrity (Android) | P0 | 6 |
| P09 | Error monitoring (Sentry free tier) | P1 | 6 |
| P10 | Analytics (GA4 / Firebase) | P2 | 6 |
| P11 | Spark usage dashboard + alert at 60% of daily caps | P1 | 6 |
| P12 | Rate limiting on login, order and notification endpoints | P1 | 6 |
| P13 | PWA manifest, icons, shortcuts | P0 | 1 |
| P14 | Service worker (Serwist) + offline fallback page | P0 | 1 |
| P15 | Install prompt + install tracking | P1 | 1 |
| P16 | Update toast + versioned precache | P0 | 1 |
| P17 | Web push (FCM) + permission flow | P2 | — |
| P18 | Offline banner / connectivity state | P1 | 3 |
| P19 | Cache wipe on logout (SW + Firestore IndexedDB) | P0 | 3 |
| P20 | Admin idle lock + re-auth before sensitive actions | P0 | 4b |
| P21 | Biometric unlock on Android | P1 | 4b |
| P22 | Lighthouse installability + offline audit | P1 | 6 |
| P23 | `/sw.js` headers — `Cache-Control: no-cache` | P0 | 1 |
| P24 | Active customer role check from authoritative record | P0 | 2 |
| P25 | Audit writer on every admin mutation | P1 | 2 |

## Out of scope — Phase 1

- Online payments or any payment gateway
- iOS build (PWA push on iOS is also out)
- Delivery, rider tracking, live location
- Inventory counts, stock deduction, low-stock alerts
- Multiple branches or multiple shops
- Loyalty points, wallet, referrals
- Product reviews or ratings
- Chat or support tickets
- Coupon codes beyond the offers module
- Approval workflows, membership tiers, member pricing or member-only offers — all active customers are equal
- Offline writes or background sync of orders
- A general-purpose page builder for campaigns

## Definition of done — every feature

- Works on every surface marked in this map.
- Has loading, empty, error and offline states.
- Money paths are server-authoritative and idempotent.
- Admin mutations write an audit row in the same transaction.
- Rules and unit tests cover the new behaviour.
- Accessible: contrast, labels, screen-reader names, 44px targets, reduced motion.

## Phase 1 definition of done

> A guest installs the PWA and browses the menu offline. A customer signs up (active immediately), preorders in the app at the public price, sees the order move to *ready*, and collects and pays at the counter. The admin creates a product with a photo, publishes a festival campaign and sends a push notification to active customers. Every flow works in both the PWA and the Flutter app.
