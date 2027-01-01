import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/contact_actions.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/local_cache.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/orders_page.dart";
import "package:mother_india_mobile/features/customer/visit_page.dart";
import "package:shared_preferences/shared_preferences.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Map<String, dynamic> _shop(String name, String upiId) => {
      "name": name,
      "phone": "+91 86678 34495",
      "address": "Main Road",
      "hours": "Daily, 8:00 AM - 9:00 PM",
      "whatsappNumber": "+918667834495",
      "upiId": upiId,
      "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
    };

const _customer = AuthUser(
  uid: "user-regular",
  email: "customer@example.com",
  name: "Customer",
  token: "token",
  role: "regular",
  apiUid: "dev-regular-a",
);

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await localCache.clearAll();
    contentRepository.reset();
    originalAdapter = apiClient.dio.httpClientAdapter;
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    contentRepository.reset();
    authService.current.value = null;
  });

  testWidgets("Visit page revalidates shop settings when opened and on shared updates", (tester) async {
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/content/shop") {
        return _json({
          "payload": _shop("Mother India Food Shop", "fresh@okaxis"),
        });
      }
      return _json({});
    });
    await contentRepository.applyShop(_shop("Mother India Food Shop", "stale@okaxis"));

    await tester.pumpWidget(MaterialApp(theme: appTheme, home: const VisitPage()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining("fresh@okaxis"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining("fresh@okaxis"), findsOneWidget);
    expect(find.textContaining("stale@okaxis"), findsNothing);

    await contentRepository.applyShop(_shop("Mother India Food Shop", "applied@okaxis"));
    bumpPublicContentRevision();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining("applied@okaxis"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining("applied@okaxis"), findsOneWidget);
  });

  testWidgets("Order cards stay compact and detail sheet restores UPI and WhatsApp actions", (tester) async {
    authService.current.value = _customer;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      switch (options.path) {
        case "/me":
          return _json({
            "customer": {"uid": _customer.uid, "name": _customer.name, "phone": ""},
            "session": {"role": "regular", "isAdmin": false},
            "orders": [
              {
                "id": "ord-12345",
                "status": "placed",
                "items": [
                  {"name": "Coconut Bun", "qty": 1, "lineTotalPaise": 6500},
                ],
                "totalPaise": 6500,
                "pickupAt": "2026-12-26T10:00:00.000Z",
              },
            ],
          });
        case "/content/shop":
          return _json({
            "payload": _shop("Mother India Food Shop", "fresh@okaxis"),
          });
        default:
          return _json({});
      }
    });
    await contentRepository.applyShop(_shop("Mother India Food Shop", "stale@okaxis"));

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: OrdersPage(onOpenMenu: () {}, active: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey("order-card-ord-12345")),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text("View details"), findsOneWidget);
    expect(find.text("Coconut Bun ×1"), findsOneWidget);
    expect(find.text("Open UPI app"), findsNothing);
    expect(find.byType(UpiPayAction), findsNothing);
    expect(find.text("WhatsApp about this order"), findsNothing);
    expect(find.text("Chat about this order"), findsNothing);
    expect(find.text("Pay at the counter when you collect this order."), findsNothing);

    await tester.tap(find.byKey(const ValueKey("order-card-ord-12345")));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("order-detail-sheet")), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text("Open UPI app"),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byType(UpiPayAction), findsOneWidget);
    expect(find.text("Open UPI app"), findsOneWidget);
    expect(find.text("fresh@okaxis"), findsOneWidget);
    expect(find.text("₹65.00"), findsWidgets);
    expect(find.text("WhatsApp about this order"), findsOneWidget);
    expect(find.text("Chat about this order"), findsNothing);

    await tester.tap(find.byKey(const ValueKey("order-detail-close")));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("order-detail-sheet")), findsNothing);
  });

  testWidgets("Closed orders never offer UPI payment in the detail sheet", (tester) async {
    authService.current.value = _customer;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      switch (options.path) {
        case "/me":
          return _json({
            "customer": {"uid": _customer.uid, "name": _customer.name, "phone": ""},
            "session": {"role": "regular", "isAdmin": false},
            "orders": [
              {
                "id": "ord-55555",
                "status": "completed",
                "items": [
                  {"name": "Coconut Bun", "qty": 1, "lineTotalPaise": 6500},
                ],
                "totalPaise": 6500,
                "pickupAt": "2026-12-26T10:00:00.000Z",
              },
            ],
          });
        case "/content/shop":
          return _json({
            "payload": _shop("Mother India Food Shop", "fresh@okaxis"),
          });
        default:
          return _json({});
      }
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: OrdersPage(onOpenMenu: () {}, active: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey("order-card-ord-55555")));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("order-detail-sheet")), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text("WhatsApp about this order"),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byType(UpiPayAction), findsNothing);
    expect(find.text("Open UPI app"), findsNothing);
    expect(find.text("This order is completed. Any payment was settled at the counter."), findsOneWidget);
    expect(find.text("WhatsApp about this order"), findsOneWidget);
  });
}
