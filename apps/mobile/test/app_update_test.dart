import "dart:convert";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/app_update.dart";
import "package:mother_india_mobile/core/app_update_card.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/local_cache.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/admin_pages.dart";
import "package:mother_india_mobile/features/customer/profile_page.dart";
import "package:shared_preferences/shared_preferences.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _FakeInstaller implements AppUpdateInstaller {
  _FakeInstaller({
    this.installed = const AppVersionInfo(versionName: "0.1.0", versionCode: 1),
    this.allowed = true,
    this.failDownload = false,
    this.nextInstalled,
  });

  AppVersionInfo installed;
  bool allowed;
  bool failDownload;
  Object? downloadError;
  AppVersionInfo? nextInstalled;
  int permissionOpens = 0;
  int downloads = 0;
  LatestAppVersion? downloaded;

  @override
  Future<AppVersionInfo> installedVersion() async => installed;

  @override
  Future<bool> canInstallPackages() async => allowed;

  @override
  Future<void> openInstallPermissionSettings() async {
    permissionOpens++;
  }

  @override
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress) async {
    downloads++;
    downloaded = latest;
    onProgress(0.5);
    if (failDownload) throw StateError("network dropped");
    if (downloadError != null) throw downloadError!;
    if (nextInstalled != null) installed = nextInstalled!;
    onProgress(1.0);
  }
}

class _FakeInstallerWithReadFailure extends _FakeInstaller {
  bool failReads = false;

  @override
  Future<AppVersionInfo> installedVersion() async {
    if (failReads) throw StateError("package manager unavailable");
    return super.installedVersion();
  }
}

final _latest = LatestAppVersion(
  versionName: "0.2.0",
  versionCode: 2,
  apkUrl: Uri.parse("https://github.com/saswinkumar017/mother-india-food-shop/releases/latest/download/app-release.apk"),
  releaseUrl: Uri.parse("https://github.com/saswinkumar017/mother-india-food-shop/releases/latest"),
);

const _customer = AuthUser(
  uid: "user-regular",
  email: "customer@example.com",
  name: "Customer",
  token: "token",
  role: "regular",
  apiUid: "dev-regular-a",
);

const _shopSettings = <String, dynamic>{
  "name": "Mother India Food Shop",
  "phone": "+91 86678 34495",
  "address": "Main Road",
  "hours": "Daily, 8:00 AM - 9:00 PM",
  "whatsappNumber": "+918667834495",
  "upiId": "shop@okaxis",
  "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
  "appDownloadUrl": "/app",
  "defaultTheme": {
    "primary": "#7e1d2d",
    "accent": "#d99a1e",
    "surface": "#fbf3e3",
    "onSurface": "#2a1a13",
  },
};

void main() {
  group("LatestAppVersion.fromJson", () {
    test("parses the release payload and requires an HTTPS APK URL", () {
      final parsed = LatestAppVersion.fromJson({
        "versionName": "0.2.0",
        "versionCode": 2,
        "apkUrl": "https://example.com/app-release.apk",
        "releaseUrl": "https://example.com/releases/v0.2.0",
      });
      expect(parsed.versionName, "0.2.0");
      expect(parsed.versionCode, 2);
      expect(parsed.apkUrl.toString(), "https://example.com/app-release.apk");
      expect(parsed.releaseUrl.toString(), "https://example.com/releases/v0.2.0");

      expect(
        () => LatestAppVersion.fromJson({
          "versionName": "0.2.0",
          "versionCode": 2,
          "apkUrl": "http://example.com/app-release.apk",
        }),
        throwsFormatException,
      );
      expect(
        () => LatestAppVersion.fromJson({"versionName": "0.2.0", "versionCode": 0, "apkUrl": "https://example.com/app.apk"}),
        throwsFormatException,
      );
    });
  });

  group("AppUpdateController", () {
    test("reports up to date when the installed build is the latest", () async {
      final installer = _FakeInstaller(
        installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2),
      );
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      await controller.check();
      expect(controller.phase, AppUpdatePhase.upToDate);
      expect(controller.upToDate, isTrue);
      expect(controller.installed?.versionName, "0.2.0");
      expect(controller.latest?.versionName, "0.2.0");
    });

    test("treats a build ahead of the published release as up to date", () async {
      final installer = _FakeInstaller(
        installed: const AppVersionInfo(versionName: "0.3.0", versionCode: 3),
      );
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      await controller.check();
      expect(controller.phase, AppUpdatePhase.upToDate);
    });

    test("flags an older installed build as update available", () async {
      final installer = _FakeInstaller();
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      await controller.check();
      expect(controller.phase, AppUpdatePhase.updateAvailable);
      expect(controller.updateAvailable, isTrue);
    });

    test("keeps the installed version visible when the release lookup fails", () async {
      final installer = _FakeInstaller();
      final controller = AppUpdateController(
        installer: installer,
        fetchLatest: () async => throw StateError("offline"),
      );
      await controller.check();
      expect(controller.phase, AppUpdatePhase.error);
      expect(controller.installed?.versionName, "0.1.0");
      expect(controller.errorMessage, contains("Couldn't check for updates"));
    });

    test("downloads and opens the installer prompt when installs are allowed", () async {
      final installer = _FakeInstaller();
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      await controller.check();
      await controller.update();
      expect(installer.permissionOpens, 0);
      expect(installer.downloads, 1);
      expect(installer.downloaded?.versionCode, 2);
      expect(controller.updating, isFalse);
      expect(controller.notice, contains("Install prompt opened"));
      expect(controller.canOpenDownloadPage, isFalse);
    });

    test("opens unknown-apps settings first and retries once allowed", () async {
      final installer = _FakeInstaller(allowed: false);
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      await controller.check();
      await controller.update();
      expect(installer.permissionOpens, 1);
      expect(installer.downloads, 0);
      expect(controller.notice, contains("Allow installs from Mother India"));
      expect(controller.phase, AppUpdatePhase.updateAvailable);

      installer.allowed = true;
      await controller.update();
      expect(installer.downloads, 1);
      expect(controller.notice, contains("Install prompt opened"));
    });

    test("continues automatically after returning from install settings with permission granted", () async {
      final installer = _FakeInstaller(allowed: false);
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      await controller.check();
      await controller.update();
      expect(controller.waitingForPermission, isTrue);
      expect(installer.downloads, 0);

      await controller.onAppResumed();
      expect(installer.downloads, 0);
      expect(controller.waitingForPermission, isTrue);

      installer.allowed = true;
      await controller.onAppResumed();
      expect(controller.waitingForPermission, isFalse);
      expect(installer.downloads, 1);
      expect(controller.notice, contains("Install prompt opened"));
    });

    test("offers the browser download when the in-app update fails", () async {
      final installer = _FakeInstaller(failDownload: true);
      final opened = <Uri>[];
      final controller = AppUpdateController(
        installer: installer,
        fetchLatest: () async => _latest,
        openExternal: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      await controller.check();
      await controller.update();
      expect(controller.canOpenDownloadPage, isTrue);
      expect(controller.notice, contains("browser"));
      expect(await controller.openDownloadPage(), isTrue);
      expect(opened, [_latest.apkUrl]);
      expect(controller.notice, contains("Download the latest APK"));
    });

    test("maps PackageInstaller failures to safe notices with browser fallback", () async {
      final cases = <String, ({String notice, bool fallback})>{
        "install_permission": (notice: "Allow installs from Mother India", fallback: false),
        "install_blocked": (notice: "Android blocked the update", fallback: true),
        "install_aborted": (notice: "Update was cancelled", fallback: true),
        "install_prompt_timeout": (notice: "Android didn't show the install prompt", fallback: true),
        "install_invalid": (notice: "downloaded update is damaged", fallback: true),
        "install_conflict": (notice: "already being installed", fallback: true),
        "install_storage": (notice: "Not enough storage", fallback: true),
        "install_incompatible": (notice: "isn't compatible with this phone", fallback: true),
        "install_timeout": (notice: "Android installer timed out", fallback: true),
        "install_failed": (notice: "Download it in your browser instead", fallback: true),
      };
      for (final entry in cases.entries) {
        final installer = _FakeInstaller()
          ..downloadError = PlatformException(
            code: entry.key,
            message: entry.key == "install_failed" ? "Android did not provide an install confirmation." : null,
          );
        final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
        addTearDown(controller.dispose);
        await controller.check();
        await controller.update();
        expect(installer.downloads, 1, reason: entry.key);
        expect(controller.updating, isFalse, reason: entry.key);
        expect(controller.awaitingInstall, isFalse, reason: entry.key);
        expect(controller.notice, contains(entry.value.notice), reason: entry.key);
        expect(controller.canOpenDownloadPage, entry.value.fallback, reason: entry.key);
        expect(controller.phase, AppUpdatePhase.updateAvailable, reason: entry.key);
      }
    });

    test("on resume after a cancelled install clears await state and keeps Update now available", () async {
      final installer = _FakeInstaller();
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      addTearDown(controller.dispose);
      await controller.check();
      await controller.update();
      expect(controller.awaitingInstall, isTrue);
      expect(controller.notice, contains("Install prompt opened"));
      expect(controller.canOpenDownloadPage, isFalse);

      await controller.onAppResumed();
      expect(controller.awaitingInstall, isFalse);
      expect(controller.phase, AppUpdatePhase.updateAvailable);
      expect(controller.notice, contains("wasn't installed"));
      expect(controller.canOpenDownloadPage, isTrue);

      await controller.update();
      expect(installer.downloads, 2);
      expect(controller.notice, contains("Install prompt opened"));
      expect(controller.awaitingInstall, isTrue);
    });

    test("on resume after a successful in-place update marks the app up to date", () async {
      final installer = _FakeInstaller(
        nextInstalled: const AppVersionInfo(versionName: "0.2.0", versionCode: 2),
      );
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      addTearDown(controller.dispose);
      await controller.check();
      await controller.update();
      expect(controller.awaitingInstall, isTrue);
      expect(installer.installed.versionCode, 2);

      await controller.onAppResumed();
      expect(controller.awaitingInstall, isFalse);
      expect(controller.phase, AppUpdatePhase.upToDate);
      expect(controller.installed?.versionName, "0.2.0");
      expect(controller.notice, contains("Updated to 0.2.0"));
      expect(controller.notice, contains("still signed in"));
      expect(controller.canOpenDownloadPage, isFalse);
    });

    test("on resume reports when the installed version cannot be verified", () async {
      final installer = _FakeInstallerWithReadFailure();
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      addTearDown(controller.dispose);
      await controller.check();
      await controller.update();
      expect(controller.awaitingInstall, isTrue);

      installer.failReads = true;
      await controller.onAppResumed();
      expect(controller.awaitingInstall, isFalse);
      expect(controller.phase, AppUpdatePhase.updateAvailable);
      expect(controller.notice, contains("Couldn't confirm the update"));
      expect(controller.canOpenDownloadPage, isTrue);
    });
  });

  group("AppUpdateCard", () {
    testWidgets("shows a green latest card when installed matches latest", (tester) async {
      final controller = AppUpdateController(
        installer: _FakeInstaller(installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2)),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AppUpdateCard(controller: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key("app-update-latest")), findsOneWidget);
      expect(find.text("You're on the latest version"), findsOneWidget);
      final title = tester.widget<Text>(find.text("You're on the latest version"));
      expect(title.style?.color, leaf);
      expect(find.byKey(const Key("app-update-available")), findsNothing);
    });

    testWidgets("shows a red update card and runs the update from Update now", (tester) async {
      final installer = _FakeInstaller();
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AppUpdateCard(controller: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key("app-update-available")), findsOneWidget);
      final title = tester.widget<Text>(find.text("Update available"));
      expect(title.style?.color, brand);
      expect(find.textContaining("You have version 0.1.0"), findsOneWidget);
      expect(find.textContaining("0.2.0 is ready to install"), findsOneWidget);

      await tester.tap(find.byKey(const Key("update-now")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(installer.downloads, 1);
      expect(find.textContaining("Install prompt opened"), findsOneWidget);
    });

    testWidgets("Check again re-reads the installed version and refreshes status", (tester) async {
      final installer = _FakeInstaller();
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AppUpdateCard(controller: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key("app-update-available")), findsOneWidget);

      installer.installed = const AppVersionInfo(versionName: "0.2.0", versionCode: 2);
      await tester.tap(find.byKey(const Key("check-for-updates")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key("app-update-latest")), findsOneWidget);
    });

    testWidgets("shows the updated notice on the latest card after an in-place update", (tester) async {
      final installer = _FakeInstaller(
        nextInstalled: const AppVersionInfo(versionName: "0.2.0", versionCode: 2),
      );
      final controller = AppUpdateController(installer: installer, fetchLatest: () async => _latest);
      addTearDown(controller.dispose);
      await controller.check();
      await controller.update();
      await controller.onAppResumed();

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AppUpdateCard(controller: controller)),
      ));
      await tester.pump();

      expect(find.byKey(const Key("app-update-latest")), findsOneWidget);
      expect(find.textContaining("Updated to 0.2.0"), findsOneWidget);
      expect(find.textContaining("still signed in"), findsOneWidget);
      expect(find.byKey(const Key("app-update-available")), findsNothing);
    });
  });

  group("Settings integration", () {
    late HttpClientAdapter originalAdapter;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await localCache.clearAll();
      contentRepository.reset();
      originalAdapter = apiClient.dio.httpClientAdapter;
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        if (options.path == "/admin/settings") {
          return _json(_shopSettings);
        }
        return _json({});
      });
    });

    tearDown(() {
      apiClient.dio.httpClientAdapter = originalAdapter;
      contentRepository.reset();
      authService.current.value = null;
    });

    testWidgets("customer Profile shows the update card and installed version", (tester) async {
      authService.current.value = _customer;
      final controller = AppUpdateController(
        installer: _FakeInstaller(),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: ProfilePage(
          onOpenOrders: () {},
          onOpenOffers: () {},
          onOpenVisit: () {},
          updateController: controller,
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key("app-update-available")), findsOneWidget);
      expect(find.text("Update available"), findsOneWidget);

      await tester.scrollUntilVisible(find.text("About Mother India"), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text("Version 0.1.0"), findsOneWidget);
    });

    testWidgets("admin Shop settings shows the same update card", (tester) async {
      final controller = AppUpdateController(
        installer: _FakeInstaller(installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2)),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AdminSettingsPage(updateController: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key("app-update-latest")), findsOneWidget);
      expect(find.text("You're on the latest version"), findsOneWidget);
      expect(find.text("Shop name"), findsOneWidget);
      expect(find.text("Shop details"), findsOneWidget);
      expect(find.text("Visit & payment"), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(6));
      expect(find.text("Map URL"), findsNothing);
      expect(find.text("App download URL"), findsNothing);
    });

    testWidgets("admin Shop settings saves the six fields and keeps hidden settings", (tester) async {
      final requests = <RequestOptions>[];
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        requests.add(options);
        if (options.path == "/admin/settings" && options.method == "GET") {
          return _json(_shopSettings);
        }
        if (options.path == "/admin/settings/shop" && options.method == "PATCH") {
          return _json({"settings": Map<String, dynamic>.from(options.data as Map)});
        }
        return _json({});
      });
      final controller = AppUpdateController(
        installer: _FakeInstaller(installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2)),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AdminSettingsPage(updateController: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.enterText(find.byKey(const ValueKey("settings-name")), "  Mother India Foods  ");
      await tester.ensureVisible(find.byKey(const ValueKey("settings-upi")));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey("settings-upi")), " fresh@okaxis ");
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      // Let the text field's caret-reveal scroll animation finish before
      // revealing Save, otherwise that animation can scroll back and hide it.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.byKey(const ValueKey("save-settings")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("save-settings")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final patch = requests.where((request) => request.path == "/admin/settings/shop" && request.method == "PATCH").toList();
      expect(patch, hasLength(1));
      final body = Map<String, dynamic>.from(patch.single.data as Map);
      expect(body["name"], "Mother India Foods");
      expect(body["phone"], "+91 86678 34495");
      expect(body["whatsappNumber"], "+918667834495");
      expect(body["address"], "Main Road");
      expect(body["hours"], "Daily, 8:00 AM - 9:00 PM");
      expect(body["upiId"], "fresh@okaxis");
      expect(body["mapUrl"], _shopSettings["mapUrl"]);
      expect(body["appDownloadUrl"], _shopSettings["appDownloadUrl"]);
      expect(body["defaultTheme"], _shopSettings["defaultTheme"]);
      expect(find.text("Settings saved."), findsOneWidget);
      // The shared shop copy updates immediately for the customer screens.
      final savedShop = await contentRepository.shop();
      expect(savedShop.name, "Mother India Foods");
      expect(savedShop.upiId, "fresh@okaxis");
    });

    testWidgets("admin Shop settings saves placeholder contacts while flagging them in the preview", (tester) async {
      final placeholderSettings = <String, dynamic>{
        ..._shopSettings,
        "phone": "+91 431 000 0000",
        "whatsappNumber": "914310000000",
      };
      final requests = <RequestOptions>[];
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        requests.add(options);
        if (options.path == "/admin/settings" && options.method == "GET") {
          return _json(placeholderSettings);
        }
        if (options.path == "/admin/settings/shop" && options.method == "PATCH") {
          return _json({"settings": Map<String, dynamic>.from(options.data as Map)});
        }
        return _json({});
      });
      final controller = AppUpdateController(
        installer: _FakeInstaller(installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2)),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AdminSettingsPage(updateController: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey("settings-preview")),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();

      expect(find.text("What customers see"), findsOneWidget);
      expect(find.text("Placeholder — replace it"), findsNWidgets(2));
      expect(find.textContaining("The Call button is hidden on Visit"), findsOneWidget);
      expect(find.textContaining("The WhatsApp button is hidden on Visit"), findsOneWidget);
      expect(find.text("UPI payment is offered on preorders."), findsOneWidget);

      // Other shop fields must still save even before real contact numbers exist.
      await tester.ensureVisible(find.byKey(const ValueKey("save-settings")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("save-settings")));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final patch = requests.where((request) => request.path == "/admin/settings/shop" && request.method == "PATCH").toList();
      expect(patch, hasLength(1));
      final body = Map<String, dynamic>.from(patch.single.data as Map);
      expect(body["phone"], "+91 431 000 0000");
      expect(body["whatsappNumber"], "914310000000");
      expect(body["address"], _shopSettings["address"]);
      expect(body["hours"], _shopSettings["hours"]);
      expect(find.text("Settings saved."), findsOneWidget);
      expect(find.text("Replace the placeholder with the real shop phone number."), findsNothing);
      expect(find.text("Replace the placeholder with the real WhatsApp number."), findsNothing);
    });

    testWidgets("admin Shop settings rejects malformed phone and WhatsApp numbers before saving", (tester) async {
      final requests = <RequestOptions>[];
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        requests.add(options);
        if (options.path == "/admin/settings" && options.method == "GET") {
          return _json(_shopSettings);
        }
        return _json({});
      });
      final controller = AppUpdateController(
        installer: _FakeInstaller(installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2)),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AdminSettingsPage(updateController: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.enterText(find.byKey(const ValueKey("settings-phone")), "12345");
      await tester.ensureVisible(find.byKey(const ValueKey("settings-whatsapp")));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey("settings-whatsapp")), "12ab");
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.byKey(const ValueKey("save-settings")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("save-settings")));
      await tester.pump();

      expect(find.text("Enter a 10-digit number, like +91 98765 43210."), findsNWidgets(2));
      expect(requests.where((request) => request.method == "PATCH"), isEmpty);
    });

    testWidgets("admin Shop settings validates required fields and UPI ID before saving", (tester) async {
      final requests = <RequestOptions>[];
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        requests.add(options);
        if (options.path == "/admin/settings" && options.method == "GET") {
          return _json(_shopSettings);
        }
        return _json({});
      });
      final controller = AppUpdateController(
        installer: _FakeInstaller(installed: const AppVersionInfo(versionName: "0.2.0", versionCode: 2)),
        fetchLatest: () async => _latest,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AdminSettingsPage(updateController: controller)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.enterText(find.byKey(const ValueKey("settings-name")), "");
      await tester.ensureVisible(find.byKey(const ValueKey("settings-hours")));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey("settings-hours")), "");
      await tester.ensureVisible(find.byKey(const ValueKey("settings-upi")));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey("settings-upi")), "not-a-vpa");
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.byKey(const ValueKey("save-settings")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("save-settings")));
      await tester.pump();

      expect(find.text("Enter the shop name."), findsOneWidget);
      expect(find.text("Enter the opening hours."), findsOneWidget);
      expect(find.text("Enter a UPI ID like name@bank (one @)."), findsOneWidget);
      expect(requests.where((request) => request.method == "PATCH"), isEmpty);
    });
  });
}
