import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/admin_pages.dart";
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

String _iso(DateTime local) => local.toUtc().toIso8601String();

Map<String, dynamic> _order({
  required String id,
  required String name,
  required String status,
  required DateTime pickupAt,
  String phone = "+91 90000 11111",
  String note = "",
  List<Map<String, dynamic>>? items,
  List<Map<String, dynamic>>? history,
  int? totalPaise,
}) {
  final lines = items ??
      [
        {
          "productId": "p-1",
          "name": "Gulab Jamun",
          "pricePaise": 12000,
          "qty": 2,
          "lineTotalPaise": 24000,
        },
      ];
  final total = totalPaise ?? lines.fold<int>(0, (sum, item) => sum + ((item["lineTotalPaise"] as num?)?.toInt() ?? 0));
  return {
    "id": id,
    "customerName": name,
    "customerPhone": phone,
    "totalPaise": total,
    "status": status,
    "pickupAt": _iso(pickupAt),
    "note": note,
    "items": lines,
    "statusHistory": history ??
        [
          {"status": status, "at": "2026-12-24T09:00:00Z"},
        ],
    "createdAt": "2026-12-24T09:00:00Z",
    "updatedAt": "2026-12-24T09:05:00Z",
  };
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 760);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void _installStub(List<Map<String, dynamic>> orders, List<RequestOptions> requests) {
  apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
    requests.add(options);
    if (options.method == "GET" && options.path == "/admin/orders") {
      return _json({"orders": orders});
    }
    if (options.method == "POST" && options.path.startsWith("/orders/") && options.path.endsWith("/status")) {
      final id = options.path.split("/")[2];
      final body = Map<String, dynamic>.from(options.data as Map);
      final next = body["status"] as String;
      final order = orders.firstWhere((item) => item["id"] == id);
      order["status"] = next;
      final history = <Map<String, dynamic>>[];
      for (final event in (order["statusHistory"] as List?) ?? const []) {
        if (event is Map) history.add(Map<String, dynamic>.from(event));
      }
      history.add({"status": next, "at": DateTime.now().toUtc().toIso8601String()});
      order["statusHistory"] = history;
      order["updatedAt"] = DateTime.now().toUtc().toIso8601String();
      return _json({"order": order});
    }
    return _json({"error": "not_found"}, status: 404);
  });
}

Future<void> _pumpOrders(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme,
      home: const Scaffold(body: AdminOrdersPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    originalAdapter = apiClient.dio.httpClientAdapter;
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    contentRepository.reset();
  });

  testWidgets("admin orders shows the open queue with summary, filters and search", (tester) async {
    _usePhoneSize(tester);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 30);
    final orders = [
      _order(id: "ord-ready-222", name: "Meena", status: "ready", pickupAt: today),
      _order(id: "ord-placed-111", name: "Anand Kumar", status: "placed", pickupAt: today, note: "Less sugar"),
      _order(id: "ord-done-333", name: "Completed Customer", status: "completed", pickupAt: today),
      _order(id: "ord-cancel-444", name: "Cancelled Customer", status: "cancelled", pickupAt: today),
    ];
    final requests = <RequestOptions>[];
    _installStub(orders, requests);

    await _pumpOrders(tester);
    expect(tester.takeException(), isNull);
    expect(find.text("PREORDER QUEUE"), findsOneWidget);
    expect(find.text("2 open orders"), findsOneWidget);
    expect(find.text("All 4"), findsOneWidget);
    expect(find.text("Open 2"), findsOneWidget);

    final readyCard = find.byKey(const ValueKey("admin-order-ord-ready-222"));
    final placedCard = find.byKey(const ValueKey("admin-order-ord-placed-111"));
    expect(readyCard, findsOneWidget);
    expect(placedCard, findsOneWidget);
    expect(find.byKey(const ValueKey("admin-order-ord-done-333")), findsNothing);
    expect(find.byKey(const ValueKey("admin-order-ord-cancel-444")), findsNothing);
    expect(find.textContaining("Today,"), findsWidgets);

    final filters = find.byKey(const ValueKey("admin-orders-filters"));
    final readyChip = find.byKey(const ValueKey("admin-orders-filter-ready"));
    await tester.dragUntilVisible(readyChip, filters, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(find.text("Ready 1"), findsOneWidget);
    final completedChip = find.byKey(const ValueKey("admin-orders-filter-completed"));
    await tester.dragUntilVisible(completedChip, filters, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(find.text("Completed 1"), findsOneWidget);
    await tester.tap(completedChip);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("admin-order-ord-done-333")), findsOneWidget);
    expect(readyCard, findsNothing);

    final allChip = find.byKey(const ValueKey("admin-orders-filter-all"));
    await tester.dragUntilVisible(allChip, filters, const Offset(120, 0));
    await tester.pumpAndSettle();
    await tester.tap(allChip);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("admin-orders-search")), "anand");
    await tester.pump();
    expect(find.textContaining("1 match for \"anand\""), findsOneWidget);
    expect(placedCard, findsOneWidget);
    expect(readyCard, findsNothing);
    await tester.tap(find.byTooltip("Clear search"));
    await tester.pump();
    expect(readyCard, findsOneWidget);
  });

  testWidgets("confirming an order posts the status and refreshes the queue", (tester) async {
    _usePhoneSize(tester);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 30);
    final order = _order(id: "ord-1-abc12", name: "Anand Kumar", status: "placed", pickupAt: today);
    final requests = <RequestOptions>[];
    _installStub([order], requests);

    await _pumpOrders(tester);
    expect(find.text("1 open order"), findsOneWidget);
    final action = find.byKey(const ValueKey("admin-order-action-ord-1-abc12"));
    expect(action, findsOneWidget);
    expect(find.text("Confirm order"), findsOneWidget);

    await tester.tap(action);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final posts = requests.where((request) => request.method == "POST").toList();
    expect(posts, hasLength(1));
    expect(posts.single.path, "/orders/ord-1-abc12/status");
    expect((posts.single.data as Map)["status"], "confirmed");
    expect(find.text("Order confirmed."), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey("admin-order-ord-1-abc12")), matching: find.text("Confirmed")), findsOneWidget);
    expect(find.text("Mark ready"), findsOneWidget);
    expect(find.text("1 open order"), findsOneWidget);
    expect(requests.where((request) => request.method == "GET" && request.path == "/admin/orders").length, greaterThanOrEqualTo(2));
  });

  testWidgets("order detail shows items, note, progress and confirms cancellation", (tester) async {
    _usePhoneSize(tester);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 30);
    final order = _order(
      id: "ord-1-7f3a2",
      name: "Anand Kumar",
      status: "confirmed",
      pickupAt: today,
      note: "Less sugar",
      totalPaise: 29000,
      items: [
        {"productId": "p-1", "name": "Gulab Jamun", "pricePaise": 12000, "qty": 2, "lineTotalPaise": 24000},
        {"productId": "p-2", "name": "Murukku", "pricePaise": 5000, "qty": 1, "lineTotalPaise": 5000},
      ],
      history: [
        {"status": "placed", "at": "2026-12-24T09:00:00Z"},
        {"status": "confirmed", "at": "2026-12-24T09:05:00Z"},
      ],
    );
    final requests = <RequestOptions>[];
    _installStub([order], requests);

    await _pumpOrders(tester);
    await tester.tap(find.byKey(const ValueKey("admin-order-ord-1-7f3a2")));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text("ORDER DETAILS")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("#7F3A2")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Gulab Jamun")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("x2")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Murukku")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Less sugar")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text(formatPaise(29000))), findsWidgets);
    expect(find.descendant(of: sheet, matching: find.text("Placed")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Confirmed")), findsWidgets);
    expect(find.descendant(of: sheet, matching: find.text("Ready")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Completed")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("WhatsApp customer")), findsOneWidget);
    expect(requests.where((request) => request.path == "/admin/settings"), isEmpty);
    expect(find.byKey(const ValueKey("admin-order-detail-action")), findsOneWidget);
    expect(find.byKey(const ValueKey("admin-order-detail-cancel")), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("admin-order-detail-cancel")));
    await tester.pumpAndSettle();
    expect(find.text("Cancel #7F3A2?"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("admin-order-cancel-keep")));
    await tester.pumpAndSettle();
    expect(requests.where((request) => request.method == "POST"), isEmpty);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.tap(find.byKey(const ValueKey("admin-order-ord-1-7f3a2")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey("admin-order-detail-cancel")));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey("admin-order-cancel-confirm")));
    await tester.pumpAndSettle();
    final posts = requests.where((request) => request.method == "POST").toList();
    expect(posts, hasLength(1));
    expect(posts.single.path, "/orders/ord-1-7f3a2/status");
    expect((posts.single.data as Map)["status"], "cancelled");
    expect(find.text("Order cancelled."), findsOneWidget);
    expect(find.byKey(const ValueKey("admin-order-ord-1-7f3a2")), findsNothing);
    expect(find.text("No open orders"), findsOneWidget);
  });

  testWidgets("order detail hides WhatsApp when the customer phone is a placeholder", (tester) async {
    _usePhoneSize(tester);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 23, 30);
    final order = _order(
      id: "ord-1-abc12",
      name: "Anand Kumar",
      status: "placed",
      pickupAt: today,
      phone: "+91 431 000 0000",
    );
    final requests = <RequestOptions>[];
    _installStub([order], requests);

    await _pumpOrders(tester);
    await tester.tap(find.byKey(const ValueKey("admin-order-ord-1-abc12")));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text("WhatsApp customer"), findsNothing);
    expect(find.text("WhatsApp the shop"), findsNothing);
    expect(requests.where((request) => request.path == "/admin/settings"), isEmpty);
  });
}