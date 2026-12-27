import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:intl/intl.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/local_cache.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/orders_page.dart";
import "package:shared_preferences/shared_preferences.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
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

const _customer = AuthUser(
  uid: "user-regular",
  email: "customer@example.com",
  name: "Customer",
  token: "token",
  role: "regular",
  apiUid: "dev-regular-a",
);

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void _installStub(List<Map<String, dynamic>> orders) {
  apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
    switch (options.path) {
      case "/me":
        return _json({
          "customer": {
            "uid": _customer.uid,
            "name": _customer.name,
            "phone": ""
          },
          "session": {"role": "regular", "isAdmin": false},
          "orders": orders,
        });
      case "/content/shop":
        return _json({
          "payload": {
            "name": "Mother India Food Shop",
            "phone": "+91 86678 34495",
            "address": "Main Road",
            "hours": "Daily, 8:00 AM - 9:00 PM",
            "whatsappNumber": "",
            "upiId": "",
            "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
          },
        });
      default:
        return _json({});
    }
  });
}

Future<void> _pumpOrders(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme,
      home: OrdersPage(onOpenMenu: () {}, active: true),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await localCache.clearAll();
    contentRepository.reset();
    originalAdapter = apiClient.dio.httpClientAdapter;
    authService.current.value = _customer;
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    contentRepository.reset();
    authService.current.value = null;
  });

  testWidgets(
      "customer orders list compact summaries and open full order details in a bottom sheet",
      (tester) async {
    _usePhoneSize(tester);
    final readyPickup = DateTime(2027, 1, 2, 10, 30);
    final placedPickup = DateTime(2027, 1, 3, 18, 0);
    final readyCreated = DateTime(2026, 12, 30, 9, 5);
    _installStub([
      {
        "id": "ord-ready-7f3a2",
        "status": "ready",
        "items": [
          {
            "name": "Ghee Mysore Pak",
            "pricePaise": 11500,
            "qty": 2,
            "lineTotalPaise": 23000
          },
          {
            "name": "Mini Jangiri",
            "pricePaise": 13000,
            "qty": 1,
            "lineTotalPaise": 13000
          },
        ],
        "totalPaise": 36000,
        "pickupAt": readyPickup.toUtc().toIso8601String(),
        "createdAt": readyCreated.toUtc().toIso8601String(),
        "note": "Less sugar, extra card",
        "statusHistory": [
          {"status": "placed", "at": readyCreated.toUtc().toIso8601String()},
          {
            "status": "confirmed",
            "at": DateTime(2026, 12, 30, 9, 30).toUtc().toIso8601String()
          },
          {
            "status": "ready",
            "at": DateTime(2027, 1, 2, 9, 45).toUtc().toIso8601String()
          },
        ],
      },
      {
        "id": "ord-placed-11111",
        "status": "placed",
        "items": [
          {
            "name": "Coconut Bun",
            "pricePaise": 4000,
            "qty": 1,
            "lineTotalPaise": 4000
          },
        ],
        "totalPaise": 4000,
        "pickupAt": placedPickup.toUtc().toIso8601String(),
        "createdAt": DateTime(2027, 1, 1, 8, 0).toUtc().toIso8601String(),
        "statusHistory": [
          {
            "status": "placed",
            "at": DateTime(2027, 1, 1, 8, 0).toUtc().toIso8601String()
          },
        ],
      },
    ]);

    await _pumpOrders(tester);
    expect(tester.takeException(), isNull);

    expect(find.text("My orders"), findsOneWidget);
    expect(find.text("2 preorders in your account"), findsOneWidget);
    expect(find.textContaining("Tap an order for its items"), findsOneWidget);
    expect(find.text("#7F3A2"), findsOneWidget);
    expect(find.text("READY"), findsOneWidget);
    expect(find.text(DateFormat("EEE, d MMM · h:mm a").format(readyPickup)),
        findsOneWidget);
    expect(find.text(formatPaise(36000)), findsOneWidget);
    expect(find.text("Ghee Mysore Pak ×2 · Mini Jangiri ×1"), findsOneWidget);
    expect(find.text("Less sugar, extra card"), findsNothing);
    expect(find.text("ORDER DETAILS"), findsNothing);

    await tester
        .tap(find.byKey(const ValueKey("customer-order-ord-ready-7f3a2")));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final sheet =
        find.byKey(const ValueKey("customer-order-sheet-ord-ready-7f3a2"));
    expect(sheet, findsOneWidget);
    Finder inSheet(Finder matching) =>
        find.descendant(of: sheet, matching: matching);

    expect(inSheet(find.text("ORDER DETAILS")), findsOneWidget);
    expect(inSheet(find.text("#7F3A2")), findsOneWidget);
    expect(
        inSheet(find
            .text("Ready for pickup. Show your order number at the counter.")),
        findsOneWidget);
    expect(inSheet(find.text("ORDER PROGRESS")), findsOneWidget);
    expect(inSheet(find.text("Placed")), findsOneWidget);
    expect(inSheet(find.text("Confirmed")), findsOneWidget);
    expect(inSheet(find.text("Ready")), findsOneWidget);
    expect(inSheet(find.text("Completed")), findsOneWidget);
    expect(inSheet(find.text("NOTE FOR THE COUNTER")), findsOneWidget);
    expect(inSheet(find.text("Less sugar, extra card")), findsOneWidget);
    expect(inSheet(find.text("ITEMS (3)")), findsOneWidget);
    expect(inSheet(find.text("Ghee Mysore Pak")), findsOneWidget);
    expect(inSheet(find.text("Mini Jangiri")), findsOneWidget);
    expect(inSheet(find.text("PAYMENT & HELP")), findsOneWidget);
    expect(
        inSheet(find.text("Pay at the counter when you collect this order.")),
        findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("customer-order-sheet-close")));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);

    await tester
        .tap(find.byKey(const ValueKey("customer-order-ord-placed-11111")));
    await tester.pumpAndSettle();
    final placedSheet =
        find.byKey(const ValueKey("customer-order-sheet-ord-placed-11111"));
    expect(placedSheet, findsOneWidget);
    expect(
        find.descendant(
            of: placedSheet,
            matching: find.text(
                "The shop has received your preorder and will confirm it shortly.")),
        findsOneWidget);
    expect(
        find.descendant(
            of: placedSheet, matching: find.text("NOTE FOR THE COUNTER")),
        findsNothing);
    expect(find.descendant(of: placedSheet, matching: find.text("Coconut Bun")),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      "cancelled order sheet explains the state and handles missing pickup, placed time and items",
      (tester) async {
    _usePhoneSize(tester);
    _installStub([
      {
        "id": "ord-cancel-99999",
        "status": "cancelled",
        "items": [],
        "totalPaise": 0,
        "statusHistory": [
          {"status": "cancelled", "at": "2027-01-01T05:00:00.000Z"},
        ],
      },
    ]);

    await _pumpOrders(tester);
    expect(find.text("Pickup time not set"), findsOneWidget);

    await tester
        .tap(find.byKey(const ValueKey("customer-order-ord-cancel-99999")));
    await tester.pumpAndSettle();
    final sheet =
        find.byKey(const ValueKey("customer-order-sheet-ord-cancel-99999"));
    expect(sheet, findsOneWidget);
    Finder inSheet(Finder matching) =>
        find.descendant(of: sheet, matching: matching);

    expect(
        inSheet(find.text(
            "This preorder was cancelled. Talk to the shop if you have a question.")),
        findsOneWidget);
    expect(inSheet(find.text("Pickup time not set")), findsOneWidget);
    expect(inSheet(find.text("Placed time not recorded")), findsOneWidget);
    expect(inSheet(find.text("ORDER PROGRESS")), findsNothing);
    expect(inSheet(find.text("ITEMS")), findsOneWidget);
    expect(inSheet(find.text("Item details unavailable.")), findsOneWidget);
    expect(
        inSheet(find.text("Pay at the counter when you collect this order.")),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
