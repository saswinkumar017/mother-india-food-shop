# Mobile admin — Customers and Campaigns QA (2026-12-10)

Scope: Flutter admin console `More → Customers` and `More → Campaigns`, plus the
Dashboard "Pending approvals" shortcut into Customers. Device: Redmi 13 5G,
Android 16, 1080 × 2460, density 440, font scale 0.9 (and a 1.3 stress pass).
Release APK 0.1.0 rebuilt today; the installed build contains the changes in
this working tree. API: `https://mother-india-api-dev.robertgill1604.workers.dev/api/v1`.
Data is the development D1; no production data or platform configuration was
touched. All changes remain uncommitted.

Reference: `docs/feature-map.md` A07–A10, A16, A24–A25 and the mobile admin
rules; web `customers-panel.tsx` / `campaigns-panel.tsx`; API
`apps/api/src/routes.ts`.

## Defects observed before editing

| ID | Area | Sev | Type | Status | Expected | Actual (evidence) |
| --- | --- | --- | --- | --- | --- | --- |
| C-00 | Customers list | P0 | Layout / broken affordance | Fixed | Name, phone, balance and a compact action fit on one readable card. | The theme's `minimumSize: Size.fromHeight(54)` gives every button infinite minimum width. The `ListTile.trailing` button expanded to 916 px, the title collapsed to one character and wrapped vertically; the Revoke button overlayed the row. `.qa-temp/admin-before-customers.png` |
| C-01 | Customers list | P0 | Safety / authz-adjacent | Fixed (UI guard) | Admin rows cannot be approved/revoked from the customer tool. | The owner row (ADMIN) showed a normal "Revoke" button. `POST /admin/customers/:uid/revoke` always writes `role='regular'`, so one tap + confirm could demote the signed-in owner. |
| C-02 | Customers list | P1 | Destructive-action clarity | Fixed | Revoke explains what is lost and looks destructive. | Generic dialog: "This writes an audit row. Continue?"; neutral outline button. |
| C-03 | Customers list | P1 | Missing feature (A07) | Fixed | Search by name or phone. | No search field. Web has `Search name or phone`. |
| C-04 | Customers list | P1 | Missing feature (A10) | Fixed | Tapping a row opens the customer ledger and orders from `/admin/customers/:uid`. | Row tap did nothing. The More tile promises "review balances". |
| C-05 | Customers list | P1 | Missing feature (A08) | Fixed | "New regular" creates a counter account (pending until approved). | No create affordance. Web posts `{name, phone}`. |
| C-06 | Customers list | P2 | Clarity | Fixed | Role is visible: admin / regular / pending. | No role badge; admins indistinguishable from regulars. |
| C-07 | Customers list | P2 | Read failure vs empty | Unchanged | Failed read shows an explicit unavailable state with retry. | Existing state kept; not re-triggered on device (ADB is Wi-Fi only). |
| M-00 | Campaigns list | P0 | Layout / broken affordance | Fixed | Campaign name, schedule and action fit on a readable card. | Same infinite-width button bug: trailing Publish button 916 px, name wrapped one letter per line, card ~1,700 px tall. `.qa-temp/admin-before-campaigns.png` |
| M-01 | Campaigns / publish | P0 | Safety / silent side effect | Fixed | A publish confirmation names the live campaign that will be replaced. | Server unpublishes every other published campaign on publish; app showed only the generic audit-row dialog. |
| M-02 | Campaigns | P1 | Missing feature (A16) | Fixed | Create, edit and schedule a campaign. | List + publish/unpublish only. |
| M-03 | Campaigns | P1 | Missing feature (A24) | Fixed | Preview a draft as guest and as regular. | No preview; only `status · version`. |
| M-04 | Campaigns | P1 | Clarity | Fixed | Show live/draft state, schedule, section count and dates. | Subtitle was raw `published · version 2`. |
| M-05 | Campaigns | P2 | Empty state | Fixed (source) | Empty list explains how to start and offers a create action. | "No campaigns yet." was a dead end. |
| M-06 | Campaigns | P2 | Publish copy | Fixed | Unpublish explains that every customer returns to the default theme. | Generic audit-row copy. |
| M-07 | Campaigns | P2 | Audience preview copy | Fixed | Guest preview with only member sections explains why the list is empty. | First post-fix build said "No sections yet" while also reporting a hidden member section. Copy now: "No public sections. Every section in this campaign is for members only." |

## Fix log

Status values: **Fixed + device-verified**, **Fixed (source only)**, **Open**,
**Won't fix (proposal recorded)**.

| ID | Status | Change / evidence |
| --- | --- | --- |
| C-00 | Fixed + device-verified | Customers rebuilt as padded cards with a two-line text column and compact action buttons (`minimumSize: Size(0, 44)`, explicit 48-high slot). After screenshot `.qa-temp/admin-after-customers.png`; text is readable, no vertical wrapping. |
| C-01 | Fixed + device-verified | `customerRoleOf` treats `role=admin` as admin regardless of `isActive`; admin rows show a maroon ADMIN chip and no status action, own row is marked "You". Detail sheet shows "Admin accounts are managed in the admin console and cannot be approved or revoked here." Verified on `robertgill1604@gmail.com`. |
| C-02 | Fixed + device-verified | Revoke dialog now says member prices and regulars-only offers disappear immediately, the balance stays on the books, and the confirm button is destructive brand fill. Verified by opening and cancelling. |
| C-03 | Fixed + device-verified | Search field matches case-insensitive name and phone, including digits only; clear control and no-match card with its own clear action. The header keeps the total and waiting counts. Typed `saswin`, then `zzzz`, then cleared. |
| C-04 | Fixed + device-verified | Row opens a 90 %-height sheet with balance, joined/oldest-unpaid dates, statement entries and preorders with loading / error / retry. Verified on `saswinkumar17@gmail.com` (1 confirmed order, ₹40.00) and on a new empty account. |
| C-05 | Fixed + device-verified | "New regular" sheet posts `{name, phone}` only. Server defaults to `role=regular, isActive=false`; the sheet states it starts pending. Created `QA Mobile Test` / `9000012345`, which appeared first as PENDING, then approved, revoked and re-approved on device. |
| C-06 | Fixed + device-verified | ADMIN / REGULAR / PENDING chips; pending rows sort first, then admins, then regulars; header counts waiting accounts. |
| C-07 | Fixed (source only) | Existing `Customers unavailable` + "Try again" state retained; same for the detail sheet. Cannot cut the API without losing the Wi-Fi ADB connection. |
| M-00 | Fixed + device-verified | Campaign card rebuilt as a column: name (2 lines), LIVE/DRAFT chip, schedule, section count, updated date, version and compact Edit / Publish / Unpublish actions. After screenshot `.qa-temp/admin-after-campaigns.png`. |
| M-01 | Fixed + device-verified | Publish dialog names the replaced campaign and uses "Publish and replace" as the destructive confirm. Opening Publish on "Morning bakery" showed: `"Festival of sweets" stops being live immediately…`; cancelled. |
| M-02 | Fixed + device-verified | Three-step editor: basics + schedule (name, auto slug, date pickers), hero (headline, subtitle, CTA label/link, image path), theme presets + section add/reorder/remove. Created, edited and saved the synthetic draft `QA Winter Test`; server stored 1 section, Counter green theme, v1. |
| M-03 | Fixed + device-verified | Detail sheet previews guest vs regular. Member view of "Festival of sweets" showed 5 sections including MEMBERS; guest view showed 4 with "1 member-only section hidden from guests." Synthetic member-only draft showed 0 public sections and the corrected copy. |
| M-04 | Fixed + device-verified | LIVE/DRAFT chips, schedule window, section count, updated date, version, published timestamp. |
| M-05 | Fixed (source only) | Empty state offers "Create the first campaign" and explains draft → preview → publish. Not reachable with the seeded campaigns; no data was deleted to force it. |
| M-06 | Fixed + device-verified | Unpublish dialog: "Every customer returns to the default shop theme immediately." Opened on "Festival of sweets" on the final build and cancelled; the live campaign was not unpublished. |
| M-07 | Fixed + device-verified | Audience-aware empty copy in the preview sheet; verified on the final installed build. |

## Additional fix — admin order cancellation

While re-walking the order list for QA-16, the admin **Cancel** action on a
preorder was found to fire immediately: no dialog, no undo, although the
mobile-admin rules require confirmation for destructive actions. Fixed in the
same file: `cancelOrder` names the customer, says the preorder is marked
cancelled and not charged, offers **Keep order**, and makes **Cancel order** a
destructive brand fill.

Device-verified on the final build with a synthetic preorder placed from the
owner's customer view (`#03BDF787179A`): opening Cancel showed the dialog;
**Keep order** left it PLACED; **Cancel order** moved it to CANCELLED with the
"Order marked cancelled." snackbar. The earlier synthetic order was already
cancelled; the real `saswinkumar17@gmail.com` confirmed order was not touched.

## Device walk (post-fix)

Installed with `adb install -r` (data and admin session preserved). Walk order:

1. Dashboard → More → Customers. Header `4 accounts · 1 waiting` after the
   synthetic create; cards readable; PENDING first; ADMIN has no action.
2. Search `saswin` → one row; clear; `zzzz` → no-match card with clear action.
3. Owner detail → ADMIN guard note, statement 0, preorders 0, no status action.
4. Regular detail → 1 statement header, 1 confirmed preorder ₹40.00.
5. Revoke dialog → destructive copy; cancelled.
6. New regular → `QA Mobile Test` / `9000012345` → PENDING; approve → REGULAR;
   detail; revoke → PENDING; approve again → REGULAR.
7. Back → More → Campaigns. `3 campaigns · 1 live`; cards readable; schedule
   and section counts shown; QA draft sorted above the older draft.
8. Live campaign detail → Regular 5 sections; Guest 4 + hidden note.
9. Publish "Morning bakery" → warning names "Festival of sweets"; cancelled.
10. New campaign → `QA Winter Test` → auto slug `qa-winter-test` → Hero
    `QA winter headline` → Counter green → add text block, add member offers,
    move member offers up, remove text block → Create draft. Card appeared as
    DRAFT, 1 section, v1.
11. Edit the draft → prefilled → Back/Continue → Save changes → list refreshed.
12. Draft detail → Guest 0 shown, hidden-member note, corrected empty copy.
13. Dashboard → "Pending approvals" card → Customers page opens with fresh data.
14. Font scale 1.3: both lists re-walked; no overflow, actions remain tappable.
    Font restored to 0.9 afterwards.

Evidence screenshots (local only, removed before handoff): `admin-after-customers.png`,
`admin-after-customer-admin-guard.png`, `admin-after-customer-detail.png`,
`admin-after-campaigns.png`, `admin-after-campaign-preview-guest.png`,
`admin-after-customers-font130.png`, `admin-after-campaigns-font130.png`.

Synthetic data left in the development D1 for the next walk: customer
`QA Mobile Test` (regular, +91 9000012345), draft campaign `QA Winter Test`,
and two cancelled preorders placed from the owner's customer view
(`#87D8BA8229CA`, `#03BDF787179A`). The pre-existing pending account
`labelmate21` and both seeded campaigns were not approved, published,
unpublished or deleted. `QA Winter Test` can be deleted through the admin API
(a published campaign cannot be deleted).

## Independent review

The planned verifier subagent could not run: the provider returned a free-usage
limit error before producing findings. The fixes therefore have main-agent
device evidence and unit tests, but no independent adversarial review yet.
Re-run the verifier when a provider is available.

## Remaining / untested

| Item | Why | Next step |
| --- | --- | --- |
| Failed read / retry on both lists and the detail sheet | Cutting the API drops the Wi-Fi ADB session; no second device was available. | Walk with USB ADB or the API stopped. |
| Empty customer/campaign lists | No empty shop to test against; deleting seeded rows is out of scope. | Use a disposable D1 branch or a stubbed API. |
| Actual publish of the synthetic draft and unpublish of the live campaign | Publishing would replace the real "Festival of sweets" storefront; not authorized. | Publish a throwaway campaign in a disposable environment. |
| TalkBack / semantics | TalkBack is unavailable on this device. | Accessibility pass with TalkBack enabled. |
| Server-side admin demotion guard | Endpoint still writes `role='regular'` for any target; UI hides the action only. | See P-01 below. |
| Fresh re-auth for revoke | P20 is a server concern; the client cannot prove freshness. | See P-02 below. |

## API proposals (not changed)

| # | Proposal | Why |
| --- | --- | --- |
| P-01 | Reject `approve`/`revoke` for `role='admin'` targets, or accept an explicit target role. | The endpoint currently always writes `role='regular'`; a UI guard is not authorization. |
| P-02 | Require fresh re-auth for customer revoke (feature map P20). | Revoke is sensitive; the client cannot prove freshness, so this needs a server rule. |
| P-03 | Include the publisher's display name in campaign JSON. | `publishedBy` is a raw UID; the app can only show the date. |
| P-04 | Make `POST /admin/customers` create an active identity-linked account or document the pending semantics. | Web and mobile post name/phone, creating a pending row with no sign-in identity. |
| P-05 | Consider a draft-only delete or archive endpoint surfaced in mobile. | The mobile editor can create drafts but cannot remove a mistaken one; the generic API supports delete only while unpublished, but no mobile UI calls it. |

## Verification commands

- `flutter analyze` — no issues.
- `flutter test` — 41 tests pass, including `test/admin_helpers_test.dart`
  (date/schedule text, slug generation, name/phone search, role classification,
  audience filtering) and `test/pickup_slots_test.dart` (past-slot filtering).
- `flutter build apk --release` — 62.9 MB, installed with `adb install -r`.
