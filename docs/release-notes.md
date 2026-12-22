# Mother India Food Shop — Android

A family counter for sweets, halwa, savouries and hot bakery — now in your pocket.

## What's in this release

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
  "Install unknown apps" setting.
- Google Sign-In works in the release-signed Android app again.
- A shopfront landing page for signed-out visitors; the app opens only after
  Firebase authentication.
- Email/password sign-up, sign-in, password reset and Google Sign-In.
- A customer shell with Home, Menu, Orders and Profile, plus a notification
  center with an unread bell badge.
- Phone alerts on Android (Firebase Cloud Messaging), turned on from the
  notification center.
- In-app customer and shop chat, so customers can ask questions and preorders
  can be coordinated without leaving the app.
- A separate administrator console with Dashboard, Orders, Catalogue and a
  tools tab for offers, customers, campaigns, notifications, chat and shop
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
Public content is cached on the device, so the menu stays browsable offline.

## Support

Call the shop or use the in-app "Visit" page for the current phone number and
address.
