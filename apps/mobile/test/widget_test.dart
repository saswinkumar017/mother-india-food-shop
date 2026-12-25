import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/app.dart";
import "package:mother_india_mobile/core/app_update.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/floating_nav_bar.dart";
import "package:mother_india_mobile/core/notification_navigation.dart";
import "package:mother_india_mobile/core/notifications.dart";
import "package:mother_india_mobile/features/admin/admin_shell.dart";
import "package:mother_india_mobile/features/auth/auth_page.dart";
import "package:mother_india_mobile/features/customer/customer_shell.dart";
import "package:mother_india_mobile/features/customer/offers_page.dart";
import "package:mother_india_mobile/features/landing/entry_screen.dart";

const _customer = AuthUser(
  uid: "user-1",
  email: "customer@example.com",
  name: "Customer",
  token: "token-1",
  role: "regular",
);

const _admin = AuthUser(
  uid: "admin-1",
  email: "admin@example.com",
  name: "Admin",
  token: "token-a",
  role: "admin",
);

const _developer = AuthUser(
  uid: "developer-1",
  email: "saswinkumar17@gmail.com",
  name: "Developer",
  token: "token-d",
  role: "developer",
  apiUid: "dev-developer",
);

const _inactive = AuthUser(
  uid: "firebase-uid",
  email: "inactive@example.com",
  name: "Inactive",
  token: "token",
  role: "pending",
);

const _unknown = AuthUser(
  uid: "firebase-uid",
  email: "unknown@example.com",
  name: "Unknown",
  token: "token",
  role: "unknown",
);

class _CurrentInstaller implements AppUpdateInstaller {
  const _CurrentInstaller();

  @override
  Future<AppVersionInfo> installedVersion() async =>
      const AppVersionInfo(versionName: "0.3.9", versionCode: 12);

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<void> openInstallPermissionSettings() async {}

  @override
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress) async {}
}

AppUpdateController _upToDateController() => AppUpdateController(
      fetchLatest: () async => LatestAppVersion(
        versionName: "0.3.9",
        versionCode: 12,
        apkUrl: Uri.parse("https://example.com/app-release.apk"),
      ),
      installer: const _CurrentInstaller(),
      openExternal: (_) async => true,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
  });

  tearDown(() {
    cancelNotificationRouteHold();
    contentRepository.reset();
    authService.current.value = null;
    authService.ready.value = true;
  });

  Future<void> pumpApp(WidgetTester tester) async {
    final updates = _upToDateController();
    addTearDown(updates.dispose);
    await tester.pumpWidget(ProviderScope(child: MotherIndiaApp(updateController: updates)));
    await tester.pump();
    // Let the first cached/seed reads settle so no HTTP timeout timers remain.
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> enterShop(WidgetTester tester) async {
    await tester.tap(find.text("Enter Shop"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> waitForAutoEntry(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets("signed-out visitors see the entry splash with no app chrome", (tester) async {
    await pumpApp(tester);

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.byType(AuthPage), findsNothing);
    // The app itself is closed until authentication: no app navigation is shown.
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);
  });

  testWidgets("the splash opens the sign-in page", (tester) async {
    await pumpApp(tester);
    await enterShop(tester);

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.text("Welcome to the counter"), findsOneWidget);
    expect(find.text("Sign in"), findsWidgets);
    expect(find.text("Continue with Google"), findsOneWidget);
  });

  testWidgets("system back from the auth page returns to the shopfront entry screen", (tester) async {
    await pumpApp(tester);
    await enterShop(tester);
    expect(find.byType(AuthPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.byType(AuthPage), findsNothing);
  });

  testWidgets("a restored customer sees Entering into shop, then automatically enters the customer shell", (tester) async {
    authService.current.value = _customer;
    await pumpApp(tester);

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    expect(find.byType(CustomerShell), findsNothing);
    expect(find.byType(AuthPage), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);

    await tester.tap(find.text("Entering into shop..."));
    await tester.pump();
    expect(find.byType(EntryScreen), findsOneWidget);

    await waitForAutoEntry(tester);

    expect(find.byType(CustomerShell), findsOneWidget);
    expect(find.byType(EntryScreen), findsNothing);
    expect(find.byType(AuthPage), findsNothing);
  });

  testWidgets("a restored admin sees Entering into shop, then automatically enters the admin console", (tester) async {
    authService.current.value = _admin;
    await pumpApp(tester);

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    expect(find.byType(AdminShell), findsNothing);
    expect(find.byType(CustomerShell), findsNothing);

    await waitForAutoEntry(tester);

    expect(find.byType(AdminShell), findsOneWidget);
    expect(find.byType(EntryScreen), findsNothing);
    expect(find.byType(CustomerShell), findsNothing);
  });

  testWidgets("a restored developer enters the admin console and can switch between both views", (tester) async {
    authService.current.value = _developer;
    await pumpApp(tester);
    await waitForAutoEntry(tester);

    expect(find.byType(AdminShell), findsOneWidget);
    expect(find.byType(CustomerShell), findsNothing);
    final adminShell = tester.widget<AdminShell>(find.byType(AdminShell));
    adminShell.onCustomerView();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(CustomerShell), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);

    final customerShell = tester.widget<CustomerShell>(find.byType(CustomerShell));
    expect(customerShell.onAdminView, isNotNull);
    customerShell.onAdminView!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(AdminShell), findsOneWidget);
    expect(find.byType(CustomerShell), findsNothing);
  });

  testWidgets("an inactive account auto-opens the inactive-account gate after the splash", (tester) async {
    authService.current.value = _inactive;
    await pumpApp(tester);

    // The splash comes first even when a saved session is restored.
    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Account inactive"), findsNothing);

    await waitForAutoEntry(tester);

    expect(find.byType(EntryScreen), findsNothing);
    expect(find.text("Account inactive"), findsOneWidget);
    expect(find.text("Check again"), findsOneWidget);
    expect(find.text("Sign out"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);
    expect(find.text("Privilege card"), findsNothing);
  });

  testWidgets("an unconfirmed role auto-opens the access gate after the splash", (tester) async {
    authService.current.value = _unknown;
    await pumpApp(tester);
    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);

    await waitForAutoEntry(tester);

    expect(find.text("Access not confirmed"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);
  });

  testWidgets("a restoring session keeps Entering into shop and never offers Enter Shop", (tester) async {
    authService.ready.value = false;
    authService.current.value = _inactive;
    await pumpApp(tester);

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    expect(find.byKey(const ValueKey("startup-screen")), findsNothing);
    expect(find.text("Account inactive"), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);

    authService.ready.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    expect(find.text("Account inactive"), findsNothing);

    await waitForAutoEntry(tester);

    expect(find.byType(EntryScreen), findsNothing);
    expect(find.text("Account inactive"), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
  });

  testWidgets("a session restored after launch auto-enters once restore finishes", (tester) async {
    authService.ready.value = false;
    authService.current.value = null;
    await pumpApp(tester);
    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    expect(find.byType(AuthPage), findsNothing);

    authService.current.value = _customer;
    await tester.pump();
    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.byType(CustomerShell), findsNothing);

    authService.ready.value = true;
    await tester.pump();
    await waitForAutoEntry(tester);

    expect(find.byType(CustomerShell), findsOneWidget);
    expect(find.byType(AuthPage), findsNothing);
    expect(find.byType(EntryScreen), findsNothing);
  });

  testWidgets("a signed-out launch offers Enter Shop only after restore finishes", (tester) async {
    authService.ready.value = false;
    authService.current.value = null;
    await pumpApp(tester);

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    expect(find.byType(AuthPage), findsNothing);

    authService.ready.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.text("Entering into shop..."), findsNothing);
    expect(find.byType(AuthPage), findsNothing);

    await enterShop(tester);
    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byType(CustomerShell), findsNothing);
  });

  testWidgets("signing out returns to the signed-out shopfront entry screen", (tester) async {
    authService.current.value = _customer;
    await pumpApp(tester);
    await waitForAutoEntry(tester);
    expect(find.byType(CustomerShell), findsOneWidget);

    authService.current.value = null;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.byType(CustomerShell), findsNothing);
    expect(find.byType(AuthPage), findsNothing);

    await enterShop(tester);
    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byType(CustomerShell), findsNothing);
  });

  testWidgets("returning from the background does not replay the splash", (tester) async {
    authService.current.value = _customer;
    await pumpApp(tester);
    await waitForAutoEntry(tester);
    expect(find.byType(CustomerShell), findsOneWidget);
    expect(find.byType(EntryScreen), findsNothing);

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
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(CustomerShell), findsOneWidget);
    expect(find.byType(EntryScreen), findsNothing);
    expect(find.text("Enter Shop"), findsNothing);

    // Let the role refresh retry delays finish against the test HTTP stub.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets("a notification that launches the app waits behind the splash", (tester) async {
    authService.current.value = _customer;
    await pumpApp(tester);
    expect(find.byType(EntryScreen), findsOneWidget);

    openNotificationRoute(const NotificationLink(screen: "offers"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(EntryScreen), findsOneWidget);
    expect(find.byType(OffersPage), findsNothing);
    expect(find.byType(CustomerShell), findsNothing);

    await waitForAutoEntry(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CustomerShell, skipOffstage: false), findsOneWidget);
    expect(find.byType(OffersPage), findsOneWidget);
  });

  testWidgets("notification taps while the shop is open route directly without the splash", (tester) async {
    authService.current.value = _customer;
    await pumpApp(tester);
    await waitForAutoEntry(tester);
    expect(find.byType(CustomerShell), findsOneWidget);

    openNotificationRoute(const NotificationLink(screen: "offers"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(OffersPage), findsOneWidget);
    expect(find.byType(EntryScreen), findsNothing);
  });
}
