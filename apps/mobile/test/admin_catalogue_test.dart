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
import "package:mother_india_mobile/features/admin/campaign_editor.dart";
import "package:mother_india_mobile/features/admin/admin_shell.dart";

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

  testWidgets("product editor uploads a phone photo, previews it and saves its URL", (tester) async {
    _usePhoneSize(tester);
    var uploads = 0;
    Map<String, dynamic>? saved;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/admin/media" && options.method == "POST") {
        uploads++;
        return _json({"id": "media-1", "url": "/api/v1/media/media-1", "contentType": "image/png", "size": 8});
      }
      if (options.path == "/admin/products/coconut-bun" && options.method == "PATCH") {
        saved = Map<String, dynamic>.from(options.data as Map);
        return _json({"item": _products[0]});
      }
      return _catalogueStub(options);
    });

    await tester.pumpWidget(
      _host(
        AdminProductsPage(
          pickProductImage: () async => CampaignPickedImage(
            bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
            contentType: "image/png",
          ),
        ),
      ),
    );
    await _pumpFrames(tester);

    await tester.tap(find.text("Coconut Bun"));
    await tester.pumpAndSettle();
    expect(find.text("Product photo"), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("product-image-upload")));
    await tester.pumpAndSettle();
    expect(uploads, 1);
    expect(find.text("Photo added"), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey("product-save")));
    await tester.tap(find.byKey(const ValueKey("product-save")));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!["imageUrl"], "/api/v1/media/media-1");
  });

  testWidgets("menu categories bottom sheet adds, edits and removes a category", (tester) async {
    _usePhoneSize(tester);
    final categories = <Map<String, dynamic>>[
      {"id": "bakery", "slug": "bakery", "name": "Bakery", "nameTa": "", "sortOrder": 1, "isActive": true},
    ];
    Map<String, dynamic>? posted;
    Map<String, dynamic>? patched;
    var deletes = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      final path = options.path;
      if (path == "/admin/categories" && options.method == "GET") {
        return _json({"categories": categories});
      }
      if (path == "/admin/categories" && options.method == "POST") {
        posted = Map<String, dynamic>.from(options.data as Map);
        categories.add({"id": "cat-new", ...posted!});
        return _json({"item": categories.last}, status: 201);
      }
      if (path == "/admin/categories/bakery" && options.method == "PATCH") {
        patched = Map<String, dynamic>.from(options.data as Map);
        categories.first.addAll(patched!);
        return _json({"item": categories.first});
      }
      if (path == "/admin/categories/bakery" && options.method == "DELETE") {
        deletes++;
        categories.removeWhere((item) => item["id"] == "bakery");
        return _json({"deleted": true, "id": "bakery"});
      }
      return _catalogueStub(options);
    });

    await tester.pumpWidget(_host(const AdminProductsPage()));
    await _pumpFrames(tester);

    await tester.tap(find.byKey(const ValueKey("manage-categories")));
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey("categories-sheet"));
    expect(sheet, findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Bakery")), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("add-category")));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("category-name")), "Sweets");
    await tester.enterText(find.byKey(const ValueKey("category-sort-order")), "2");
    await tester.ensureVisible(find.byKey(const ValueKey("category-save")));
    await tester.tap(find.byKey(const ValueKey("category-save")));
    await tester.pumpAndSettle();
    expect(posted?["name"], "Sweets");
    expect(posted?["slug"], "sweets");
    expect(posted?["sortOrder"], 2);
    expect(posted?["isActive"], true);
    expect(find.descendant(of: sheet, matching: find.text("Sweets")), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("category-row-bakery")));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("category-name")), "Bakes");
    await tester.ensureVisible(find.byKey(const ValueKey("category-save")));
    await tester.tap(find.byKey(const ValueKey("category-save")));
    await tester.pumpAndSettle();
    expect(patched?["name"], "Bakes");
    expect(patched?["slug"], "bakery");
    expect(find.descendant(of: sheet, matching: find.text("Bakes")), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("category-row-bakery")));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey("category-remove")));
    await tester.tap(find.byKey(const ValueKey("category-remove")));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text("Remove category")));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(find.descendant(of: sheet, matching: find.text("Bakery")), findsNothing);
    expect(find.descendant(of: sheet, matching: find.text("Bakes")), findsNothing);
    expect(find.descendant(of: sheet, matching: find.text("Sweets")), findsOneWidget);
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
