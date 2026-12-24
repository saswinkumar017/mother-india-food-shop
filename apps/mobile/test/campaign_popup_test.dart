import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/app.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/app_update.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/notification_navigation.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/campaign_popup.dart";
import "package:mother_india_mobile/features/customer/customer_shell.dart";
import "package:mother_india_mobile/features/customer/menu_page.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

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

const _customer = AuthUser(
  uid: "user-1",
  email: "customer@example.com",
  name: "Customer",
  token: "token-1",
  role: "regular",
);

const _shopPayload = {
  "name": "Mother India Food Shop",
  "phone": "+91 86678 34495",
  "address": "Main Road",
  "hours": "Daily, 8:00 AM - 9:00 PM",
  "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
  "whatsappNumber": "+918667834495",
  "upiId": "shop@okaxis",
  "defaultTheme": {
    "primary": "#7e1d2d",
    "accent": "#d99a1e",
    "surface": "#fbf3e3",
    "onSurface": "#2a1a13",
  },
};

Map<String, dynamic> _campaignPayload({bool offerPopup = true, int version = 1}) => {
      "id": "camp-christmas",
      "name": "Christmas at the counter",
      "slug": "christmas-at-the-counter",
      "status": "published",
      "startsAt": DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      "endsAt": DateTime.now().add(const Duration(days: 10)).toUtc().toIso8601String(),
      "theme": {
        "primary": "#0B3D2E",
        "accent": "#D4AF37",
        "surface": "#14503C",
        "onSurface": "#FBF3E3",
      },
      "hero": {
        "title": "Christmas at the counter",
        "subtitle": "Cakes, cookies and gift boxes",
        "imageUrl": "",
        "ctaLabel": "See the menu",
        "ctaHref": "/menu",
      },
      "sections": [
        {"type": "splash"},
        if (offerPopup) {"type": "offerPopup"},
      ],
      "discountPercent": 15,
      "discountProductIds": <String>[],
      "discountCategoryIds": <String>[],
      "version": version,
      "updatedAt": DateTime.now().toUtc().toIso8601String(),
    };

Campaign _campaign({bool offerPopup = true}) => Campaign.fromMap(_campaignPayload(offerPopup: offerPopup));

class _FakeInstaller implements AppUpdateInstaller {
  _FakeInstaller({this.installed = const AppVersionInfo(versionName: "0.3.9", versionCode: 12)});

  AppVersionInfo installed;

  @override
  Future<AppVersionInfo> installedVersion() async => installed;

  @override
  Future<bool> canInstallPackages() async => true;

  @override
  Future<void> openInstallPermissionSettings() async {}

  @override
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress) async {}
}

AppUpdateController _updates({bool pending = false, _FakeInstaller? installer}) {
  final fake = installer ?? _FakeInstaller();
  return AppUpdateController(
    fetchLatest: () async => LatestAppVersion(
      versionName: pending ? "0.4.0" : "0.3.9",
      versionCode: pending ? 13 : 12,
      apkUrl: Uri.parse("https://example.com/app-release.apk"),
    ),
    installer: fake,
    openExternal: (_) async => true,
  );
}

void main() {
  late HttpClientAdapter originalAdapter;
  late bool campaignHasPopup;
  late bool campaignPublished;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    publicContentRevision.value = 0;
    authService.current.value = _customer;
    authService.ready.value = true;
    campaignHasPopup = true;
    campaignPublished = true;
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      switch (options.path) {
        case "/content/shop":
          return _json({"payload": _shopPayload});
        case "/content/campaign":
          return _json({
            "payload": campaignPublished ? _campaignPayload(offerPopup: campaignHasPopup) : null,
          });
        case "/prices":
          return _json({
            "prices": {
              "p-1": {"pricePaise": 8500, "offerId": null, "campaignId": "camp-christmas"},
            },
          });
        case "/catalog":
          return _json({
            "categories": [
              {"id": "cat-bakery", "name": "Bakery", "sortOrder": 1},
            ],
            "products": [
              {
                "id": "p-1",
                "name": "Plum cake",
                "categoryId": "cat-bakery",
                "pricePaise": 10000,
                "imageUrl": "chocolate-cake.jpg",
              },
            ],
          });
        case "/offers":
          return _json({"offers": []});
        default:
          return _json({"error": "not_found"}, status: 404);
      }
    });
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    contentRepository.reset();
    cancelNotificationRouteHold();
    authService.current.value = null;
    authService.ready.value = true;
  });

  Future<AppUpdateController> launch(WidgetTester tester, {AppUpdateController? updates}) async {
    final controller = updates ?? _updates();
    if (updates == null) addTearDown(controller.dispose);
    await tester.pumpWidget(ProviderScope(child: MotherIndiaApp(updateController: controller)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  Future<void> resumeApp(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  group("campaign popup view tracking", () {
    test("adds the opt-out after three shown views and remembers dismissal", () async {
      expect(await claimCampaignPopupView("camp-a"), (show: true, showDontShowAgain: false));
      expect(await claimCampaignPopupView("camp-a"), (show: true, showDontShowAgain: false));
      expect(await claimCampaignPopupView("camp-a"), (show: true, showDontShowAgain: false));
      expect(await claimCampaignPopupView("camp-a"), (show: true, showDontShowAgain: true));

      await dismissCampaignPopupForever("camp-a");
      expect(await claimCampaignPopupView("camp-a"), (show: false, showDontShowAgain: false));
      // Another campaign keeps its own count and dismissal.
      expect(await claimCampaignPopupView("camp-b"), (show: true, showDontShowAgain: false));
    });
  });

  group("CampaignPopupDialog", () {
    Future<CampaignPopupResult?> showPopup(
      WidgetTester tester, {
      bool showDontShowAgain = false,
      bool hasAction = true,
      bool offerPopup = true,
    }) async {
      CampaignPopupResult? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const ValueKey("open-popup"),
                  onPressed: () async {
                    result = await showDialog<CampaignPopupResult>(
                      context: context,
                      builder: (_) => CampaignPopupDialog(
                        campaign: _campaign(offerPopup: offerPopup),
                        showDontShowAgain: showDontShowAgain,
                        hasAction: hasAction,
                      ),
                    );
                  },
                  child: const Text("Open"),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey("open-popup")));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets("shows campaign content and returns open from the CTA", (tester) async {
      await showPopup(tester);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsOneWidget);
      expect(find.text("Christmas at the counter"), findsWidgets);
      expect(find.text("Cakes, cookies and gift boxes"), findsOneWidget);
      expect(find.text("15% OFF"), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dont-show-again")), findsNothing);
      expect(find.text("Not now"), findsNothing);
      expect(find.text("Remind later"), findsNothing);
      expect(find.text("Don't show again"), findsNothing);

      await tester.tap(find.byKey(const Key("campaign-popup-open")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
    });

    testWidgets("adds the Don't show again option only when enabled", (tester) async {
      await showPopup(tester, showDontShowAgain: true);
      expect(find.text("Don't show again"), findsOneWidget);
      await tester.tap(find.byKey(const Key("campaign-popup-dont-show-again")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
    });
  });

  group("campaign popup on app entry", () {
    testWidgets("shows after the splash auto-enters and opens the menu from the CTA", (tester) async {
      await launch(tester);
      expect(find.byType(CustomerShell), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dont-show-again")), findsNothing);
      expect(find.descendant(of: find.byKey(const Key("campaign-popup-dialog")), matching: find.text("Christmas at the counter")), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt("campaign_popup.shown.camp-christmas"), 1);

      await tester.tap(find.byKey(const Key("campaign-popup-open")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
      expect(find.byType(MenuPage), findsOneWidget);
    });

    testWidgets("resuming from recents does not replay the popup", (tester) async {
      await launch(tester);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsOneWidget);
      await tester.tap(find.byKey(const Key("campaign-popup-close")));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);

      await resumeApp(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt("campaign_popup.shown.camp-christmas"), 1);
    });

    testWidgets("three launches show the popup, the fourth adds Don't show again and opts out forever", (tester) async {
      for (var launchNumber = 1; launchNumber <= 3; launchNumber++) {
        await launch(tester);
        expect(find.byKey(const Key("campaign-popup-dialog")), findsOneWidget, reason: "launch $launchNumber");
        expect(find.byKey(const Key("campaign-popup-dont-show-again")), findsNothing, reason: "launch $launchNumber");
        await tester.tap(find.byKey(const Key("campaign-popup-close")));
        await tester.pumpAndSettle();
        await closeApp(tester);
        contentRepository.reset();
      }

      await launch(tester);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dont-show-again")), findsOneWidget);
      await tester.tap(find.byKey(const Key("campaign-popup-dont-show-again")));
      await tester.pumpAndSettle();
      await closeApp(tester);
      contentRepository.reset();

      await launch(tester);
      expect(find.byType(CustomerShell), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt("campaign_popup.shown.camp-christmas"), 4);
      expect(prefs.getBool("campaign_popup.dismissed.camp-christmas"), isTrue);
    });

    testWidgets("the pending update modal takes priority and no campaign popup appears", (tester) async {
      final installer = _FakeInstaller(installed: const AppVersionInfo(versionName: "0.3.9", versionCode: 12));
      final updates = _updates(pending: true, installer: installer);
      addTearDown(updates.dispose);

      await launch(tester, updates: updates);

      expect(find.byKey(const Key("startup-update-dialog")), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
      expect(find.text("Remind later"), findsNothing);
      expect(find.text("Not now"), findsNothing);
      expect(find.text("Don't show again"), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt("campaign_popup.shown.camp-christmas"), isNull);
    });

    testWidgets("campaigns without the popup option stay quiet", (tester) async {
      campaignHasPopup = false;
      await launch(tester);
      expect(find.byType(CustomerShell), findsOneWidget);
      expect(find.byKey(const Key("campaign-popup-dialog")), findsNothing);
    });
  });
}