import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/floating_nav_bar.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/admin_pages.dart";
import "package:mother_india_mobile/features/admin/admin_shell.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) => handler(options);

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

const _admin = AuthUser(
  uid: "user-admin",
  email: "owner@example.com",
  name: "Owner",
  token: "token",
  role: "admin",
  apiUid: "dev-admin",
);

const _categories = [
  {"id": "bakery", "slug": "bakery", "name": "Bakery", "nameTa": "", "sortOrder": 1, "isActive": true},
];

const _products = [
  {
    "id": "coconut-bun",
    "name": "Coconut Bun",
    "nameTa": "",
    "categoryId": "bakery",
    "pricePaise": 6500,
    "imageUrl": "",
    "availability": "available",
  },
  {
    "id": "paneer-masala",
    "name": "Special Paneer Butter Masala",
    "nameTa": "",
    "categoryId": "bakery",
    "pricePaise": 24000,
    "imageUrl": "",
    "availability": "sold_out",
  },
];

ResponseBody _catalogueStub(RequestOptions options) {
  switch (options.path) {
    case "/admin/products":
      return _json({"products": _products});
    case "/catalog":
      return _json({"categories": _categories, "products": _products});
    case "/admin/orders":
      return _json({"orders": []});
    case "/admin/conversations":
      return _json({"conversations": []});
    default:
      return _json({});
  }
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 760);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 350));
}

Widget _host(Widget child) => MaterialApp(theme: adminChromeThemeFor(CampaignPalette.base), home: child);

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() {
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async => _catalogueStub(options));
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    authService.current.value = null;
  });

  testWidgets("catalogue cards fit narrow screens and chips keep their width when a filter changes", (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(_host(const AdminProductsPage()));
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);

    final allChip = find.widgetWithText(ChoiceChip, "All");
    final soldOutChip = find.widgetWithText(ChoiceChip, "Sold out");
    expect(allChip, findsOneWidget);

    final allWidth = tester.getSize(allChip).width;
    final soldOutLeft = tester.getRect(soldOutChip).left;

    await tester.tap(find.widgetWithText(ChoiceChip, "Available"));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(allChip).width, closeTo(allWidth, 0.01));
    expect(tester.getRect(soldOutChip).left, closeTo(soldOutLeft, 0.01));
  });

  testWidgets("product editor spaces fields apart and aligns Remove product with the fields", (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(_host(const AdminProductsPage()));
    await _pumpFrames(tester);

    await tester.tap(find.text("Coconut Bun"));
    await tester.pumpAndSettle();
    expect(find.text("Edit product"), findsOneWidget);

    final helper = tester.getRect(find.text("Used when the Tamil menu is on."));
    final priceLabel = tester.getRect(find.text("Price (₹)"));
    expect(helper.bottom, lessThanOrEqualTo(priceLabel.top));

    // The Tamil field (with helper) and Price field must not touch.
    final textFields = find.byType(TextField);
    final tamilRect = tester.getRect(textFields.at(1));
    final priceRect = tester.getRect(textFields.at(2));
    expect(priceRect.top - tamilRect.bottom, greaterThanOrEqualTo(10));

    await tester.scrollUntilVisible(
      find.text("Remove product"),
      160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    final removeIcon = tester.getRect(find.byIcon(Icons.delete_outline_rounded));
    expect(removeIcon.left, closeTo(priceRect.left, 1));
  });

  testWidgets("admin Catalogue New product button clears the floating nav bar", (tester) async {
    _usePhoneSize(tester);
    authService.current.value = _admin;

    await tester.pumpWidget(
      ProviderScope(
        child: _host(AdminShell(onCustomerView: () {})),
      ),
    );
    await _pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey("floating-nav-Catalogue")));
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);

    final fabFinder = find.byType(FloatingActionButton);
    expect(fabFinder, findsOneWidget);
    expect(find.descendant(of: fabFinder, matching: find.text("New product")), findsOneWidget);
    final fabRect = tester.getRect(fabFinder);
    final navRect = tester.getRect(find.byType(FloatingNavBar));
    expect(fabRect.bottom, lessThanOrEqualTo(navRect.top));
    expect(fabFinder.hitTestable(), findsOneWidget);
  });
}
