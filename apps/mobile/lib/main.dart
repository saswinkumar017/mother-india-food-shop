import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "app.dart";
import "core/auth_service.dart";
import "core/firebase_config.dart";
import "core/notification_navigation.dart";
import "core/notifications.dart";
import "core/preferences.dart";
import "core/push_service.dart";
import "core/splash_artwork_cache.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Paint the branded startup screen immediately; preferences, Firebase, the
  // restored session and push finish behind it instead of holding the first
  // frame (and the OS splash) until the network role lookup returns.
  authService.ready.value = false;
  // Close the gap before RootGate mounts: an initial notification tap must not
  // open over the entry splash while startup is still running.
  holdNotificationRoutesForLaunch();
  runApp(const ProviderScope(child: MotherIndiaApp()));
  try {
    await _bootstrap();
  } catch (error) {
    debugPrint("Startup failed: $error");
    authService.ready.value = true;
  }
}

Future<void> _bootstrap() async {
  // Warm the cached festival artwork alongside local prefs; the entry screen
  // listens for it, so offline splash rendering never waits on the network.
  unawaited(splashArtworkCache.init());
  await Future.wait([loadPreferences(), initFirebase()]);
  authService.beforeSignOut = pushService.unregisterDevice;
  // Push initializes alongside session restore. An initial notification tap is
  // held as pending until the auth-aware handler is wired below, so routing
  // still waits for the restored role.
  final authReady = authService.init();
  final pushReady = pushService.init().catchError((Object error) {
    debugPrint("Push startup failed: $error");
  });
  try {
    await authReady;
  } catch (error) {
    debugPrint("Session restore failed: $error");
  }
  notificationsController.bindAuth();
  unawaited(pushReady.then((_) {
    notificationsController.attachPush(pushService);
    pushService.setOpenLinkHandler(openNotificationRoute);
  }));
}
