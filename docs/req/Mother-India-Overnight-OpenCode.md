# Mother India Food Shop | Overnight OpenCode task

Work in the existing Mother India Food Shop checkout. **Audit all seven areas, write a durable implementation plan for the gaps, then immediately implement and verify them in the same run.** Do not stop after planning. This prompt contains the full task. No other attachment is required.

I am going to sleep. Make routine decisions independently. Do not wait for replies, ask for routine permissions or pause between phases. Use available permissions and existing sessions. If a tool requires approval, credentials, login or manual intervention, try a safe local alternative, record the exact blocker and continue independent work. Never bypass access controls. Keep the work local and reviewable. Preserve uncommitted work, login sessions and device data. No production changes, remote migrations, paid services, real customer messages, public pushes, commits or deployments.

## Keep one source of truth across context resets

1. Read repo instructions and check git status, branch, current revision and existing diffs. Look for an existing plan for this task. Use `docs/plans/mother-india-enhancements.md` as the single working file, resuming it if present. Create it before implementation. Start with the current goal, constraints, seven feature checklists, baseline and exact next action. Preserve previous progress.
2. Verify the checkout. Expected locations are Flutter in `apps/mobile`, Cloudflare Workers and D1 in `apps/api`, and Next.js in `apps/web`. Discover the actual auth, roles, storage, notifications, assets and test commands. Keep the current stack. Reuse working services, screens and data models.
3. Trace each requirement below from UI through state, API, authorization, storage and actual output where applicable. Record **Working / Partial / Missing / Broken / Unverified** per subfeature with file paths, symbols and test or runtime evidence. A screen, stub or package alone cannot prove a feature works. Preserve working behavior. Investigate uncertain items before rebuilding them.
4. For each gap, write a short ordered task with affected files, dependencies, acceptance check and any local migration or rollback steps. Start executing as soon as the audit is saved. Prefer small end-to-end changes. Prioritize chat, then campaign-triggered push, then remaining gaps. Resolve prerequisites first. Avoid unrelated rewrites.
5. Update the same file after each meaningful change, failed attempt, test batch and before context compaction. Keep a **Resume here** block at the top with current task, last successful check, changed paths, exact next command or action, blockers and decisions. Record concise evidence without secrets or personal data. On restart, read this file first, compare it with the current diff, recheck uncertain work and continue from the first unfinished task. Never restart the whole audit just because the conversation reset.

## 1. Private in-app chat | highest priority

- Admin opens Customers → selects **any registered customer** → taps Chat → opens or starts that customer's private conversation. Support the first message even if the customer has never written. Add a clear entry on the customer details screen and a dedicated admin inbox with last message and unread count.
- A signed-in customer can start a conversation with the shop, receive admin messages and reply inside the app. Keep this separate from WhatsApp. Reopening from either side must reuse the same conversation. Support history, timestamps, unread indicators, read state and sensible empty, loading, offline, failed and retry states.
- **Store message history locally on each device.** Reuse the existing durable local database where suitable. Partition messages, pending sends and sync state by authenticated account, role and conversation. Load local history immediately after restart. Prevent cross-account access, protect stored data and avoid logging message bodies. Keep local history private on logout or role changes.
- Local storage alone cannot deliver messages between phones. Reuse the existing authenticated backend for delivery and synchronization. Prefer temporary server storage for pending delivery with acknowledgment after durable local save. Avoid a permanent duplicate server archive unless the existing design requires one. Document retention, offline delivery and what happens after reinstall or device change.
- Keep unsent messages in a local outbox. Use stable IDs to prevent duplicate sends on retry. Handle reconnects, pagination, ordering, app resume and synchronization while a conversation is open. Derive sender identity and permissions on the server. Reject attempts by a customer to read, send to or mark another customer's thread as read.

## 2. Push notifications

- Reuse existing delivery infrastructure. If needed, integrate Firebase Cloud Messaging for supported devices while retaining the existing backend and auth. Handle permission requests, refusal, opt-out, token refresh, sign-out and account changes. Keep provider credentials server-side. If setup is missing, build the integration and verify it with a local fake sender. Record what still needs real-device verification.
- Provide admin controls to compose, preview, send and review promotions, festival greetings, discounts, new products and announcements. Restrict sending to authorized admins. Support notification taps and safe navigation to the relevant current content.

## 3. Campaign management and automatic push

- Audit both existing admin surfaces. Let admins create, edit, schedule, activate, deactivate and reset campaigns with name, description, banner, start/end dates and custom percentage discounts such as 5%, 10% or 15% on selected products or categories. Show eligible offers and correct prices to customers.
- Preserve the existing campaign theme, splash, Default fallback, cart, order history and privilege discount rules. Use authoritative server pricing, shop time Asia/Kolkata, consistent rounding and deterministic overlap handling. Expire campaigns automatically and restore applicable pricing. Verify scheduled transitions work with the admin app closed.
- **Automatically trigger customer push on each effective customer-visible campaign change** including activation, scheduled start, material live edits, deactivation, reset and expiry. Send future promotions when they go live. Exclude drafts, unchanged saves and internal edits. Combine simultaneous changes from the same publish action into one meaningful alert. Retain a separate manual promotion option.
- Produce events from committed backend changes across all admin clients and scheduled jobs. Reuse a durable event queue or implement a small transactional outbox if needed. Deduplicate by campaign, effective revision or transition, and recipient. Retry failures safely. A push outage must not undo the campaign. Target opted-in customers only. On receipt or tap, refresh the latest campaign and prices from the API. Preserve normal refresh when push is unavailable.
- Prove that an eligible change produces one intended alert, retries do not create additional events, and a draft or failed save produces none. Use a local clock and fake recipients. Limit any real test push to the authorized development phone with a development configuration.

## 4. WhatsApp and UPI

- **WhatsApp** — use `https://wa.me/917806802873` to test redirection on the single phone. Confirm the intended chat or handoff opens. Do not send a message. Keep the number in test configuration and preserve any existing verified production contact. Support product enquiries, order help and general support. Handle missing WhatsApp gracefully.
- **UPI — integrate only. ALL UPI TESTING IS ON HOLD.** Wire payment redirection and recipient display using verified merchant configuration only. Never infer a UPI ID from the WhatsApp number. If details are unavailable, keep the action disabled with a configuration guard. Never mark an order paid from redirect or app return alone. Keep confirmation separate.
- Do not run UPI tests, tap payment controls, launch payment apps, invoke payment links, simulate payment or transfer funds. Filter broad test suites accordingly. If isolation is impossible, run narrower checks. Record UPI as **Integrated, untested by request** only if wired, and identify missing configuration separately.

## 5. Product availability

- Admin can set each product to Available, Sold Out or Temporarily Unavailable and restore it. Refresh customer cards and details after changes. Block unavailable items in cart and checkout. Revalidate on the server at order submission, including stale carts and direct requests. Explain what changed without losing other cart items.

## 6. Catalogue and required images

- Check names, Tamil and English labels, descriptions, categories, prices, duplicates, missing photos and mismatched images. Use trusted project data. Preserve order references. Document ambiguous products and prices instead of inventing facts or deleting uncertain records.
- Build a short list of actual image gaps and required dimensions. Reuse correct assets. For each genuinely missing or incorrect product image or required campaign banner, **open Google Chrome → https://gemini.google.com/ → generate the image** using the connected browser tools and existing signed-in session. Use only public product descriptions and non-sensitive visual instructions. Never upload code, customer data or credentials.
- Match the bakery's existing photography and crop. For products, request the exact food and variant, realistic texture, warm natural lighting, consistent framing, plain background, no text or logos. For banners, leave space for app-rendered offer text. Inspect each downloaded result for accuracy and artifacts. Optimize size and resolution, map to stable product IDs, and check the rendered app. Keep authentic photos when correct. Label generated assets in the plan for owner review.
- If Chrome, Gemini, downloads or generation are unavailable, record the missing asset, destination, dimensions and ready-to-paste Gemini prompt in the plan. Keep a suitable fallback and continue. Never claim an image was generated without a usable file.

## 7. Interface and performance

- Fix observed layout, spacing, typography, colour, navigation, loading and interaction defects across the affected screens. Preserve Mother India's branding, campaign themes, Tamil text and accessibility. Address slow image loads, unnecessary rebuilds, excessive animations and functional regressions. Check phone, tablet and desktop layouts with responsive previews or widget tests where applicable.

## Verify using one mobile only

- Use only the existing Redmi 13 5G, expected ADB serial `9db68d65`. Confirm with `adb devices -l` and target that serial explicitly. It has the admin login. Use **More → Storefront → Customer View** and return to admin on the same phone. No second phone or emulator. Do not sign out, clear data, uninstall, overwrite a production app or require a second login. Use an isolated development build and local test data where possible. If unavailable, preserve the session and continue automated checks.
- Verify whether Customer View changes identity or only presentation. Never treat an admin preview as proof of customer authorization. Use isolated local API or integration fixtures for admin and two customers A and B. Do not grant production impersonation. Test admin-first and customer-first messages, replies, restart persistence, offline retry, unread counts, duplicate prevention and B being denied access to A's thread. Verify campaign visibility, availability and WhatsApp handoff on the phone where safe.
- Use local D1 and synthetic data. Check relevant Flutter analysis, widget and integration tests, API tests, web checks and development build. Exclude UPI execution throughout. Verify existing auth, guest and regular customer restrictions, ledger, checkout, campaign pricing and theme behavior. Fix failures caused by this work and rerun affected checks. Separate pre-existing failures from regressions. Never claim a mocked delivery was observed on-device.

## Finish

Keep going until every feasible item is completed and verified or has a concrete blocker. Leave the plan current and the diff reviewable. Give me a short morning report with the plan path, seven feature rows showing before → after and proof, actual test counts, single-phone observations, generated assets, unresolved blockers and next action. Clearly flag **UPI testing on hold**. Do not claim deployment or production readiness.
