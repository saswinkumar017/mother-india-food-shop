import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "app.dart";
import "core/auth_service.dart";
import "core/firebase_config.dart";
import "core/notification_navigation.dart";
import "core/notifications.dart";
import "core/preferences.dart";
import "core/push_service.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadPreferences();
  await initFirebase();
  await authService.init();
  // Push starts after auth is restored so a tap that launched the app can be
  // routed immediately. Missing Firebase config only disables push; the in-app
  // notification center keeps working.
  await pushService.init();
  notificationsController.attachPush(pushService);
  authService.beforeSignOut = pushService.unregisterDevice;
  pushService.setOpenLinkHandler(openNotificationRoute);
  notificationsController.bindAuth();
  runApp(const ProviderScope(child: MotherIndiaApp()));
}
