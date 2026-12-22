# App notifications and push delivery

**Scope:** one notification center inside the app plus Firebase Cloud Messaging
(FCM) push delivery to the customer's Android phone. This is not SMS, email or
WhatsApp. The feature is additive and does not alter existing business logic.
iOS code paths exist in the Flutter client and FCM payload, but iOS
push needs an APNs key and a physical/simulator check; **iOS is unverified**.

## How it works

### Storage and customer read state

Migration `apps/api/migrations/0004_notifications.sql` adds:

| Table | Purpose |
|---|---|
| `notifications` | Title, body, kind (`announcement` / `offer` / `festival`), audience (`all` / `customer`), optional `target_uid`, optional JSON deep link, creator, integer-ms timestamp. |
| `notification_reads` | One row per customer per opened notification (`notification_id`, `user_id`, `read_at`). Absence means unread, so read state is per customer. |
| `device_tokens` | One row per customer + stable install id (`device_id`), unique `token`, platform (`android` / `ios`), `last_seen_at`, status (`active` / `stale`). Tokens are never returned by the API or written to logs. |
| `notification_deliveries` | Per-device push outcome (`delivered`, `failed`, `skipped`), error code and attempt timestamp. Historical rows survive device unregistration. |

`apps/api/src/notifications.ts` owns row mapping, stable cursor pagination
(`created_at DESC, id DESC`), unread counting, admin counts and push-target
selection.

### API (`apps/api/src/routes.ts`)

All customer routes require a signed-in session and only act on that session's
own read state or device rows:

- `GET /api/v1/notifications?limit=&cursor=` — own feed (all-customer plus
  single-target notices), stable keyset pagination, `limit` 1–50.
- `GET /api/v1/notifications/unread-count` — `{ unreadCount }`.
- `POST /api/v1/notifications/:id/read` — idempotent single read; returns the
  authoritative unread count and original `readAt`.
- `POST /api/v1/notifications/read-all` — idempotent mark-all-read.
- `POST /api/v1/devices` — idempotent register/update by `(user, deviceId)`;
  a token owned by another account/device is moved instead of duplicated, and a
  stale row becomes active again.
- `DELETE /api/v1/devices/:deviceId` — unregister this device.

Admin routes require an admin session:

- `GET /api/v1/admin/notifications` — sent list with delivered / failed /
  skipped / total device counts.
- `POST /api/v1/admin/notifications` — compose and send to all active
  customers or one chosen customer. Validation limits title to 120 chars, body
  to 1000 chars, and deep-link ids to opaque ids (128 chars max). Reuses the
  existing `Idempotency-Key` + request-fingerprint replay pattern; limited to
  20 sends per 60 seconds per admin.

**Send ordering:** the notification row, idempotency receipt and audit row are
committed in one D1 batch **before** any FCM request. Only then are active
device targets selected and pushed. Stale tokens are not retried: they are
recorded as `skipped` / `token_stale` and remain skipped on later sends. A push
failure is recorded as `failed` per device and never removes the stored
notification. A customer with no registered device still sees the in-app row.
Concurrent OAuth exchanges for the service account are deduplicated.

### FCM HTTP v1 (`apps/api/src/fcm.ts`)

The Worker signs an RS256 service-account JWT with WebCrypto, exchanges it for a
cached OAuth access token and calls
`https://fcm.googleapis.com/v1/projects/<project>/messages:send`.

Message payload: notification `title`/`body`, routing data (`notificationId`,
`kind`, `screen`, optional `orderId` / `offerId` / `campaignId` / `customerUid`), Android high priority and
channel `mother_india_notifications`. No OTPs, sensitive account details, phone
numbers or tokens beyond the FCM target field are placed in the payload or
data.

### Chat message pushes

Migration `apps/api/migrations/0013_chat_push.sql` adds two private-delivery
tables, kept separate from broadcast `notifications` so chat pushes never
appear in the admin sent list or the customer notification center:

| Table | Purpose |
|---|---|
| `chat_push_outbox` | One row per new chat message id (`message_id` unique): recipient-side title/body preview, JSON link (`screen: "chat"`, plus `customerUid` for admin recipients), status (`pending` / `done`), attempts, `available_at` backoff and last error. Cascades when the message is pruned. |
| `chat_push_deliveries` | Per-device outcome (`delivered`, `failed`, `skipped`) for each outbox row, unique per `(outbox_id, device_token_id)`. |

`apps/api/src/chat_push.ts` handles queueing and delivery:

- A **customer message** queues a push to every active admin account's
  registered devices and deep-links to that customer's admin thread.
- An **admin reply** queues a push only for that customer's active devices and
  deep-links to the customer's own chat.
- `insertChatMessage` writes the message row and outbox row in one D1 batch.
  Replayed sends (`replayed: true`) and conflicting id reuse never create a
  second outbox row or push; the outbox insert also re-checks the stored message
  fields.
- After the send response, the routes trigger a best-effort delivery drain via
  `ExecutionContext.waitUntil`. The existing every-minute `scheduled` handler
  also drains pending rows, so deliveries still complete if the immediate run
  fails or is interrupted.
- Delivery mirrors the campaign outbox: at most 25 pending rows per pass, a
  short claim lease against overlapping drains, 6 attempts with exponential
  backoff (30 s doubling to 15 min), already-delivered devices skipped on retry,
  and FCM stale tokens marked `stale` (then recorded as `skipped` on a later
  attempt). A push outage never fails the chat message itself.
- Payloads contain a normalized preview (title max ~80 chars, body max 140) and
  opaque ids only; no phone numbers or tokens. Chat push `notificationId` is the
  chat message id, not a notification-center row.

The Flutter client routes `screen: "chat"` taps to `ChatPage()` for customers;
for admins it opens `ChatPage(admin: true, customerUid: ...)`, falling back to
the admin chat inbox when no `customerUid` is present. Chat taps do not call
the notification-center mark-read endpoint.

Stale-token classification (`UNREGISTERED`, sender mismatch, invalid
registration token) marks the device row stale; auth/rate-limit/5xx errors are
ordinary failures and do not mark the token stale.

### Web admin (`apps/web`)

`/admin/notifications` (nav label **Notify**) contains a composer — title, body,
kind, audience, customer picker, deep-link destination with conditional order
or offer id — and the sent list with delivered/failed/skipped/device counts.
Retrying an identical send reuses the same `Idempotency-Key`, so a dropped
response or retry after a server error cannot create a duplicate notification.

### Flutter app (`apps/mobile`)

- `lib/core/notifications.dart`: models, API backend, `NotificationsController`
  (feed, unread badge, mark one/all, permission request) and a `PushChannel`
  boundary so widget tests need no Firebase.
- `lib/core/push_service.dart`: Firebase initialisation, permission status,
  token registration after sign-in, `onTokenRefresh` registration (token
  rotation), foreground local banner via `flutter_local_notifications`, and
  background/terminated tap handling. Missing Firebase config only disables
  push; the in-app center still works. Firebase init and background handler are
  registered from `lib/main.dart`; sign-out calls the unregister hook before the
  session token is cleared.
- `lib/core/notification_navigation.dart`: routes a tapped notification to the
  notifications list, offers board, highlighted offer, orders list,
  highlighted order, live campaign, or chat thread (`appNavigatorKey` is
  attached to `MaterialApp`).
- `lib/features/customer/notifications_page.dart`: bell with unread badge and
  the notification center list. Opening a row marks it read; "Mark all read" is
  available while unread items exist; pagination loads more without duplicates.
- Permission is **not** requested on launch or sign-in. It is requested only
  when someone taps **Turn on** in the "Turn on phone alerts" card shown in
  the notification center when push is available and permission is not granted.
  The shared card (`lib/core/push_alerts_card.dart`) is also shown on the admin
  **Notifications** page as "Turn on shop alerts", so admin devices on Android
  13+ can grant permission and register their FCM token for customer chat
  pushes.
- Android manifest adds `POST_NOTIFICATIONS`, the default notification channel
  meta-data and a monochrome status icon (`ic_stat_notification`); Gradle enables
  core library desugaring required by `flutter_local_notifications`.
- iOS initialization options are present but have not been built or tested.

## Server secrets

FCM credentials live only in Worker secrets/environment, never in the repo:

- `FIREBASE_SERVICE_ACCOUNT_JSON` — the full service-account JSON, **or**
- `FIREBASE_CLIENT_EMAIL` + `FIREBASE_PRIVATE_KEY` (+ optional
  `FIREBASE_PROJECT_ID`; otherwise derived from the service-account email).

Local `apps/api/.dev.vars` (git-ignored) or `secrets/service-account.json`
loaded into env for `pnpm --dir apps/api dev`; deployed Worker via
`pnpm --dir apps/api exec wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON`.
See `secrets/README.md`. The mobile `google-services.json` is public Firebase
client configuration and is separate from the server service account.

## Verification (2026-12-19)

### Automated checks run

| Check | Result |
|---|---|
| `pnpm --dir apps/api test` | **21/21 passed** (4 files; 9 new notification tests in `src/notifications.test.ts`: send all, send one + authz/validation, pagination + idempotent read/mark-all, idempotent send retry + rate limit, token registration/rotation/unregister, partial push failure, stale-token skip, missing FCM config, no-device customer). |
| `pnpm --dir apps/api typecheck` | Passed. |
| `pnpm --dir apps/web test` | **58/58 passed** (14 files). |
| `pnpm --dir apps/web typecheck` / `lint` | Passed. |
| `pnpm --dir apps/web build` | Passed; `/admin/notifications` present in the route table. |
| `flutter analyze` (apps/mobile) | No issues. |
| `flutter test` (apps/mobile) | **65/65 passed**, including 7 new widget/controller tests in `test/notifications_test.dart` (badge count/cap/zero state, list open marks one read and routes deep link, mark all read, pagination dedupe, opt-in permission banner with and without existing notifications, banner hidden when push unavailable). |
| `flutter build apk --debug` (apps/mobile) | Built `build/app/outputs/flutter-apk/app-debug.apk`; `aapt2 dump permissions` shows `POST_NOTIFICATIONS` and `INTERNET`. (This workstation needed `JAVA_TOOL_OPTIONS=-Djava.net.preferIPv6Addresses=true` because IPv4 egress was unavailable; no repo change.) |
| D1 migration | Applied automatically by the API Vitest harness; **not applied to the remote `mother-india-dev` database** in this run. |

### Manual Android device check — BLOCKED

`adb devices -l` returned no attached devices, so the end-to-end device
acceptance could not be executed. Exact missing inputs:

1. An Android device with USB debugging attached (`adb devices` non-empty),
   ideally the previously used SM-M205F or another Android 13+ phone.
2. The Worker deployed with the migration applied
   (`pnpm --dir apps/api exec wrangler d1 migrations apply mother-india-dev --remote`)
   and FCM service-account secrets set for the deployed environment.
3. A Firebase Android app whose `google-services.json` matches the Firebase
   project that owns the service account and has Cloud Messaging enabled.

Checklist still to run on device:

- [ ] Admin sends from `/admin/notifications`; sent list shows delivered/failed counts.
- [ ] Customer app Home bell shows the unread badge without reopening the app.
- [ ] Opening the notification center shows the item; tapping it marks it read and decrements the badge; marking read twice is harmless.
- [ ] "Turn on phone alerts" appears in the notification center only after sign-in and asks for system notification permission when tapped.
- [ ] App in foreground: incoming push shows a local notification banner.
- [ ] App backgrounded: push arrives as a tray notification; tapping opens the app on the payload screen (offers/offer/orders/order/notifications).
- [ ] App swiped closed: push arrives; tapping launches the app on that screen.
- [ ] Device row appears in `device_tokens`; token rotation updates it; sign-out removes it and unregistering does not delete delivery history.
- [ ] With a customer that has no device, the notification still appears in-app and the admin sent list shows 0 devices.

### Known gaps

- Physical-device push delivery and tray/banner behaviour are unverified (blocked above).
- iOS/APNs push is unverified; APNs key/Apple developer setup is out of scope.
- The web admin notifications panel is covered by typecheck/lint/build only; no browser click-through was run in this session.
- Which Firebase service account to use for the deployed Worker is an owner-supplied secret decision; none was supplied in this environment.

## Chat push — local verification (2026-12-22)

- Added `0013_chat_push.sql`, `src/chat_push.ts`, `src/chat_push.test.ts`,
  route triggers in `apps/api/src/routes.ts`, and cron draining in
  `apps/api/src/index.ts`.
- API: `pnpm run typecheck` clean; `pnpm test` **7 files / 68 tests
  passed** (including 6 new tests in `src/chat_push.test.ts`: targeting,
  replay dedupe, payload shape, stale-token handling, retry limits, copy
  truncation, scheduled drain).
- Mobile: `flutter analyze lib test` clean; full `flutter test --concurrency=1`
  **183 passed, 4 skipped** (UPI-only). New coverage: 3 chat routing tests in
  `test/notification_navigation_test.dart`, chat push data parsing in
  `test/push_service_test.dart`, and the admin "Turn on shop alerts" opt-in in
  `test/admin_notifications_test.dart`. The shared card
  (`lib/core/push_alerts_card.dart`) is used by both the customer notification
  center and the admin Notifications page so admin devices can register tokens
  for customer-message pushes.
- **Deployed 2026-12-22:** migration `0013_chat_push.sql` was applied to the
  remote `mother-india-dev` D1 database (`chat_push_outbox` and
  `chat_push_deliveries` verified present), and the Worker was redeployed
  (version `7700805c-51a1-4b29-b62d-a8e6fe8c6e85`; `/api/v1/health` returned
  200). No real FCM push or real-device check has been run yet: no local
  Android device was attached to the workstation. End-to-end device
  verification still requires two signed-in accounts (customer + admin) or a
  remote device session, and is pending owner agreement on a remote device.
