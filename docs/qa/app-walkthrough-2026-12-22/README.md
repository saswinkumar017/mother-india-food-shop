# Mother India Food Shop — Full App Walkthrough & Page Evaluation

**Date:** 22 December 2026  
**Device:** Redmi 2406ERN9CI (`9db68d65`), Android 16, 1080×2460 — physical device, debug APK  
**Scope:** Admin console + customer view, read-only inspection of every reachable page  
**Report folder:** `docs/qa/app-walkthrough-2026-12-22/`  
**Screenshots:** [`screenshots/`](screenshots/) (38 PNGs) · **UI hierarchy dumps:** [`ui-dumps/`](ui-dumps/)

---

## 1. Method & guardrails

- Walked the Redmi phone only, using the installed latest debug APK signed in as **Robert** (`robertgill1604@gmail.com`, `ADMIN CONSOLE / OWNER`).
- The app opened on the branded landing page and sign-in page first; signed in with **Continue with Google** using the existing Robert account. No new account was created.
- Captured a screenshot and Android UI hierarchy dump for every reachable page/state.
- **No writes were made to shop data:** no order was placed, no message sent, no notification sent, no setting/offer/campaign/product saved or published, no customer deactivated, no UPI/payment action.
- One temporary basket line (Sweet Bread 320 g) was added only to inspect the filled preorder/pickup states, then removed. Basket was verified empty before finishing.
- **Unreachable in the current data state:** order list/detail screens (0 orders exist), the customer campaign page (no live campaign — only a draft), and phone push permission/FCM delivery.

### Screenshot naming

All screenshots are under [`screenshots/`](screenshots/) with numeric ordering:

- `01`–`03`: landing, admin dashboard, auth
- `04`–`24`: admin console pages and states
- `25`–`38`: customer view pages and preorder states

Every page section below links directly to its screenshot(s).

---

## 2. Scorecard — every page at a glance

Scores are 1–5: **Importance** = how critical the page is to running the shop or completing a customer task; **UI/UX** = visual clarity, polish, hierarchy; **Low friction** = few steps, obvious actions, quick recovery; **Non-tech** = plain language and easy navigation for a non-technical shop owner/customer.

| # | Page | Screenshot | Importance | UI/UX | Low friction | Non-tech |
|---|------|------------|:---------:|:-----:|:------------:|:--------:|
| 1 | Landing / Enter Shop | [01](screenshots/01-landing.png) | 4 | 5 | 4 | 5 |
| 2 | Admin Dashboard | [02](screenshots/02-admin-dashboard.png) | 5 | 4 | 4 | 3 |
| 3 | Auth (Sign in / Create account) | [03](screenshots/03-auth.png) | 5 | 4 | 4 | 4 |
| 4 | Admin Orders | [04](screenshots/04-admin-orders.png) | 5 | 4 | 4 | 4 |
| 5 | Admin Catalogue | [05](screenshots/05-admin-catalogue.png) | 5 | 3 | 3 | 3 |
| 6 | Edit Product | [06](screenshots/06-admin-product-editor.png) | 5 | 3 | 3 | 2 |
| 7 | Admin More (tools hub) | [07](screenshots/07-admin-more.png), [24](screenshots/24-admin-more-bottom.png) | 5 | 4 | 4 | 4 |
| 8 | Admin Offers | [08](screenshots/08-admin-offers.png) | 5 | 4 | 4 | 4 |
| 9 | Edit Offer | [09](screenshots/09-admin-offer-editor.png) | 5 | 4 | 4 | 2 |
| 10 | Admin Customers | [10](screenshots/10-admin-customers.png) | 5 | 4 | 4 | 4 |
| 11 | Customer Detail | [11](screenshots/11-admin-customer-detail.png) | 4 | 4 | 4 | 3 |
| 12 | New Customer Account | [12](screenshots/12-admin-new-customer.png) | 4 | 4 | 4 | 3 |
| 13 | Customer Messages (inbox) | [13](screenshots/13-admin-messages.png) | 4 | 4 | 4 | 4 |
| 14 | Admin Chat Thread | [14](screenshots/14-admin-chat-thread.png) | 4 | 4 | 4 | 4 |
| 15 | Admin Notifications (compose) | [15](screenshots/15-admin-notifications.png) | 5 | 3 | 2 | 2 |
| 16 | Sent Notifications list | [16](screenshots/16-admin-notifications-sent.png) | 4 | 4 | 3 | 3 |
| 17 | Admin Campaigns | [17](screenshots/17-admin-campaigns.png) | 4 | 4 | 4 | 3 |
| 18 | Campaign Editor (top) | [18](screenshots/18-admin-campaign-editor.png) | 5 | 3 | 2 | 1 |
| 19 | Campaign Editor (photos & colours) | [19](screenshots/19-admin-campaign-editor-2.png) | 5 | 3 | 2 | 1 |
| 20 | Campaign Editor (colours & sections) | [20](screenshots/20-admin-campaign-editor-3.png) | 5 | 3 | 2 | 1 |
| 21 | Campaign Section Editor | [21](screenshots/21-admin-campaign-section-editor.png) | 4 | 4 | 4 | 3 |
| 22 | Audit Trail | [22](screenshots/22-admin-audit.png) | 4 | 3 | 3 | 1 |
| 23 | Shop Settings | [23](screenshots/23-admin-shop-settings.png) | 5 | 4 | 5 | 4 |
| 24 | Customer Home (top) | [25](screenshots/25-customer-home.png) | 5 | 5 | 5 | 5 |
| 25 | Customer Home (bottom) | [26](screenshots/26-customer-home-bottom.png) | 4 | 5 | 5 | 5 |
| 26 | Customer Menu | [27](screenshots/27-customer-menu.png) | 5 | 4 | 5 | 5 |
| 27 | Product Detail Sheet | [28](screenshots/28-customer-product-detail.png) | 5 | 5 | 5 | 5 |
| 28 | Customer Orders (empty) | [29](screenshots/29-customer-orders.png) | 5 | 4 | 4 | 5 |
| 29 | Customer Chat | [30](screenshots/30-customer-chat.png) | 4 | 4 | 4 | 5 |
| 30 | Customer Profile | [31](screenshots/31-customer-profile.png) | 4 | 4 | 3 | 4 |
| 31 | About Mother India | [32](screenshots/32-customer-about.png) | 2 | 4 | 5 | 5 |
| 32 | Customer Offers | [33](screenshots/33-customer-offers.png) | 4 | 5 | 4 | 4 |
| 33 | Customer Visit the Shop | [34](screenshots/34-customer-visit.png) | 5 | 4 | 3 | 4 |
| 34 | Customer Notifications | [35](screenshots/35-customer-notifications.png) | 4 | 4 | 3 | 3 |
| 35 | Basket (empty) | [36](screenshots/36-customer-basket-empty.png) | 5 | 4 | 5 | 5 |
| 36 | Preorder / Basket (filled) | [37](screenshots/37-customer-preorder-filled.png) | 5 | 5 | 4 | 5 |
| 37 | Pickup Slot Sheet | [38](screenshots/38-customer-pickup-sheet.png) | 5 | 5 | 5 | 5 |

---

## 3. Executive verdict

**What is strong**
- The **customer-facing visual design is genuinely good**: landing, Offers, Visit, Menu and Product Detail look premium and on-brand. Photography, typography, cream/maroon/gold palette and bilingual cues are consistent.
- The **core customer path is low friction**: Home → Menu → product sheet → basket → pickup slot → "Pay at the counter" is clear, with good empty states and strong payment reassurance.
- **Admin navigation** is simple: four bottom tabs plus a clearly grouped "More" hub. Customers, Offers, Campaigns, Messages and Settings are easy to find.
- **Trust guards** are visible: admin role badge, "Admin accounts cannot be deactivated here", "Reset campaign…" destructive action separated, confirmation dialogs, clear "no payment in app" copy.

**What needs fixing before handing to a non-technical owner**
1. **A primary action is physically blocked by the floating bottom nav** on several screens: the yellow **New product** button behind the nav on Catalogue, **Sign out** on Profile, and **Open customer view / Sign out** on admin More on first load. Scrolling works, but the visual overlap makes controls look broken.
2. **Stale Christmas campaign notifications clutter the customer app**: 4 unread notifications in two contradictory pairs ("live" then "ended") after repeated publish/unpublish, with "Open campaign" links pointing to a campaign that is now a draft. The unread badge shows 4.
3. **The shop's phone number is still the placeholder `+91 431 000 0000`**, making **Call the shop disabled** on the customer Visit page — a critical contact path looks broken.
4. **The Campaign editor is far too technical and long** for a shop owner: campaign code slug, hex colours (`#0B3D2E`, `#D4AF37`), colour picker, image links, nested sections, discount controls, no full preview, and clipped/overlapping helper text in the scrolled view.
5. **The Offer editor omits offer scope, audience and schedule** (products, regular/public, start/end), so the owner cannot control what an offer actually applies to from mobile — risky.
6. **Audit Trail is developer-facing**: raw action codes (`device.register`, `campaigns.publish`), every row labelled **web** even for Android push registration, repeated device-register noise and no filters/search.
7. **Catalogue rows are bloated**: three large availability buttons repeated on all 52 products mean only ~4 products fit on screen.
8. **Product editor has a visible label overlap** ("Used when the Tamil menu is on." overlaps the Price label) and asks for an **image URL path** (`/images/bread-loaf.jpg`) — technical and error-prone.

**Overall:** customer app ≈ **4.2 / 5** usability, admin app ≈ **3.1 / 5** for a non-technical owner (functional and attractive, but too dense/technical in Catalogue, Campaigns, Notifications and Audit). Fixing the P0 items below would move the admin experience up sharply without a redesign.

---

## 4. Priority fix list

### P0 — fix first (broken, misleading or risky)
| Priority | Page | Finding | Recommendation |
|---|---|---|---|
| P0-1 | Shop Settings → Customer Visit | Placeholder phone `+91 431 000 0000` disables **Call the shop** | Enter the real shop phone; validate phone/WhatsApp/UPI formats and show "Not set" instead of a disabled-looking broken button |
| P0-2 | Customer Notifications / Home badge | 4 stale/duplicate "live"/"ended" notifications for a draft campaign; unread badge stays 4 | When a campaign is unpublished/deleted, supersede/remove its pending notifications or mark them read; dedupe transitions; add "Clear read/archive" |
| P0-3 | Admin Catalogue / More / Customer Profile | Floating nav overlaps **New product** FAB, **Sign out**, and **Open customer view** rows | Add consistent bottom clearance and anchor FABs above nav; ensure scroll padding on all pages |
| P0-4 | Edit Product | Helper text overlaps the Price label; image requires URL path | Fix field layout spacing; replace URL field with image picker/preview + optional advanced URL |
| P0-5 | Edit Offer | No product scope, audience (public/regular), or start/end scheduling | Add product multi-select, audience selector and dates/times, or clearly state the offer is always public/global |
| P0-6 | Audit Trail | Raw event codes; Android actions labelled "web"; no filter | Plain-language summaries, correct device name, filter by type/date, collapse device.register noise |
| P0-7 | Campaign Editor | Too long/technical (slug, hex codes, image links, sections), clipped helper text, no full preview | Guided template/preset flow; hide slug/hex under "Advanced"; add live preview; split into steps |

### P1 — high-impact friction
- **Catalogue rows:** replace three full-width status pills per card with one compact status chip + tap-to-change menu; show more products per screen.
- **Admin Notifications:** split Compose / Sent into tabs; default to "All customers" or clearly explain "One customer"; add preview and mandatory recipient; keep history reachable without scrolling past a long form.
- **Campaign list:** keep Publish and Edit visually distinct with confirmation; show "Ended/Live/Draft" state and time remaining clearly.
- **Admin Dashboard:** replace empty space with actionable metrics: pending preorders, sold-out/temporarily-unavailable count, today's pickups, recent activity. "Active customers 1" is ambiguous.
- **Customer Profile / Admin Customer Detail:** allow editing name/phone; show email/phone/order count in admin detail; keep Sign out fully above the nav bar.
- **Customer Menu:** add scroll cue/edge fade for horizontal category chips; reduce repeated product photos; ensure last row clears bottom nav.
- **New Customer Account:** explain how the customer signs in (counter account vs Google/email) and whether email is needed.
- **Customer Chat / Admin Messages:** hide empty conversations or sort by latest activity; add unread count badges.

### P2 — polish
- Landing: consider app-size optimisation of the large hero image; optional "skip intro" if a returning signed-in user relaunches.
- Auth: forced sign-in before browsing is a barrier; consider browsing as guest and prompting only at basket/chat.
- About: fine as-is; ensure version matches release.
- Offers page: show "which items" and validity dates on each offer card; move the stacking-rule note above the cards or make it expandable.
- Visit page: make hours/address copyable; clarify map pin.

---

## 5. Page-by-page evaluation

Each entry lists the screenshot link, ratings, what the page does, UI/UX observations, friction/non-technical findings, and concrete recommendations.

### 1. Landing — "Enter Shop"
- **Screenshot:** [01-landing.png](screenshots/01-landing.png)
- **Importance 4 · UI/UX 5 · Low friction 4 · Non-tech 5**
- **What it is:** Full-screen branded poster with logo, location, product photography and one gold "Enter Shop" button.
- **UI/UX:** Excellent first impression; strong hierarchy, readable bilingual location, premium food imagery, obvious single CTA. Status bar icons contrast well.
- **Friction / non-tech:** One tap to enter. No learning curve. Only friction is that this is a mandatory extra screen on every launch, and image is heavy (2.5 MB PNG in capture, suggesting a large asset).
- **Recommendation:** Keep; consider compressing/serving a lighter hero and skipping repeat intro for already-signed-in users if launch speed matters.

### 2. Admin Dashboard
- **Screenshot:** [02-admin-dashboard.png](screenshots/02-admin-dashboard.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 3**
- **What it is:** Admin home with greeting, revenue today, active customers, and "Jump to" shortcuts (Orders, Customers, Catalogue).
- **UI/UX:** Clean command bar with logo, OWNER badge and sign-out icon. Hero card feels premium; bottom nav clear. Page is sparse — over half the screen is empty.
- **Friction / non-tech:** Shortcuts are big and obvious, but they duplicate the bottom nav (Orders, Catalogue) instead of surfacing missing operational info. "Active customers 1 · can order now" is ambiguous (does it include admins? only customers?). No pending-orders count, sold-out count or "today's pickups" glance.
- **Recommendation:** Turn the empty area into a "Today at the counter" checklist: pending preorders, ready-for-pickup, sold-out items, low stock; label "Active customers" more explicitly.

### 3. Auth — Sign in / Create account
- **Screenshot:** [03-auth.png](screenshots/03-auth.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** Unified auth page with Sign in / Create account tabs, email/password, show-password eye, Forgot password, and Continue with Google.
- **UI/UX:** Consistent brand header, generous touch targets, clear selected tab, Google button standard and recognisable, reassurance note at bottom. Tamil tagline is visible.
- **Friction / non-tech:** Continue with Google succeeded in one tap into the admin console (excellent). Email/password path is standard. Forced sign-in before browsing the menu is a barrier for a first-time walk-in customer who just wants prices.
- **Recommendation:** Allow guest browsing of Home/Menu/Offers/Visit and require sign-in only for preorder/chat; keep Google prominent.

### 4. Admin Orders
- **Screenshot:** [04-admin-orders.png](screenshots/04-admin-orders.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** Orders tab; currently empty state "No preorders yet" with explanation.
- **UI/UX:** Clear, calm empty state with helpful copy. Branded chrome consistent.
- **Friction / non-tech:** Empty state is understandable. Populated list, filters (today/pending/ready), order detail, status change and WhatsApp contact could not be evaluated because the shop currently has 0 orders.
- **Recommendation:** Verify populated order cards and detail flow with test orders before handover; add visible status filters and a "today" default.

### 5. Admin Catalogue
- **Screenshot:** [05-admin-catalogue.png](screenshots/05-admin-catalogue.png)
- **Importance 5 · UI/UX 3 · Low friction 3 · Non-tech 3**
- **What it is:** Product management list: search, status filters (All / Available / Sold out / Temporarily unavailable), 52 products, per-product availability buttons, and New product button.
- **UI/UX:** Cards are clean individually, but each product takes ~385 px because **three large availability pills are repeated on every row**. Only ~4 products fit on screen; managing 52 products is a long scroll. The yellow **New product** FAB is visibly trapped behind the floating bottom nav at the bottom-right — it looks broken.
- **Friction / non-tech:** Search and filters are familiar. Changing availability is one tap on the right pill (good), but error-prone because pills are large and adjacent to scrolling cards; no "undo" visible. The primary add action is obscured.
- **Recommendation:** Compact rows: thumbnail + name/category/price + single current-status chip; tap chip to change. Move New product to a visible app-bar button or raise FAB above nav. Add bulk/section grouping.

### 6. Edit Product
- **Screenshot:** [06-admin-product-editor.png](screenshots/06-admin-product-editor.png)
- **Importance 5 · UI/UX 3 · Low friction 3 · Non-tech 2**
- **What it is:** Bottom sheet form: Name, Tamil name, Price (₹), Category, Image URL, Description, Availability (Available / Sold out / Temporarily unavailable), Remove product, Save product.
- **UI/UX:** Full-width sheet with fixed Save is good. **Bug:** helper text "Used when the Tamil menu is on." overlaps the Price field label. Field labels float on borders but spacing is inconsistent/tight. Remove product is clear but close to fields.
- **Friction / non-tech:** A shop owner will not know what `/images/bread-loaf.jpg` means or how to change a product photo; URL entry is highly error-prone. Price is unitless besides "₹" — ambiguous whether rupees or paise. Tamil name helper is useful. Availability explanation is clear.
- **Recommendation:** Replace image URL with image picker + preview (keep URL under Advanced); fix label spacing bug; show "₹ 55.00" formatting/step; add char limits and unsaved-changes warning.

### 7. Admin More — tools hub
- **Screenshots:** [07-admin-more.png](screenshots/07-admin-more.png), [24-admin-more-bottom.png](screenshots/24-admin-more-bottom.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** Admin hub with profile card and grouped tiles: Offers, Customers, Customer messages, Notifications, Campaigns, Audit trail, Shop settings; Storefront: Open customer view, Sign out.
- **UI/UX:** Strong visual hierarchy, icons + one-line descriptions, groups labelled SHOP TOOLS / STOREFRONT. On first load, however, the **bottom nav covers the STOREFRONT tiles** ("Open customer view" and "Sign out" sit under the floating bar), so they only become clear after scrolling.
- **Friction / non-tech:** Tile names are mostly plain language and easy to scan; icons help. "Audit trail" and "Campaigns" are less obvious to a non-technical owner but subtitles explain. Sign out is duplicated in the app bar and the list.
- **Recommendation:** Increase scroll bottom padding so storefront items clear the nav; consider surfacing Shop settings at top or pinning it; rename "Audit trail" to "Activity history" with plain subtitle.

### 8. Admin Offers
- **Screenshot:** [08-admin-offers.png](screenshots/08-admin-offers.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** List of live offers with value, description, LIVE badge and New offer button.
- **UI/UX:** Clean cards, readable title/value, green LIVE badge, clear chevron, FAB visible above nav. Good empty space balance.
- **Friction / non-tech:** Only 2 offers, easy to scan. No indication of which products each offer applies to or expiry dates. "Every live offer is visible to all customers and applied at the counter" is clear.
- **Recommendation:** Show product scope/applicability and dates on each card; add pause/live toggle directly on the card.

### 9. Edit Offer
- **Screenshot:** [09-admin-offer-editor.png](screenshots/09-admin-offer-editor.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 2**
- **What it is:** Offer form: Title, Tamil title, Description, Discount type (Percent off), Discount %, Live for customers toggle, Remove offer, Save offer.
- **UI/UX:** Clean sheet, good spacing, clear toggle and save. Consistent with brand.
- **Friction / non-tech:** Critical omission: no **audience** (public/regular), **product selection**, or **start/end dates** even though the data model has these fields. Changing "Bakery morning" to 20% could silently affect unintended products. "Changes apply immediately" is clear but risky without scope review.
- **Recommendation:** Add product multi-select (or "all products"), audience selector and validity dates; show a summary preview ("10% off these 7 sweets until 6 Jan").

### 10. Admin Customers
- **Screenshot:** [10-admin-customers.png](screenshots/10-admin-customers.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** Customer list: count ("2 accounts · all active"), search, big New customer button, rows with name/phone/role badge, Deactivate button for non-admins.
- **UI/UX:** Clean cards, clear role badges, guard for admin account (shield tick, no deactivate). Large maroon New customer button competes with search but is easy to hit.
- **Friction / non-tech:** "No phone" for every customer looks unfinished; no email visible. Deactivate is a strong red action directly on the row (likely confirms) — visually risky next to ordinary taps. Search is clear.
- **Recommendation:** Show email and phone (or "Phone not added"), move Deactivate into customer detail to prevent accidental taps, add filter (customers/admins).

### 11. Customer Detail sheet
- **Screenshot:** [11-admin-customer-detail.png](screenshots/11-admin-customer-detail.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 3**
- **What it is:** Sheet showing customer name, role, join date, admin protection note, Chat with customer button, Preorders section.
- **UI/UX:** Clean and readable; clear note that admin accounts cannot be deactivated here.
- **Friction / non-tech:** Missing contact details (email/phone) and no edit action, even though the owner would expect to view/update them. "Joined 22 Dec 2026" is clear. No total spend/last order.
- **Recommendation:** Add contact info, edit name/phone, order count/value, and quick "Message" with prefilled context.

### 12. New Customer Account sheet
- **Screenshot:** [12-admin-new-customer.png](screenshots/12-admin-new-customer.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 3**
- **What it is:** Bottom sheet with Full name and Phone, explanatory copy, Create account.
- **UI/UX:** Simple, focused, good helper copy; large Create account.
- **Friction / non-tech:** No email/username/password or explanation of how the customer will sign in or link their account. A counter account "active immediately and can place preorders" is unclear — does the customer sign in with phone? Google? Risk of duplicate accounts.
- **Recommendation:** Explain login/linking, require/allow phone validation, and/or make it a walk-in customer record distinct from online login.

### 13. Customer Messages (admin inbox)
- **Screenshot:** [13-admin-messages.png](screenshots/13-admin-messages.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** Inbox listing customer conversations with avatar, name, last message/time.
- **UI/UX:** Clean list with clear chevrons; no unread badge/count, so the owner can't see at a glance which chats need a reply.
- **Friction / non-tech:** "AswinKumarS17 · No messages yet" appears above an active conversation, which is noise and odd ordering. Empty conversations are created just by opening chat.
- **Recommendation:** Sort by latest activity, show unread dots/counts, hide or collapse empty threads, add search.

### 14. Admin Chat Thread
- **Screenshot:** [14-admin-chat-thread.png](screenshots/14-admin-chat-thread.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 4**
- **What it is:** Conversation view with customer name, refresh icon, message bubbles (customer vs shop), date divider and input bar.
- **UI/UX:** Bubbles are distinguishable and readable; header clear.
- **Friction / non-tech:** No sent/read status on shop messages in admin view (customer side shows "Read"), no quick replies or order context. Input/send bar at bottom is clear but no char counter. Existing thread contains test noise ("Hi", "Sh mblgigufug") from earlier QA.
- **Recommendation:** Show delivered/read state, quick reply templates ("Ready in 30 min"), order context chip, and attachment/photo support if needed.

### 15. Admin Notifications (compose)
- **Screenshot:** [15-admin-notifications.png](screenshots/15-admin-notifications.png)
- **Importance 5 · UI/UX 3 · Low friction 2 · Non-tech 2**
- **What it is:** Long single page: Kind (Announcement / Offer / Festival), Audience (One customer / All customers), customer picker, Title, Message, "Opens when tapped", safety note, Send, and Sent list below.
- **UI/UX:** Form controls are clean and large, counters (`0/120`, `0/1000`) helpful, warning about OTPs/sensitive data is good. But the page is very long, **defaults to "One customer"** forcing an extra required choice, and sent history starts only below the fold.
- **Friction / non-tech:** For a broadcast, the owner must notice and switch audience; choosing a customer from a dropdown without search may get awkward. "Opens when tapped — Notification center only" is technical; "Kind: Festival" may be unclear. Sending is a single irreversible-looking tap with no preview.
- **Recommendation:** Default audience to All customers or make segment choice explicit; add recipient search; split Compose and Sent tabs; add notification preview and confirmation; explain "Opens when tapped" with friendly labels.

### 16. Sent Notifications list
- **Screenshot:** [16-admin-notifications-sent.png](screenshots/16-admin-notifications-sent.png)
- **Importance 4 · UI/UX 4 · Low friction 3 · Non-tech 3**
- **What it is:** History cards below compose showing title, kind, audience, body, delivered count and time.
- **UI/UX:** Cards are clean and informative; refresh icon at header.
- **Friction / non-tech:** Currently four near-identical "live/ended" Christmas entries from repeated transitions; no search/filter or delete/archive. Owner must scroll past compose form to see history.
- **Recommendation:** Dedicated history tab with filters, collapse/delete stale entries, show failed-push retry status in plain language.

### 17. Admin Campaigns
- **Screenshot:** [17-admin-campaigns.png](screenshots/17-admin-campaigns.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 3**
- **What it is:** Campaign list: "1 campaign · no live campaign", New campaign button, campaign card with draft badge, dates, section count and updated date, Edit and Publish buttons.
- **UI/UX:** Clean card; New campaign clearly prominent. Draft badge is subtle grey; Publish is a solid maroon button adjacent to Edit. Large empty area below.
- **Friction / non-tech:** "Campaign" / "festival pages and publishing" is fairly clear from the More subtitle, but "no live campaign / customers see the normal shop look" is very helpful. Publish alongside Edit risks accidental tap (there is a confirmation dialog). No preview action.
- **Recommendation:** Add Preview, clearer live/ended states, and distinct treatment for Publish (e.g., menu or reviewed checklist).

### 18. Campaign Editor — top
- **Screenshot:** [18-admin-campaign-editor.png](screenshots/18-admin-campaign-editor.png)
- **Importance 5 · UI/UX 3 · Low friction 2 · Non-tech 1**
- **What it is:** Very long editable sheet: Campaign details (name, code slug, start/end date + time), Main banner (headline, message, button text, link, image), Opening screen, Colours, Extra sections, Campaign discount, and fixed Save draft / Save & publish / Reset.
- **UI/UX:** Visually tidy cards, but overwhelming length. Main banner text is cut by the fixed footer until scrolled. **Campaign code** (`christmas-at-the-counter`) with lowercase/dashes rule, times like 5:30 AM, and image link concepts are technical.
- **Friction / non-tech:** A non-technical owner cannot confidently complete this without training: slug syntax, exact schedule times, colour hex, section ordering, discount scope. No live full-page preview. Save draft vs Save & publish creates two outcomes without preview. Reset wording is clear but dangerous next to Save.
- **Recommendation:** Convert to a step wizard (Basics → Look → Sections → Discount → Review), hide code/hex under Advanced, use presets and plain labels ("Festival starts", "Ends"), add full preview before publish, and unsaved-change guard.

### 19. Campaign Editor — opening screen & colours
- **Screenshot:** [19-admin-campaign-editor-2.png](screenshots/19-admin-campaign-editor-2.png)
- **Importance 5 · UI/UX 3 · Low friction 2 · Non-tech 1**
- **What it is:** Scrolled view showing discount helper, Opening screen photo (Choose from phone / image link), Colours presets and preview, Main/Highlight colour hex inputs and colour pickers.
- **UI/UX:** Colour preview tile is nice; preset chips (Classic maroon / Christmas green / New Year navy / Leaf green / Marigold / Dark ink) are helpful. But tiny colour dots and raw hex text (`#0B3D2E`, `#D4AF37`) are developer-style; top helper text is clipped by sticky header.
- **Friction / non-tech:** Owner must reason in hex codes; image link fallback adds confusion next to "Choose from phone". No visual preview of the whole customer screen, only a small bar.
- **Recommendation:** Use named palettes + swatch picker only; hide hex/link under Advanced; show a live phone mockup preview.

### 20. Campaign Editor — colours & extra sections
- **Screenshot:** [20-admin-campaign-editor-3.png](screenshots/20-admin-campaign-editor-3.png)
- **Importance 5 · UI/UX 3 · Low friction 2 · Non-tech 1**
- **What it is:** Lower scrolled view: Main/Highlight colours with 9-dot palettes and hex inputs, Extra sections list with Add / reorder arrows / remove, and sticky Save draft / Save & publish / Reset.
- **UI/UX:** Section list is understandable with icons, labels ("Opening screen", "Text"), arrows and delete; disabled arrows correctly greyed. However, an unexplained "X" glyph appears at the top-left in the scrolled state (likely clipped content/bug), and content is hidden under the sticky header/footer while scrolling.
- **Friction / non-tech:** Reordering with small arrows is fiddly on a phone; "Extra sections" is abstract. Combined with preview and save controls, the screen feels like a CMS, not a shop tool.
- **Recommendation:** Simplify section editing to add/remove with drag handles or simple up/down buttons with larger targets; fix scrolled-header clipping/artifact; add preview.

### 21. Campaign Section Editor ("Edit text")
- **Screenshot:** [21-admin-campaign-section-editor.png](screenshots/21-admin-campaign-section-editor.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 3**
- **What it is:** Full-screen editor for a text section: Title, Paragraph, Save section.
- **UI/UX:** Clean, focused, generous fields, fixed Save section. Lots of empty space but not harmful.
- **Friction / non-tech:** Very easy compared with the parent Campaign editor; plain labels. No preview of how title/paragraph render, and no cancel/back guard if text changed.
- **Recommendation:** Add small preview and unsaved-changes confirmation; keep this pattern for other section types.

### 22. Audit Trail
- **Screenshot:** [22-admin-audit.png](screenshots/22-admin-audit.png)
- **Importance 4 · UI/UX 3 · Low friction 3 · Non-tech 1**
- **What it is:** Reverse-chronological list of administrative writes.
- **UI/UX:** Plain text list, lots of whitespace, no grouping or icons; every entry's device reads **web** even for Android push-device registrations. Repeated `device.register` rows dominate the top; raw codes (`campaigns.unpublish`, `device.unregister`, `device.register`) are visible as titles.
- **Friction / non-tech:** A shop owner cannot interpret `device.register` or tell which customer/device it refers to. No search, date filter or action-type filter. Read-only, but hard to use for accountability.
- **Recommendation:** Show plain summaries ("Phone registered for push alerts · Android"), correct the device label, filter out device noise by default, add search/filter by actor/action/date and actor name/avatar.

### 23. Shop Settings
- **Screenshot:** [23-admin-shop-settings.png](screenshots/23-admin-shop-settings.png)
- **Importance 5 · UI/UX 4 · Low friction 5 · Non-tech 4**
- **What it is:** Single form: Shop name, Phone, Address, Hours, WhatsApp number, UPI ID (optional), Save settings.
- **UI/UX:** Clean single-column form, clear floating labels, one obvious Save. Consistent spacing and brand.
- **Friction / non-tech:** Very easy to fill. However, the saved placeholder phone makes Customer Visit show a disabled "Call the shop"; there is no format hint/validation for phone/WhatsApp/UPI or preview of how it appears to customers. UPI ID is shown in plain text. No last-saved indicator.
- **Recommendation:** Fix the actual phone value immediately; add validation + helper hints, a "Preview storefront info" link, and masked/confirm UPI display if sensitive.

### 24. Customer Home — top
- **Screenshot:** [25-customer-home.png](screenshots/25-customer-home.png)
- **Importance 5 · UI/UX 5 · Low friction 5 · Non-tech 5**
- **What it is:** Personalized home: greeting, "52 on the counter", active offer banner, "Fresh through the day" schedule tabs, quick actions Menu / Basket / Visit, Today's picks, category tiles.
- **UI/UX:** Excellent visual hierarchy, warm brand hero, clear notification bell with badge, large tap targets, consistent photography. Bottom nav floats over content at the fold but scrolling reveals it.
- **Friction / non-tech:** Very easy: offers, quick actions and picks are one tap. Greeting uses the account name. Only issue is the stale unread badge **4** (from repeated Christmas transitions) which draws attention to noise.
- **Recommendation:** Clear/supersede stale campaign notifications; ensure content has enough bottom padding above nav; consider "See all" consistency.

### 25. Customer Home — bottom
- **Screenshot:** [26-customer-home-bottom.png](screenshots/26-customer-home-bottom.png)
- **Importance 4 · UI/UX 5 · Low friction 5 · Non-tech 5**
- **What it is:** Lower Home: Today's picks products, "The counter" category rows with item counts and shop hours.
- **UI/UX:** Category list is clean and count labels ("13 items") help decision-making; hours line subtle.
- **Friction / non-tech:** Tapping a category likely jumps to Menu filter (clear affordance). No issues beyond product images under the floating nav at the fold.
- **Recommendation:** Ensure category rows jump to correctly filtered Menu; keep hours visible.

### 26. Customer Menu
- **Screenshot:** [27-customer-menu.png](screenshots/27-customer-menu.png)
- **Importance 5 · UI/UX 4 · Low friction 5 · Non-tech 5**
- **What it is:** "The counter" catalogue: search, category chips All / Sweets / Halwa Family / Murukku & Savouries…, 2-column product grid with photo, name, price and plus button, basket icon top-right.
- **UI/UX:** Beautiful photography, clear price and large + button. Horizontal category chips run off the right edge with no visible scroll affordance (clipped mid-chip), and several breads reuse the same photo, which hurts scanning. Bottom nav overlays the lower card row.
- **Friction / non-tech:** Excellent: quick-add plus button adds directly; tapping card opens detail. Search placeholder plain. Offer-adjusted price shown (₹45 vs base ₹55) — correct for customer, but could confuse staff comparing with admin.
- **Recommendation:** Add edge fade/chevron or wrap chips; differentiate product images; extra bottom padding; maybe sticky search; add "Veg/Non-veg" or spice tags if relevant.

### 27. Product Detail sheet
- **Screenshot:** [28-customer-product-detail.png](screenshots/28-customer-product-detail.png)
- **Importance 5 · UI/UX 5 · Low friction 5 · Non-tech 5**
- **What it is:** Bottom sheet with large photo, name, description, price, quantity stepper, "Add 1 · ₹45.00" and "Ask about this item on WhatsApp".
- **UI/UX:** Excellent: image fills top, close button clearly visible, price prominent, stepper big, CTA full-width and high contrast, secondary WhatsApp outlined.
- **Friction / non-tech:** Very low friction; quantity is one tap each way; WhatsApp question path is obvious. No allergens/ingredients/weight beyond name; button price updates with quantity (likely).
- **Recommendation:** Add optional unit/weight, veg mark/allergen note; keep as-is.

### 28. Customer Orders (empty state)
- **Screenshot:** [29-customer-orders.png](screenshots/29-customer-orders.png)
- **Importance 5 · UI/UX 4 · Low friction 4 · Non-tech 5**
- **What it is:** "My orders" with empty state icon, explanation and "Browse the menu" CTA + refresh.
- **UI/UX:** Clear, friendly, large CTA; good use of space.
- **Friction / non-tech:** Very understandable for first-time users. Populated order cards, status timeline, pickup code and cancel/reorder flows could not be evaluated (0 orders).
- **Recommendation:** Test populated orders and status transitions (Pending → Ready → Collected) on device before handover; ensure pickup slot is prominent.

### 29. Customer Chat
- **Screenshot:** [30-customer-chat.png](screenshots/30-customer-chat.png)
- **Importance 4 · UI/UX 4 · Low friction 4 · Non-tech 5**
- **What it is:** Private thread with shop: bubbles, timestamps, Read receipts, message input + send.
- **UI/UX:** Familiar messenger layout; clear distinction of shop messages; read receipts visible ("Read"); input disabled until text. The thread contains earlier test text ("Hi", "Sh mblgigufug") from QA.
- **Friction / non-tech:** Very easy to use. No typing indicator or quick questions; no order/product context attach. Send button is at bottom right, reachable.
- **Recommendation:** Clean QA messages from production-ish data before launch; add optional quick replies or "Share order" context; keep layout.

### 30. Customer Profile
- **Screenshot:** [31-customer-profile.png](screenshots/31-customer-profile.png)
- **Importance 4 · UI/UX 4 · Low friction 3 · Non-tech 4**
- **What it is:** Account header (avatar, name, email, role badge), Your account (My orders, Offers), Preferences (Tamil product names toggle, About), The shop (Visit), Administration (Open admin console for admins), Sign out.
- **UI/UX:** Clean grouped sections, good role badge, Tamil toggle with native script. **Sign out button is hidden under the bottom nav** — only its top edge is visible at the bottom of the screen; user must scroll to reach it.
- **Friction / non-tech:** Easy to read, but no way to edit name/phone/email or manage account; admin console entry clearly separated under ADMINISTRATION. The sign-out overlap looks like a layout bug.
- **Recommendation:** Add Edit profile / phone; fix bottom padding so Sign out clears nav; consider grouping preferences/shop under collapsible sections.

### 31. About Mother India dialog
- **Screenshot:** [32-customer-about.png](screenshots/32-customer-about.png)
- **Importance 2 · UI/UX 4 · Low friction 5 · Non-tech 5**
- **What it is:** Standard About dialog with logo, version 0.1.0, description, View licenses, Close.
- **UI/UX:** Clean, readable, brand mark present.
- **Friction / non-tech:** Trivial to use. Low business importance.
- **Recommendation:** Keep; ensure version matches release metadata.

### 32. Customer Offers
- **Screenshot:** [33-customer-offers.png](screenshots/33-customer-offers.png)
- **Importance 4 · UI/UX 5 · Low friction 4 · Non-tech 4**
- **What it is:** Offers page with hero ("A reason to smile"), "Running now" cards with photos, value badge, bilingual title, description, "Applied at the counter", and a small info note at bottom.
- **UI/UX:** Very attractive, large readable cards, consistent bilingual typography, clear discount badge. Long scroll per card because of large images; bottom note is clipped at the fold.
- **Friction / non-tech:** Understandable, but the card does not show which items the offer applies to, whether it is public or regular-only, or when it ends. Customer may tap expecting detail and get nothing. "Offers cannot be combined…" note is small/technical.
- **Recommendation:** Add "Applies to…" chips or expandable product list, audience/valid-until line, and surface stacking rule near the cards.

### 33. Customer Visit the Shop
- **Screenshot:** [34-customer-visit.png](screenshots/34-customer-visit.png)
- **Importance 5 · UI/UX 4 · Low friction 3 · Non-tech 4**
- **What it is:** Visit page: hero photo, OPEN TODAY hours, ADDRESS, PHONE, Call the shop, Open map, Message on WhatsApp, "At the counter" info cards.
- **UI/UX:** Warm, inviting hero and clean info card. **Call the shop is disabled (greyed)** because the phone is the placeholder `+91 431 000 0000`, making a key action look broken. WhatsApp and Open map are active.
- **Friction / non-tech:** Hours/address/phone are readable and tappable?; map/WhatsApp are clear. No copy-address action; "Daily 8–9" clear. Footer cut by screen edge.
- **Recommendation:** Fix phone in Shop settings immediately; enable call when valid; add copy address and "Get directions" clarity; show today's open/closed status dynamically.

### 34. Customer Notifications
- **Screenshot:** [35-customer-notifications.png](screenshots/35-customer-notifications.png)
- **Importance 4 · UI/UX 4 · Low friction 3 · Non-tech 3**
- **What it is:** Notification center: phone alerts on/off card, Mark all read, refresh, list of notifications with unread dots, timestamps and "Open campaign".
- **UI/UX:** Clean cards, clear unread dots and alert-sharing explanation. But content is noisy: **4 unread items** in two duplicate "live"/"ended" pairs for Christmas at the counter, all from repeated publish/unpublish during QA; the campaign is now a draft, so "Open campaign" is likely to dead-end or show ended state.
- **Friction / non-tech:** "Mark all read" helps, but the owner/customer cannot delete or mute a specific campaign; no grouping; stale links undermine trust.
- **Recommendation:** Clean/supersede notifications when campaigns unpublish/delete; dedupe repeated transitions; add swipe/archive; hide "Open campaign" when unavailable.

### 35. Basket — empty
- **Screenshot:** [36-customer-basket-empty.png](screenshots/36-customer-basket-empty.png)
- **Importance 5 · UI/UX 4 · Low friction 5 · Non-tech 5**
- **What it is:** Empty basket state with icon, explanation and Browse the menu CTA.
- **UI/UX:** Calm, clear, centered, friendly microcopy. Good empty state.
- **Friction / non-tech:** One obvious next step; no confusion.
- **Recommendation:** Keep; maybe show "Continue where you left off" if recently viewed items exist.

### 36. Preorder / Basket — filled
- **Screenshot:** [37-customer-preorder-filled.png](screenshots/37-customer-preorder-filled.png)
- **Importance 5 · UI/UX 5 · Low friction 4 · Non-tech 5**
- **What it is:** Basket with item card (photo, price, remove, qty), Add something else, Pickup card, note field, payment summary ("At the counter · no payment in app"), gold "Place preorder · ₹45.00".
- **UI/UX:** Excellent: clear grouping, large controls, trust-building payment copy, high-contrast CTA. Price matches offer-adjusted customer price.
- **Friction / non-tech:** Very clear end-to-end; 4–5 taps to place. Remove icon is small relative to qty +/- but understandable; no confirmation step after "Place preorder" (could be fine). Payment panel button nested inside another card is slightly busy but readable.
- **Recommendation:** Keep; consider a short review confirmation and pickup instructions on success; ensure remove has undo (code supports undo SnackBar).

### 37. Pickup Slot sheet
- **Screenshot:** [38-customer-pickup-sheet.png](screenshots/38-customer-pickup-sheet.png)
- **Importance 5 · UI/UX 5 · Low friction 5 · Non-tech 5**
- **What it is:** Bottom sheet "When should it be ready?" with day chips (Today, Tomorrow, Thu 24, Fri 25) and time slots (09:00 AM, 11:00 AM, 01:00 PM, 04:00 PM, 06:00 PM, 08:00 PM) and a "Use …" confirm button.
- **UI/UX:** Clear hierarchy, big chips, selected states obvious, confirm button unmistakable.
- **Friction / non-tech:** Very easy; default selection reduces work. No indication of slot cut-off times (e.g., 30-minute lead is enforced later) or unavailable/sold-out slots.
- **Recommendation:** Show "Earliest slot is 30 minutes from now" and disable unavailable slots explicitly.

---

## 6. Cross-cutting UX findings

1. **Floating bottom nav clearance is inconsistent.** Admin Catalogue FAB, Admin More storefront rows, and Customer Profile Sign out sit under the nav on first render. Fix globally with a shared bottom padding token and safe-area-aware FAB positioning.
2. **Campaign lifecycle leaks into customer notifications.** Repeated publish/unpublish produced contradictory "live"/"ended" pairs and 4 unread items pointing to a draft campaign. Unpublishing/deleting should retire or mark read the campaign's notifications and remove dead "Open campaign" links.
3. **Admin is visually polished but content-dense in the wrong places.** Catalogue repeats controls; Campaign/Notification editors are very long; Audit is raw. Move complexity into progressive disclosure (presets, Advanced, tabs, previews).
4. **Contact details are incomplete.** Shop phone is a placeholder and customer accounts have no phone (all show "No phone"); this breaks Call and limits chat/customer service.
5. **Labels mix shop language and developer language.** Great plain copy in most customer pages and admin Settings/Customers, but Campaign Editor and Audit Trail expose slugs, hex codes, action codes and "web" device labels.
6. **Empty states are strong.** Orders, Basket, Messages, Catalogue search and Customers all explain next steps clearly.
7. **Visual design is a major strength.** Landing, Offers, Visit, Menu, Product Detail and Preorder feel like a real brand, not a generic template. Keep the current design language.

---

## 7. Verification notes & limitations

- **All 38 screenshots** are full-resolution PNGs from the Redmi (`screenshots/`), with matching UI hierarchy XML in `ui-dumps/`.
- Current data state observed: 1 admin (`Robert`), 1 regular customer (`AswinKumarS17`), 52 products, 2 live offers, 1 draft campaign (`Christmas at the counter`), 4 Christmas notifications, 0 orders.
- **Not evaluated on-device:** populated admin order list/detail (0 orders), populated customer order list/detail, live customer campaign page (draft only), push notification permission/FCM delivery, UPI/payment flow (on hold; not touched), checkout success state (no order placed).
- **No application code or data was modified** during this walkthrough. The only state changes were signing in to the existing Robert account and temporarily adding/removing one basket line.
- Report folder contents: `README.md` (this report), `screenshots/` (38 PNGs), `ui-dumps/` (38 XMLs).
