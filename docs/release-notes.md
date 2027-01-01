# Mother India Food Shop — Android

A family counter for sweets, halwa, savouries and hot bakery — now in your pocket.

## What's in this release

- **Email code verification** for password sign-ins: after the password step, a six-digit code is sent to the account email. The server now requires a verified email grant on every password-session API request, so a password token alone can no longer reach customer, admin or developer endpoints. Google sign-in is unchanged.

- New **New Year 2027 Midnight & Gold** campaign in the customer app: an animated teal-and-gold cracker splash screen, a celebration pop-up that scatters stardust wherever you tap, and a dedicated Midnight & Gold Home screen with the warm greeting, Explore the counter card, fresh-through-the-day note, quick actions and Today's picks. The regular shop layout ships unchanged and returns the moment the campaign is unpublished.
- The built-in New Year campaign is publish-only from Admin -> Campaigns: one Publish / Unpublish toggle switches the customer experience, with no editing needed.
- Customer **Orders** now open a detailed bottom sheet with the order status, pickup time, progress timeline, kitchen note, itemised total and payment/help actions.
- Opening **Notifications** from the Home bell is now reliable and keeps the unread badge in sync.

- Changing the shop UPI ID or other **Shop settings** now reaches every customer screen immediately — Visit, Orders, order confirmation, and push-triggered refreshes. Saved details are persisted on the device so a cold launch shows the updated UPI ID too.
- The website now loads shop details fresh for every request, without the previous revalidation delay or service-worker cache, so updated contact and UPI details appear for web visitors right away.
- Admin accounts keep the admin role. Signing in no longer changes an account's role automatically.
- Admin **Catalogue** alignment fixed: the add-product button sits above the floating navigation bar, availability chips stay aligned, and the product editor has cleaner field spacing.
- New **Developer** role for managing the shop from the Android app. Developer accounts can open the admin console, switch to the customer view and return to admin, and see a DEVELOPER badge on Profile and in the admin More tab. Accounts keep the role assigned to them; signing in never changes an account's role.
- Developer **Customers** tools now show a distinct Developer label and protect admin, developer and your own account from deactivation, role changes or removal. Added **Remove account** for customers without preorder history; accounts with past preorders stay on record.
- New developer **Cloudflare usage** screen: today's app-tracked API requests against the 100,000/day free allowance, remaining requests and progress, plus documented Worker CPU, D1 read/write and storage limits. A note clarifies that Cloudflare's dashboard remains authoritative for account-wide usage.
- Customer **Orders** refreshed with an at-a-glance overview and clearer order cards showing pickup, items, total and pay-at-pickup guidance. The order detail sheet offers **Open UPI app** prefilled with the shop UPI ID, order total and order reference for active orders (placed, confirmed or ready), with copy fallback and WhatsApp support; completed, cancelled and rejected orders no longer show a payment action.
- Order confirmation redesigned with a confirmed badge, pickup details, itemised total, counter reminder and direct UPI payment action when a UPI ID is configured.
- Menu item tap now opens the product sheet with the product name clearly shown above the photo. Adding an item shows an inline confirmation above the menu with its full name, **View basket** and dismiss action instead of a bottom snackbar covering the grid.
- Admin and developer chat push notifications now reach both roles; generic customer management validates role changes and protects privileged accounts on the API.
- Fixed the UPI button showing "No UPI app was found" when a UPI app is installed: it now opens the UPI app directly and only falls back to copying the UPI ID when the link cannot be opened.
- After placing a preorder, the UPI button opens your UPI app with the shop's UPI ID, that order's total and its reference already filled in. The amount stays visible on the order screen, and the copyable UPI ID fallback is still there if no UPI app is found.
- The update prompt now offers **Later** so updating is never forced: you can keep using the current version, while every fresh launch still shows the prompt after the splash. Accidental back or outside taps cannot dismiss it.
- Admin order details now open WhatsApp to the **customer** rather than the shop, hidden when the customer's number is unavailable. Shop settings save reliably even while placeholder contact numbers remain—the preview still flags them and keeps customer Call and WhatsApp actions hidden.
- The customer Menu basket button now floats clearly above the bottom navigation bar instead of hiding behind it.
- The update prompt now waits until one second after the splash screen hands off to the shop, so it no longer interrupts the launch animation.
- Admin **Orders** is now a full preorder queue: a summary of open orders and today's pickups, status filters with counts, search by customer, phone, order code or item, clearer order cards, and an order detail sheet with a progress timeline, itemised totals, kitchen note and a WhatsApp shortcut. Confirming, marking ready, completing and cancelling preorders keep the same flow.
- Festival campaigns now open offline: cached campaign metadata no longer expires, and uploaded splash artwork is saved on the device so the festival entry screen renders on a cold launch without internet.
- Saved signed-in customers and admins restore from the device on an offline launch, including their role and cached shop content. A failed server lookup keeps the last confirmed role instead of downgrading the account, and only server-dependent actions show an offline message.
- Chat now opens as a full-screen conversation from the bottom bar, with its own back button and no bottom navigation over the conversation.
- Admin chat now lives in the admin bottom navigation as its own **Chat** tab, so all incoming customer conversations are one tap away with unread badges and latest-message previews. Admins can give any customer a private nickname that appears in the inbox and chat thread so regulars are easy to recognise; customers never see it.
- A refreshed floating bottom tab bar with a compact selected-tab highlight, a softer glass surface, centered layout on wider screens, and consistent bottom clearance on the menu, orders and profile pages so content no longer slips beneath the bar.
- Shop settings now validates phone and WhatsApp formats, flags placeholder
  numbers that would hide customer actions, and shows a live "What customers
  see" preview of the Visit page and preorder payment details.
- The Visit page shows Open now / Closed now for daily hours, hides the Call
  button when no real phone is published, adds Copy address and Copy UPI ID,
  and falls back to an address map search when no map link is usable.
- In-app updates now use Android's PackageInstaller session: one system update
  prompt, no "Open with" chooser, and the app is replaced in place so the
  Firebase session, orders and preferences stay on the phone. The system
  confirmation is launched reliably, the download is verified as an APK, old
  download files are cleared, and the update continues automatically after the
  "Install unknown apps" setting. The update card follows the Android install
  prompt, then confirms the installed version on return and keeps Update now
  and a browser download available if the install is cancelled or blocked.
- Release builds must be signed with the Mother India release key, so every
  published APK can update the previous one in place.
- Every cold launch opens on the branded entry splash, including when a saved
  signed-in session is restored. Signed-out visitors see **Enter Shop** to sign
  in, while restored customers and admins see **Entering into shop...** and are
  taken into their shell automatically after about three seconds. Returning
  from the background, switching pages or receiving a notification while the
  app is already open never replays the splash; launch notifications wait behind
  the splash until you enter the shop.
- Fresh app entries check for a pending release once and show the
  **Update available** modal one second after the splash hands off while a
  newer build is installed. The modal offers **Later** so updating is never
  forced, has no persistent remind-later or don't-show-again action, and
  returning from recents never replays it.
- Admins can now turn on a campaign **Offer popup** in the campaign editor.
  The popup reuses the campaign's banner headline, message, photo and button
  and appears to customers on each fresh app entry. After three displays it
  adds a **Don't show again** action that hides that campaign's popup on future
  launches. A pending update modal always takes priority over the campaign
  popup, and neither replays when resuming from recents.
- Faster startup and screens: preferences, Firebase and the saved session
  restore in parallel while the splash is visible; menu and prices, and
  campaign and shop settings, load together instead of one after another.
  Inactive menu tabs wait until opened, and order details load in batches.
- Public catalogue reads skip the signed-in token and reuse last good content
  during a failed refresh, so the menu stays responsive on slow connections
  and offline.
- Product photos were recompressed without changing dimensions or visible
  quality, and unused landing artwork was removed to shrink the download.
- The website also loads faster with lighter images and fewer unused scripts.
- Google Sign-In works in the release-signed Android app again.
- A shopfront splash and landing page for signed-out visitors; the app opens
  only after entering the shop and Firebase authentication.
- Email/password sign-up, sign-in, password reset and Google Sign-In.
- A customer shell with Home, Menu, Orders and Profile, plus a notification
  center with an unread bell badge.
- Phone alerts on Android (Firebase Cloud Messaging), turned on from the
  notification center.
- In-app customer and shop chat, so customers can ask questions and preorders
  can be coordinated without leaving the app.
- A separate administrator console with Dashboard, Orders, Catalogue, Chat
  and a More tab for offers, customers, campaigns, notifications and shop
  settings. The audit trail screen has been removed from the admin console.
- Shop settings with the six customer-facing fields grouped under Shop details
  and Visit & payment: shop name, phone, WhatsApp number, address, opening
  hours and optional UPI ID.
- Preorders with pickup slots, basket gestures and server-set prices. Every
  customer sees the same menu, prices and offers and pays at the counter.
- Offers and festival campaigns, Tamil/English product names, shop hours and
  directions.
- In-app update card in Profile and Shop settings: green when the app is on the
  latest version, red with an Update now button when a newer APK is available.
- Offline-friendly catalogue with bundled product photography.

## Before installing

The app needs an internet connection for sign-in, orders and notifications.
Saved sessions, the menu and festival splash artwork are cached on the device,
so returning customers can open the shop and browse offline; server-dependent
actions show an offline message.

## Support

Call the shop or use the in-app "Visit" page for the current phone number and
address.
