# Feature Map — Phase 1

**Product:** Mother India Food Shop
**Platforms:** Next.js **installable PWA** (public + customer + admin) · Flutter Android (customer + admin) · shared Firebase
**Companion:** [Product requirements](./plan.md) · [Phase details](./phases.md) · [Migration draft under review](./plans/firebase-migration/draft.md)

This is the reference for feature IDs, platform coverage, priorities and exclusions. A checkmark identifies a required surface, not proof that the feature works there. Provider names describe the Firebase baseline.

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
| C06 | Login / logout (email + password; demo fallback) | Regular | ✓ | ✓ | P0 | 1 |
| C21 | Create account with email + password; pending until counter approval | Guest | ✓ | ✓ | P1 | 1 |
| C22 | Google sign-in (Firebase OAuth popup) | Guest | ✓ | ✓ | P1 | 1 |
| C07 | First-login password change | Regular | ✓ | ✓ | P0 | 1 |
| C08 | Privilege card status — pending / active, 10% rule, oldest unpaid date | Regular | ✓ | ✓ | P0 | 3 |
| C09 | Outstanding balance | Regular | ✓ | ✓ | P0 | 3 |
| C10 | Statement — charges, discounts, payments, running balance | Regular | ✓ | ✓ | P0 | 3 |
| C11 | Preorder — cart, pickup date/time, note | Regular | ✓ | ✓ | P0 | 3 / 4a |
| C12 | Order history + live status | Regular | ✓ | ✓ | P0 | 3 / 4a |
| C13 | Cancel preorder before confirmation | Regular | ✓ | ✓ | P1 | 3 / 4a |
| C14 | Settlement receipt view | Regular | ✓ | ✓ | P1 | 3 / 4a |
| C15 | Get the app — Play Store link + PWA install | Guest | ✓ | — | P1 | 5 |
| C16 | Profile — view / edit name | Regular | ✓ | ✓ | P1 | 3 |
| C17 | Push notifications — confirmed, ready, settled (post-launch) | Regular | ✓ | ✓ | P2 | — |
| C18 | Reorder / favourites | Regular | ✓ | ✓ | P2 | — |
| C19 | Account deletion request (Play Store requirement); preserve financial history | Regular | ✓ | ✓ | P1 | 6 |
| C20 | Member-only offers — extra festival offers for regulars; locked teaser for guests | Regular | ✓ | ✓ | P1 | 5 |

**Done when (C09–C12):** a regular customer opens the app, sees the same balance as the admin, places a preorder, watches it move to *ready*, and can open a statement that sums exactly to the balance. Balance, statement and order history still open with no network.

## Admin

The PWA and the Flutter app are both **full** admin surfaces. Every admin action works on Android; the mobile layouts are task-shaped, not shrunk desktop tables.

Every customer-facing rule — offer audience, campaign sections, theme, schedule — is set here, not in code.

| ID | Feature | Web | App | Pri | Phase |
|---|---|---|---|---|---|
| A01 | Admin login + route guard | Full | Full | P0 | 1 / 4b |
| A02 | Dashboard — today's orders, outstanding total, pending approvals, recent settlements | Full | Full | P0 | 2 / 4b |
| A03 | Product CRUD | Full | Full | P0 | 2 / 4b |
| A04 | Product image upload — camera / gallery | Full | Full | P0 | 2 / 4b |
| A05 | Category CRUD | Full | Full | P1 | 2 / 4b |
| A06 | Offer CRUD + scheduling | Full | Full | P0 | 2 / 4b |
| A07 | Customer search by name / phone | Full | Full | P0 | 2 / 4b |
| A08 | Create regular customer account | Full | Full | P0 | 2 / 4b |
| A09 | Approve / revoke regular status | Full | Full | P0 | 2 / 4b |
| A10 | Customer ledger view | Full | Full | P0 | 2 / 4b |
| A11 | Order queue — confirm, ready, complete, reject | Full | Full | P0 | 2 / 4b |
| A12 | Settlement — full or partial, 10% on full, record cash/UPI, issue receipt | Full | Full | P0 | 2 / 4b |
| A13 | Manual ledger adjustment with reason | Full | Full | P1 | 2 / 4b |
| A14 | Outstanding / aging report | Full | Full | P1 | 2 / 4b |
| A15 | Sales report — by day, product, category | Full | Full | P2 | 6 |
| A16 | Campaign manager — theme, hero, sections, schedule | Full | Full | P1 | 5 |
| A17 | Shop settings — hours, phone, discount rate, credit cap | Full | Full | P1 | 2 / 4b |
| A18 | Admin user management | Full | Full | P2 | — |
| A19 | Export customers / ledger to CSV | Full | Full | P2 | — |
| A20 | Quick availability toggle (mark sold out) | Full | Full | P1 | 2 / 4b |
| A21 | Admin push — new order, settlement reminder (post-launch) | — | Full | P2 | — |
| A22 | Offer audience targeting — everyone / regular only | Full | Full | P0 | 2 / 4b |
| A23 | Member offers section in a campaign | Full | Full | P1 | 5 |
| A24 | Campaign draft preview as guest / regular | Full | Full | P1 | 5 |
| A25 | Publish / unpublish campaign | Full | Full | P0 | 5 |
| A26 | Audit log — read-only, filter by entity and date | Full | Full | P1 | 2 / 4b |

**Mobile admin rules:** tables become cards; long forms become steppers; campaign sections reorder with up/down, not drag-and-drop; image upload uses camera/gallery plus the signed Cloudinary endpoint; destructive actions require confirmation and re-auth.

**Done when (A12):** admin creates a product with a photo, publishes a festival campaign, then settles a ₹2,000 tab from his phone — re-authenticates, applies 10%, records ₹1,800, and the customer's balance is zero with an immutable row and a shareable receipt.

## Platform / operations

| ID | Feature | Pri | Phase |
|---|---|---|---|
| P01 | Firestore schema + composite indexes | P0 | 0 |
| P02 | Security rules + emulator tests | P0 | 0 |
| P03 | Seed script (categories, products, shop) | P0 | 0 |
| P04 | API skeleton — auth middleware, validation, error format | P0 | 0 |
| P05 | Idempotency for order + settlement creation | P0 | 2 |
| P06 | Nightly backup export + restore script | P0 | 0 |
| P07 | CI — lint, typecheck, rules tests | P1 | 0 |
| P08 | App Check — reCAPTCHA (web), Play Integrity (Android) | P0 | 6 |
| P09 | Error monitoring (Sentry free tier) | P1 | 6 |
| P10 | Analytics (GA4 / Firebase) | P2 | 6 |
| P11 | Spark usage dashboard + alert at 60% of daily caps | P1 | 6 |
| P12 | Rate limiting on order and settlement endpoints | P1 | 6 |
| P13 | PWA manifest, icons, shortcuts | P0 | 1 |
| P14 | Service worker (Serwist) + offline fallback page | P0 | 1 |
| P15 | Install prompt + install tracking | P1 | 1 |
| P16 | Update toast + versioned precache | P0 | 1 |
| P17 | Web push (FCM) + permission flow | P2 | — |
| P18 | Offline banner / connectivity state | P1 | 3 |
| P19 | Cache wipe on logout (SW + Firestore IndexedDB) | P0 | 3 |
| P20 | Admin idle lock + re-auth before settlement | P0 | 4b |
| P21 | Biometric unlock on Android | P1 | 4b |
| P22 | Lighthouse installability + offline audit | P1 | 6 |
| P23 | `/sw.js` headers — `Cache-Control: no-cache` | P0 | 1 |
| P24 | `regular` custom claim on approve/revoke + token refresh | P0 | 2 |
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
- Self-service registration with automatic regular pricing — approval is still required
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

> A guest installs the PWA and browses the menu offline. A regular customer is approved at the counter, preorders in the app, sees the order move to *ready*, and opens a statement that sums to the balance. The admin creates a product with a photo, publishes a festival campaign, and settles a tab from his phone with the 10% discount. Every flow works in both the PWA and the Flutter app.
