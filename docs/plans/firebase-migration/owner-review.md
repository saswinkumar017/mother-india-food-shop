# Owner review: one reliable set of shop records

**Proposal approved for detailed planning · 3 December 2026.** See the [master plan](master-plan.md) for execution approval and progress. Approval of this direction does not authorize moving customer data, changing the live shop, buying a service or launching anything.

## Why change?

**Scale:** one bakery in Woraiur, Tiruchirappalli. The shop serves at most 250–300 customers on a busy day and fewer on normal days. The reason to migrate is to keep a trustworthy tab, not to handle more branches or thousands of simultaneous orders.

Today the website keeps some orders and settlements in memory, while the Android app reads a separate copy of shop data from Firebase. The counter can record a payment that the customer cannot see, and restarting the server can lose the record. The existing backup does not cover everything held in memory.

The proposal is to replace Firebase with **one set of shop books** used by the counter, website and Android app. The customer experience stays familiar: the same menu, languages, pickup orders, privilege card and in-person approval. An order is charged only when completed. Paying the full tab earns the configured discount (currently 10%); a partial payment earns none. For example, settling a ₹2,000 tab in full means collecting ₹1,800 and recording a ₹200 discount. Corrections remain visible rather than erasing history.

## What each service would do

| Part | Job |
|---|---|
| Next.js on Vercel and the existing Flutter Android app | Keep the current storefront and staff screens. Both ask the same service for orders, prices and balances. |
| Cloudflare Workers with Hono and Zod | Act as the shop counter online: check who may act, check the request and apply the shop’s rules. |
| Cloudflare D1 | Keep the official orders, ledger and record of staff actions. Use D1 only if it proves safe when two staff act at once. |
| Supabase Auth | Handle passwords and Google sign-in. Signing in alone never grants membership or staff powers. |
| Cloudinary | Store and serve product photos that staff upload. Existing shop photography stays usable. |
| IndexedDB on web; SQLite on Android | Keep dated, read-only copies for offline viewing. No offline orders, settlements or saved admin screens. |

**Simplest suitable setup:** one backend and one shop database. When someone opens or returns to the order screen, refresh it; check periodically only while they are watching an active order. That meets the need to see “ready” without running a separate live-update service. Keep existing photos, use the providers’ own usage screens and reuse the existing nightly backup job with an encrypted destination outside the live database. No standby database or permanent test installation is proposed. A second copy that can actually be restored is essential.

**Essential:** consistent books on both devices, no duplicate charges, private customer records, genuine identity checks for sensitive staff actions, recoverable backups and no remaining reliance on Firebase.  
**Optional improvements:** preserve existing passwords if safe and worthwhile; otherwise arrange verified resets. Choosing resets must never change who owns a tab.  
**Deferred:** background notifications, favourites and extra analytics; production deployment is a separate decision. Online payments and delivery remain outside the product.

## Risks, limits and costs

- **Existing money may be missing.** First establish whether real tabs were ever recorded. If so, compare each customer’s history with receipts and counter books. An unexplained difference of even one paise stops the move. Only confirmed demo data may be replaced with a fresh start that you authorize.
- **Two staff may act on the same tab.** Rehearse simultaneous payments, repeated taps and a lost confirmation. If D1 cannot reliably yield one correct receipt, return for a database decision; the proposed fallback is Supabase Postgres, still behind the same shop service.
- **Accounts and shared devices need care.** Customers will sign in again; some may need an assisted reset. Never transfer a balance based on a matching name or email alone. Signing out must clear private saved copies. A disconnected phone cannot receive an immediate revocation, so agree which devices may keep an offline statement.
- **₹0/month backend target.** As a simple check, if all 300 counter customers opened the app once and each visit made 20 service requests, that would be 6,000 requests against the Worker’s 100,000/day free allowance. This is an example, not a traffic forecast: people can browse without visiting, refresh repeatedly or download large photos. Check a representative busy day against the free allowances for database use, photos, recovery email and backups before launch. Use smaller photos or fewer unnecessary refreshes before considering a paid plan. Vercel hosting is separate; Hobby does not cover commercial bakery use.
- **What an outage means at the counter.** A free allowance can run out, and the free sign-in service can pause after a week of inactivity. Show saved information as dated and stop app transactions rather than guessing a balance. The shop can keep numbered paper receipts during an interruption and reconcile them once before resuming digital entries. No automatic spending or second live set of books.
- **Location matters.** D1 can prefer Asia-Pacific but does not guarantee Mumbai or India. If India-only storage is mandatory, reconsider the choice before creating the live database.

## Review stages and what you need to prepare

| Stage | Outcome | Your part |
|---|---|---|
| 1. Establish the starting point | Identify the real books, agree the rules and test the riskiest assumptions using sample data. | **Now:** identify any real tabs, receipts or running system that may hold records. Preserve those before restarting it. A rough estimate of how many customers actually use the app or settle a tab is enough; no traffic study or new accounts. |
| 2. Establish the shared records | A restart loses nothing, and each person sees only what they may see. | The agent sets up free Cloudflare and Supabase development services when a check needs them. Step in only for a private sign-in, verification, extra consent or missing access. No paid trial or billing signup. |
| 3. Prove the counter workflow | Staff can approve a customer, complete an order, settle a tab and explain every amount on the receipt. | Confirm how the credit limit should work, including outstanding orders, and who may approve sensitive staff actions. |
| 4. Check both apps | Watch an order cross from an installed browser app to an Android test phone or emulator; check the same receipt and offline balance. | The agent drives both apps and tests an actual photo upload. A shop phone is needed only for a device-specific check that cannot be verified otherwise. |
| 5. Rehearse the move and recovery | Reconcile a copy, restore a backup into an empty system and demonstrate how to stop safely if anything disagrees. | **Before any later launch:** approve downtime, customer notice, reset support, backup custody and what interruption the shop can tolerate. Once new payments are recorded, switching back to old books without reconciling them is unsafe. |

**One existing issue needs attention independently of approval:** a setup script contains a fixed password for an account described in project notes as an administrator. Privately check whether it is active; if so, disable it or change its password and revoke its sessions. Do not run the script to check or send credentials in chat.

## Before execution or release

1. **Execution:** the direction has been approved for planning. The next decision is whether to authorize the [reviewed waves](master-plan.md). There is no separate account-setup wave; work starts with sample records. A failure of the money or location checks brings the database choice back to you.
2. **Operating limits:** is India-only storage mandatory? Can the counter use paper receipts during a short interruption? A nightly backup misses later digital payments too. Decide whether retained records can reconstruct both kinds of payment; verify that in rehearsal before release.
3. **Customer policy:** are assisted resets acceptable, and may personal phones keep dated statements offline? Identify any unresolved credit-limit rule before it affects orders.

**What counts as success:** use a phone and the counter browser. Place an order on one, complete it on the other, retry a payment after a lost connection and have two staff try to settle the same tab. There must be one correct receipt and matching balances after restart; another customer must not be able to read it. Restore a nightly copy and account for later receipts, down to the last paise. Check measured usage against the free budgets. Review evidence after risky tasks and each stage, correct failures and adjust the remaining plan; repeat the full counter journey at the end.

Engineering references: [evaluated migration draft](draft.md) · [prerequisites, timing and secure access](prerequisites.md).
