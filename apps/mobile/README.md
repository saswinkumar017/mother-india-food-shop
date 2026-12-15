# Mother India — Android app

One Flutter application for guests, regular customers and full admin, selected by role. It consumes the same `/api/v1` contract as the web PWA; no business logic is duplicated here.

```bash
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787/api/v1
```

The Flutter SDK is not installed in this workspace, so these checks must be run on a machine with Flutter. `lib/core/api_client.dart` is the only place that knows the API base URL and demo role headers; replace the demo adapter with Firebase Auth + ID tokens for production.
