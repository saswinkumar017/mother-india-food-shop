import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/cart.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/local_cache.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/menu_page.dart";
import "package:mother_india_mobile/features/customer/preorder_page.dart";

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

Map<String, dynamic> _product(String id, String name, String availability, int pricePaise) => {
      "id": id,
      "slug": id,
      "name": name,
      "nameTa": "",
      "description": "Fresh from the counter.",
      "categoryId": "bakery",
      "pricePaise": pricePaise,
      "imageUrl": "",
      "tags": const <String>[],
      "isFeatured": false,
      "isAvailable": availability == "available",
      "availability": availability,
    };

class _Fixture {
  final Map<String, String> statuses = {
    "coconut-bun-300": "available",
    "home-murukku": "available",
  };
  final Map<String, int> prices = {
    "coconut-bun-300": 6500,
    "home-murukku": 12000,
  };
  final Map<String, String> names = {
    "coconut-bun-300": "Coconut Bun",
    "home-murukku": "Home Murukku",
  };
  int catalogRequests = 0;
  int orderRequests = 0;
  List<String>? lastOrderKeys;
  bool offline = false;

  Map<String, dynamic>? rejectDetails;
  String? rejectMessage;

  Object _catalog() => {
        "categories": [
          {"id": "bakery", "slug": "bakery", "name": "Bakery", "nameTa": "", "sortOrder": 1, "isActive": true},
        ],
        "products": [
          for (final entry in prices.entries)
            _product(entry.key, names[entry.key] ?? entry.key, statuses[entry.key] ?? "available", entry.value),
        ],
      };
}

const _member = AuthUser(
  uid: "user-1",
  email: "customer@example.com",
  name: "Customer",
  token: "token",
  role: "regular",
  apiUid: "dev-regular-a",
);

void main() {
  late HttpClientAdapter originalAdapter;
  late _Fixture fixture;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await localCache.clearAll();
    contentRepository.reset();
    authService.current.value = _member;
    fixture = _Fixture();
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/catalog") {
        fixture.catalogRequests++;
        if (fixture.offline) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return _json(fixture._catalog());
      }
      if (options.path == "/prices") {
        final prices = {
          for (final entry in fixture.prices.entries)
            entry.key: {"pricePaise": entry.value, "offerId": null, "campaignId": null},
        };
        return _json({"prices": prices});
      }
      if (options.path == "/content/shop") {
        return _json({
          "payload": {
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
          },
        });
      }
      if (options.path == "/orders" && options.method == "POST") {
        fixture.orderRequests++;
        final headers = options.headers;
        fixture.lastOrderKeys = [
          for (final key in headers.keys)
            if (key.toLowerCase() == "idempotency-key") "${headers[key]}",
        ];
        if (fixture.rejectDetails != null) {
          // The item sells out at the moment the order reaches the counter,
          // after the basket's preflight check already passed.
          final productId = fixture.rejectDetails!["productId"];
          final availability = fixture.rejectDetails!["availability"];
          if (productId is String && availability is String) {
            fixture.statuses[productId] = availability;
          }
          return _json(
            {
              "ok": false,
              "error": "product_unavailable",
              "message": fixture.rejectMessage ?? "An item in your cart is sold out.",
              "details": fixture.rejectDetails,
            },
            status: 409,
          );
        }
        return _json({
          "order": {"id": "ord-12345", "status": "placed", "totalPaise": 6500},
          "replayed": false,
        }, status: 201);
      }
      return _json({"error": "not_found", "message": "Route not found"}, status: 404);
    });
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    authService.current.value = null;
    contentRepository.reset();
  });

  Future<ProviderContainer> pumpBasket(WidgetTester tester, List<CartLine> lines) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(cartProvider.notifier).state = lines;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: appTheme, home: const PreorderPage()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> scrollToPlace(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byKey(const Key("place-preorder")),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollToTop(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, 1400));
    await tester.pumpAndSettle();
  }

  testWidgets("a sold-out basket line is explained, blocks checkout and removing it keeps the rest", (tester) async {
    fixture.statuses["home-murukku"] = "sold_out";
    final container = await pumpBasket(tester, const [
      CartLine(productId: "coconut-bun-300", name: "Coconut Bun", pricePaise: 6500, qty: 1),
      CartLine(productId: "home-murukku", name: "Home Murukku", pricePaise: 12000, qty: 2),
    ]);

    expect(find.byKey(const Key("basket-availability-notice")), findsOneWidget);
    expect(find.text("Home Murukku is sold out. Remove it to place the rest of your basket."), findsOneWidget);
    expect(find.byKey(const ValueKey("basket-unavailable-home-murukku")), findsOneWidget);
    expect(find.text("Sold out"), findsOneWidget);
    expect(find.byKey(const ValueKey("basket-unavailable-coconut-bun-300")), findsNothing);
    expect(find.text("Coconut Bun"), findsOneWidget);

    await scrollToPlace(tester);
    expect(find.text("Remove unavailable items to continue"), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key("place-preorder"))).onPressed, isNull);
    expect(fixture.orderRequests, 0);

    await scrollToTop(tester);
    await tester.tap(find.byKey(const Key("remove-unavailable-items")));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key("basket-availability-notice")), findsNothing);
    expect(find.text("Home Murukku"), findsNothing);
    expect(find.text("Coconut Bun"), findsOneWidget);
    final remaining = container.read(cartProvider);
    expect(remaining, hasLength(1));
    expect(remaining.single.productId, "coconut-bun-300");
    expect(remaining.single.qty, 1);
    await scrollToPlace(tester);
    expect(tester.widget<FilledButton>(find.byKey(const Key("place-preorder"))).onPressed, isNotNull);
    expect(find.textContaining("Place preorder"), findsOneWidget);
    expect(fixture.orderRequests, 0);
  });

  testWidgets("a stale cart rejected by the server explains the changed line and keeps other items", (tester) async {
    final container = await pumpBasket(tester, const [
      CartLine(productId: "coconut-bun-300", name: "Coconut Bun", pricePaise: 6500, qty: 1),
      CartLine(productId: "home-murukku", name: "Home Murukku", pricePaise: 12000, qty: 2),
    ]);
    expect(find.byKey(const Key("basket-availability-notice")), findsNothing);
    await scrollToPlace(tester);
    expect(tester.widget<FilledButton>(find.byKey(const Key("place-preorder"))).onPressed, isNotNull);

    // The item sells out at the counter after the preflight check passes.
    fixture.rejectDetails = {
      "productId": "home-murukku",
      "productName": "Home Murukku",
      "availability": "sold_out",
    };
    fixture.rejectMessage = "Home Murukku is sold out. Remove it and try again.";

    await tester.tap(find.byKey(const Key("place-preorder")));
    await tester.pumpAndSettle();

    expect(fixture.orderRequests, 1);
    expect(fixture.lastOrderKeys, hasLength(1));
    expect(find.text("With the counter."), findsNothing);
    await scrollToTop(tester);
    expect(find.byKey(const Key("basket-availability-notice")), findsOneWidget);
    expect(find.text("Home Murukku is sold out. Remove it to place the rest of your basket."), findsOneWidget);
    expect(find.byKey(const ValueKey("basket-unavailable-home-murukku")), findsOneWidget);
    expect(find.text("Coconut Bun"), findsOneWidget);
    expect(container.read(cartProvider).map((line) => line.productId), ["coconut-bun-300", "home-murukku"]);
    await scrollToPlace(tester);
    expect(tester.widget<FilledButton>(find.byKey(const Key("place-preorder"))).onPressed, isNull);
  });

  testWidgets("refreshing the basket clears the block after the product is restored", (tester) async {
    fixture.statuses["home-murukku"] = "sold_out";
    await pumpBasket(tester, const [
      CartLine(productId: "coconut-bun-300", name: "Coconut Bun", pricePaise: 6500, qty: 1),
      CartLine(productId: "home-murukku", name: "Home Murukku", pricePaise: 12000, qty: 2),
    ]);
    expect(find.byKey(const Key("basket-availability-notice")), findsOneWidget);
    await scrollToPlace(tester);
    expect(tester.widget<FilledButton>(find.byKey(const Key("place-preorder"))).onPressed, isNull);

    fixture.statuses["home-murukku"] = "available";
    final requestsBefore = fixture.catalogRequests;
    await tester.tap(find.byKey(const Key("refresh-basket-availability")));
    await tester.pumpAndSettle();

    expect(fixture.catalogRequests, greaterThan(requestsBefore));
    expect(find.byKey(const Key("basket-availability-notice")), findsNothing);
    expect(find.byKey(const ValueKey("basket-unavailable-home-murukku")), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(const Key("place-preorder"))).onPressed, isNotNull);
  });

  testWidgets("offline availability check explains the problem without clearing the basket", (tester) async {
    fixture.offline = true;
    final container = await pumpBasket(tester, const [
      CartLine(productId: "coconut-bun-300", name: "Coconut Bun", pricePaise: 6500, qty: 1),
    ]);
    expect(find.text("Coconut Bun"), findsOneWidget);
    expect(container.read(cartProvider), hasLength(1));

    await tester.tap(find.byKey(const Key("refresh-basket-availability")));
    await tester.pumpAndSettle();
    expect(find.text("Could not check the live menu. Check the connection and try again."), findsOneWidget);
    expect(container.read(cartProvider), hasLength(1));
  });

  testWidgets("a menu tab mounted inactive waits until first activation to fetch", (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    Widget app(bool active) => UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: appTheme,
            home: MenuPage(onOpenBasket: () {}, active: active),
          ),
        );

    await tester.pumpWidget(app(false));
    await tester.pump();
    await tester.pump();
    expect(fixture.catalogRequests, 0);
    expect(find.text("Coconut Bun"), findsNothing);

    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(fixture.catalogRequests, greaterThan(0));
    expect(find.text("Coconut Bun"), findsOneWidget);
  });

  testWidgets("menu cards revalidate availability when the Menu tab becomes active again", (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    Widget app(bool active) => UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: appTheme,
            home: MenuPage(onOpenBasket: () {}, active: active),
          ),
        );

    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(find.text("SOLD OUT"), findsNothing);
    final requestsBefore = fixture.catalogRequests;

    fixture.statuses["coconut-bun-300"] = "sold_out";
    await tester.pumpWidget(app(false));
    await tester.pump();
    // Inactive tabs do not fetch.
    expect(fixture.catalogRequests, requestsBefore);

    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(fixture.catalogRequests, greaterThan(requestsBefore));
    expect(find.text("SOLD OUT"), findsOneWidget);
  });
}
