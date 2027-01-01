import "dart:async";
import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/campaign_scope.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/notification_navigation.dart";
import "package:mother_india_mobile/core/notifications.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/chat/admin_chat_inbox_page.dart";
import "package:mother_india_mobile/features/chat/chat_page.dart";
import "package:mother_india_mobile/features/customer/campaign_page.dart";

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

Map<String, dynamic> _campaign() => {
      "id": "camp-christmas",
      "name": "Christmas at the counter",
      "slug": "christmas-at-the-counter",
      "status": "published",
      "startsAt": DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      "endsAt": DateTime.now().add(const Duration(days: 10)).toUtc().toIso8601String(),
      "theme": {"primary": "#0B3D2E", "accent": "#D4AF37", "surface": "#14503C", "onSurface": "#FBF3E3"},
      "hero": {
        "title": "Christmas at the counter",
        "subtitle": "Cakes, cookies and gift boxes",
        "imageUrl": "",
        "ctaLabel": "See the menu",
        "ctaHref": "/menu",
      },
      "sections": const [
        {"type": "textBlock", "title": "Baked fresh", "body": "Every morning at the counter."},
      ],
      "discountPercent": 10,
      "discountProductIds": const [],
      "discountCategoryIds": const [],
      "version": 1,
      "updatedAt": DateTime.now().toUtc().toIso8601String(),
    };

const _shopPayload = {
  "name": "Mother India Food Shop",
  "phone": "+91 86678 34495",
  "address": "Main Road",
  "hours": "Daily",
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

void main() {
  late HttpClientAdapter originalAdapter;
  Map<String, dynamic>? published;
  var campaignRequests = 0;
  var priceRequests = 0;

  const member = AuthUser(
    uid: "user-1",
    email: "customer@example.com",
    name: "Customer",
    token: "token-1",
    role: "regular",
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    publicContentRevision.value = 0;
    authService.current.value = member;
    published = _campaign();
    campaignRequests = 0;
    priceRequests = 0;
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      switch (options.path) {
        case "/content/shop":
          return _json({"payload": _shopPayload});
        case "/content/campaign":
          campaignRequests++;
          return _json({"payload": published});
        case "/prices":
          priceRequests++;
          return _json({
            "prices": {
              "p-1": {"pricePaise": 9000, "offerId": null, "campaignId": "camp-christmas"},
            },
          });
        case "/catalog":
          return _json({"categories": [], "products": []});
        case "/offers":
          return _json({"offers": []});
      }
      return _json({"error": "not_found"}, status: 404);
    });
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    cancelNotificationRouteHold();
    authService.current.value = null;
    contentRepository.reset();
  });

  Future<void> pumpRoot(WidgetTester tester) async {
    await tester.pumpWidget(
      CampaignHost(
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          theme: appTheme,
          home: const Scaffold(body: Center(child: Text("root"))),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets("a campaign notification opens the live campaign with fresh prices", (tester) async {
    await pumpRoot(tester);
    final campaignBefore = campaignRequests;
    final pricesBefore = priceRequests;

    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(CampaignPage), findsOneWidget);
    expect(find.text("Christmas at the counter"), findsWidgets);
    expect(find.text("Baked fresh"), findsOneWidget);
    expect(find.text("A newer campaign is live now."), findsNothing);
    expect(campaignRequests, greaterThan(campaignBefore));
    expect(priceRequests, greaterThan(pricesBefore));
  });

  testWidgets("a campaign notification for an ended campaign explains it has ended", (tester) async {
    await pumpRoot(tester);
    published = null;

    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Once the live campaign is known to be absent, show the ended state right away
    // instead of blocking behind the background refresh.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("This offer has ended"), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.byType(CampaignPage), findsOneWidget);
    expect(find.text("This offer has ended"), findsOneWidget);
    expect(find.text("Browse the menu"), findsOneWidget);
  });

  testWidgets("non-members are not routed into campaign content", (tester) async {
    await pumpRoot(tester);
    authService.current.value = const AuthUser(
      uid: "pending-1",
      email: "pending@example.com",
      name: "Pending",
      token: "token-p",
      role: "pending",
    );
    final campaignBefore = campaignRequests;

    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(CampaignPage), findsNothing);
    expect(campaignRequests, campaignBefore);
  });

  testWidgets("a chat push opens the customer's own conversation", (tester) async {
    await pumpRoot(tester);

    openNotificationRoute(const NotificationLink(screen: "chat", customerUid: "dev-regular-b"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final page = tester.widget<ChatPage>(find.byType(ChatPage));
    expect(page.admin, isFalse);
    expect(page.customerUid, isNull);
    expect(find.byType(AdminChatInboxPage), findsNothing);
  });

  testWidgets("an admin opening a customer chat push lands on that customer's thread", (tester) async {
    authService.current.value = const AuthUser(
      uid: "admin-1",
      email: "admin@example.com",
      name: "Admin",
      token: "token-a",
      role: "admin",
    );
    await pumpRoot(tester);

    openNotificationRoute(const NotificationLink(screen: "chat", customerUid: "dev-regular-a"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final page = tester.widget<ChatPage>(find.byType(ChatPage));
    expect(page.admin, isTrue);
    expect(page.customerUid, "dev-regular-a");
  });

  testWidgets("an admin chat push without a customer uid opens the chat inbox", (tester) async {
    authService.current.value = const AuthUser(
      uid: "admin-1",
      email: "admin@example.com",
      name: "Admin",
      token: "token-a",
      role: "admin",
    );
    await pumpRoot(tester);

    openNotificationRoute(const NotificationLink(screen: "chat"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(AdminChatInboxPage), findsOneWidget);
    expect(find.text("Customer messages"), findsOneWidget);
  });

  testWidgets("a launch notification waits behind the entry splash until it is released", (tester) async {
    holdNotificationRoutesForLaunch();
    await pumpRoot(tester);
    final campaignBefore = campaignRequests;

    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CampaignPage), findsNothing);
    expect(campaignRequests, campaignBefore);

    releaseNotificationRoutesAfterLaunch();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(CampaignPage), findsOneWidget);
    expect(find.text("Christmas at the counter"), findsWidgets);
    expect(campaignRequests, greaterThan(campaignBefore));
  });

  testWidgets("a held launch notification is dropped for inactive or signed-out accounts", (tester) async {
    holdNotificationRoutesForLaunch();
    await pumpRoot(tester);
    final campaignBefore = campaignRequests;

    authService.current.value = const AuthUser(
      uid: "pending-1",
      email: "pending@example.com",
      name: "Pending",
      token: "token-p",
      role: "pending",
    );
    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    releaseNotificationRoutesAfterLaunch();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CampaignPage), findsNothing);

    holdNotificationRoutesForLaunch();
    authService.current.value = null;
    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    releaseNotificationRoutesAfterLaunch();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CampaignPage), findsNothing);
    expect(campaignRequests, campaignBefore);
  });

  testWidgets("cancelling the launch hold clears a queued notification", (tester) async {
    holdNotificationRoutesForLaunch();
    await pumpRoot(tester);

    openNotificationRoute(const NotificationLink(screen: "campaign", campaignId: "camp-christmas"));
    cancelNotificationRouteHold();
    releaseNotificationRoutesAfterLaunch();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CampaignPage), findsNothing);
  });
}
