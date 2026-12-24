import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/app.dart";
import "package:mother_india_mobile/core/app_update.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/notification_navigation.dart";

class _FakeInstaller implements AppUpdateInstaller {
  _FakeInstaller({required this.installed, this.downloadError});

  AppVersionInfo installed;
  Object? downloadError;
  int downloadCalls = 0;

  @override
  Future<AppVersionInfo> installedVersion() async => installed;

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<void> openInstallPermissionSettings() async {}

  @override
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress) async {
    downloadCalls++;
    onProgress(0.5);
    final error = downloadError;
    if (error != null) throw error;
  }
}

LatestAppVersion _latest() => LatestAppVersion(
      versionName: "0.3.9",
      versionCode: 12,
      apkUrl: Uri.parse("https://example.com/app-release.apk"),
      releaseUrl: Uri.parse("https://example.com/release"),
    );

const _oldInstalled = AppVersionInfo(versionName: "0.3.8", versionCode: 11);
const _newInstalled = AppVersionInfo(versionName: "0.3.9", versionCode: 12);
const _restoredCustomer = AuthUser(
  uid: "user-1",
  email: "customer@example.com",
  name: "Customer",
  token: "token-1",
  role: "regular",
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    authService.current.value = null;
    authService.ready.value = true;
  });

  tearDown(() {
    cancelNotificationRouteHold();
    contentRepository.reset();
    authService.current.value = null;
    authService.ready.value = true;
  });

  Future<void> pumpStartupApp(WidgetTester tester, AppUpdateController updates) async {
    await tester.pumpWidget(ProviderScope(child: MotherIndiaApp(updateController: updates)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    // Most startup-update tests launch signed out. Enter Shop hands the splash
    // off to sign-in; the update prompt follows one second later.
    if (find.text("Enter Shop").evaluate().isNotEmpty) {
      await tester.tap(find.text("Enter Shop"));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> resumeApp(WidgetTester tester) async {
    // Replicate the platform's full background/resume sequence; lifecycle
    // observers validate each intermediate state.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets("a restored launch shows the update modal after the three-second splash plus one second", (tester) async {
    authService.current.value = _restoredCustomer;
    final installer = _FakeInstaller(installed: _oldInstalled);
    final updates = AppUpdateController(
      fetchLatest: () async => _latest(),
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await tester.pumpWidget(ProviderScope(child: MotherIndiaApp(updateController: updates)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(updates.updateAvailable, isTrue);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);

    // The splash auto-enters after three seconds. Let its 320ms handoff
    // transition finish so the splash label is gone before checking the modal.
    await tester.pump(const Duration(milliseconds: 2900));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text("Entering into shop..."), findsNothing);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);

    // Still inside the extra one-second pause before the prompt appears.
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);

    // Advance through the one-second pause and let the dialog route settle.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
  });

  testWidgets("a pending update opens a modal on app entry and blocks dismissing it", (tester) async {
    final installer = _FakeInstaller(installed: _oldInstalled);
    var checks = 0;
    final updates = AppUpdateController(
      fetchLatest: () async {
        checks++;
        return _latest();
      },
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);

    expect(checks, 1);
    expect(updates.updateAvailable, isTrue);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
    expect(find.text("Update available"), findsOneWidget);
    expect(find.textContaining("0.3.9"), findsWidgets);
    expect(find.byKey(const Key("update-now")), findsOneWidget);
    expect(find.byKey(const Key("update-later")), findsOneWidget);
    expect(find.text("Later"), findsOneWidget);
    expect(find.text("Please update to continue using the shop."), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);

    await tester.tapAt(const Offset(4, 4));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
  });

  testWidgets("Later closes the update modal for this launch without forcing an update", (tester) async {
    final installer = _FakeInstaller(installed: _oldInstalled);
    final updates = AppUpdateController(
      fetchLatest: () async => _latest(),
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
    expect(find.byKey(const Key("update-later")), findsOneWidget);
    expect(find.text("You can keep using this version and update another time."), findsOneWidget);

    await tester.tap(find.byKey(const Key("update-later")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);
    expect(updates.updateAvailable, isTrue);
    expect(installer.downloadCalls, 0);
    expect(find.byKey(const ValueKey("auth")), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);

    await resumeApp(tester);
    expect(updates.updateAvailable, isTrue);
    expect(installer.downloadCalls, 0);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);
  });

  testWidgets("an up-to-date check shows no modal and resuming from recents does not check again", (tester) async {
    final installer = _FakeInstaller(installed: _newInstalled);
    var checks = 0;
    final updates = AppUpdateController(
      fetchLatest: () async {
        checks++;
        return _latest();
      },
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);
    expect(checks, 1);
    expect(updates.phase, AppUpdatePhase.upToDate);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);

    await resumeApp(tester);

    expect(checks, 1);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);
  });

  testWidgets("a failed update check fails quietly without a modal", (tester) async {
    final installer = _FakeInstaller(installed: _oldInstalled);
    final updates = AppUpdateController(
      fetchLatest: () async => throw StateError("offline"),
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);

    expect(updates.phase, AppUpdatePhase.error);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);
    expect(find.text("Update available"), findsNothing);
  });

  testWidgets("resuming with a pending update keeps one modal and does not recheck", (tester) async {
    final installer = _FakeInstaller(installed: _oldInstalled);
    var checks = 0;
    final updates = AppUpdateController(
      fetchLatest: () async {
        checks++;
        return _latest();
      },
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);

    await resumeApp(tester);

    expect(checks, 1);
    expect(updates.updateAvailable, isTrue);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
  });

  testWidgets("installing from the modal closes it once the new version is confirmed", (tester) async {
    final installer = _FakeInstaller(installed: _oldInstalled);
    final updates = AppUpdateController(
      fetchLatest: () async => _latest(),
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);

    await tester.tap(find.byKey(const Key("update-now")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(installer.downloadCalls, 1);
    expect(updates.awaitingInstall, isTrue);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);

    // The system installer replaced the package before the app returned.
    installer.installed = _newInstalled;
    await resumeApp(tester);

    expect(updates.phase, AppUpdatePhase.upToDate);
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);
  });

  testWidgets("a failed install keeps the modal open with the browser fallback", (tester) async {
    final installer = _FakeInstaller(
      installed: _oldInstalled,
      downloadError: PlatformException(code: "install_blocked"),
    );
    final updates = AppUpdateController(
      fetchLatest: () async => _latest(),
      installer: installer,
      openExternal: (_) async => true,
    );
    addTearDown(updates.dispose);

    await pumpStartupApp(tester, updates);
    await tester.tap(find.byKey(const Key("update-now")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
    expect(find.byKey(const Key("app-update-browser")), findsOneWidget);
    expect(find.textContaining("Android blocked the update"), findsOneWidget);
  });

  testWidgets("a deferred update modal appears again on the next fresh launch", (tester) async {
    final firstInstaller = _FakeInstaller(installed: _oldInstalled);
    final first = AppUpdateController(
      fetchLatest: () async => _latest(),
      installer: firstInstaller,
      openExternal: (_) async => true,
    );
    addTearDown(first.dispose);

    await pumpStartupApp(tester, first);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);

    await tester.tap(find.byKey(const Key("update-later")));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key("startup-update-dialog")), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    final secondInstaller = _FakeInstaller(installed: _oldInstalled);
    final second = AppUpdateController(
      fetchLatest: () async => _latest(),
      installer: secondInstaller,
      openExternal: (_) async => true,
    );
    addTearDown(second.dispose);

    await pumpStartupApp(tester, second);
    expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
  });
}
