import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/cart.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/floating_nav_bar.dart";
import "package:mother_india_mobile/core/local_cache.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/admin_shell.dart";
import "package:mother_india_mobile/features/admin/admin_usage_page.dart";
import "package:mother_india_mobile/features/chat/admin_chat_inbox_page.dart";
import "package:mother_india_mobile/features/chat/chat_page.dart";
import "package:mother_india_mobile/features/customer/customer_shell.dart";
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

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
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

const _admin = AuthUser(
  uid: "user-admin",
  email: "owner@example.com",
  name: "Owner",
  token: "token",
  role: "admin",
  apiUid: "dev-admin",
);

const _developer = AuthUser(
  uid: "user-developer",
  email: "saswinkumar17@gmail.com",
  name: "Developer",
  token: "token",
  role: "developer",
  apiUid: "dev-developer",
);

Finder _navItem(String label) => find.byKey(ValueKey("floating-nav-$label"));

Finder _inNav(String label, Finder matching) => find.descendant(of: _navItem(label), matching: matching);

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

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await localCache.clearAll();
    contentRepository.reset();
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      switch (options.path) {
        case "/catalog":
          return _json({"categories": [], "products": []});
        case "/prices":
          return _json({"prices": {}});
        case "/offers":
          return _json({"offers": []});
        case "/content/shop":
          return _json({
            "payload": {
              "name": "Mother India Food Shop",
              "phone": "+91 86678 34495",
              "address": "Main Road",
              "hours": "Daily, 8:00 AM - 9:00 PM",
              "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
              "whatsappNumber": "+918667834495",
              "upiId": "shop@okaxis",
            },
          });
        case "/me":
          return _json({
            "customer": {"uid": _customer.uid, "name": _customer.name, "phone": ""},
            "session": {"role": "regular", "isAdmin": false},
            "orders": [],
          });
        case "/admin/cloudflare-usage":
          return _json({
            "day": "2026-12-25",
            "apiRequestsToday": 250,
            "limits": {
              "workerRequestsPerDay": 100000,
              "workerCpuMsPerInvocation": 10,
              "d1RowsReadPerDay": 5000000,
              "d1RowsWrittenPerDay": 100000,
              "d1StorageMb": 500,
              "d1TotalStorageGb": 5,
              "resetUtc": "00:00 UTC",
            },
            "trackingNote": "API requests recorded by this app today.",
          });
        default:
          return _json({});
      }
    });
  });

  tearDown(() async {
    apiClient.dio.httpClientAdapter = originalAdapter;
    authService.current.value = null;
    contentRepository.reset();
  });

  testWidgets("customer shell uses the floating pill and switches every tab", (tester) async {
    _usePhoneSize(tester);
    authService.current.value = _customer;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: appTheme,
          home: const CustomerShell(),
        ),
      ),
    );
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.extendBody, isTrue);
    expect(scaffold.bottomNavigationBar, isA<FloatingNavBar>());
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 0);
    expect(_inNav("Home", find.byIcon(Icons.storefront_rounded)), findsOneWidget);
    final navBar = tester.widget<FloatingNavBar>(find.byType(FloatingNavBar));
    expect(
      navBar.destinations.map((destination) => destination.label).toList(),
      ["Home", "Menu", "Chat", "Orders", "Profile"],
    );

    await tester.tap(_navItem("Menu"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 1);
    expect(_inNav("Menu", find.byIcon(Icons.grid_view_rounded)), findsOneWidget);
    expect(_inNav("Home", find.byIcon(Icons.storefront_outlined)), findsOneWidget);

    await tester.tap(_navItem("Orders"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 2);
    expect(_inNav("Orders", find.byIcon(Icons.receipt_long_rounded)), findsOneWidget);

    await tester.tap(_navItem("Chat"));
    await _pumpFrames(tester);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text("Chat with the shop"), findsOneWidget);
    // The pushed chat route covers the shell and owns the visible top bar.
    expect(find.byType(FloatingNavBar).hitTestable(), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(ChatPage), findsNothing);
    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 2);
    expect(_inNav("Orders", find.byIcon(Icons.receipt_long_rounded)), findsOneWidget);

    await tester.tap(_navItem("Profile"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 3);
    expect(_inNav("Profile", find.byIcon(Icons.person_rounded)), findsOneWidget);
    expect(find.text("Your account"), findsOneWidget);
    expect(find.text("Chat with the shop"), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets("customer Menu basket button clears the floating navigation bar", (tester) async {
    _usePhoneSize(tester);
    authService.current.value = _customer;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(cartProvider.notifier).state = const [
      CartLine(productId: "p-1", name: "Gulab Jamun", pricePaise: 12000, qty: 2),
    ];

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: appTheme,
          home: const CustomerShell(),
        ),
      ),
    );
    await _pumpFrames(tester);
    await tester.tap(_navItem("Menu"));
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);

    final fabFinder = find.byType(FloatingActionButton);
    expect(fabFinder, findsOneWidget);
    expect(find.descendant(of: fabFinder, matching: find.textContaining("Basket")), findsOneWidget);
    final fabRect = tester.getRect(fabFinder);
    final navRect = tester.getRect(find.byType(FloatingNavBar));
    expect(fabRect.bottom, lessThanOrEqualTo(navRect.top));
    expect(fabFinder.hitTestable(), findsOneWidget);
  });

  testWidgets("admin shell uses the campaign-painted floating pill and switches every tab", (tester) async {
    _usePhoneSize(tester);
    authService.current.value = _admin;
    var openedCustomerView = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: appTheme,
          home: AdminShell(onCustomerView: () => openedCustomerView = true),
        ),
      ),
    );
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.extendBody, isTrue);
    expect(scaffold.bottomNavigationBar, isA<FloatingNavBar>());
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 0);
    expect(_inNav("Dashboard", find.byIcon(Icons.space_dashboard_rounded)), findsOneWidget);
    // Admin chrome paints selected labels from the palette, not the customer maroon.
    expect(tester.widget<Text>(find.text("Dashboard").last).style?.color, paper);

    await tester.tap(_navItem("Orders"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 1);
    expect(_inNav("Orders", find.byIcon(Icons.receipt_long_rounded)), findsOneWidget);
    expect(find.text("No preorders yet."), findsOneWidget);

    await tester.tap(_navItem("Catalogue"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 2);
    expect(_inNav("Catalogue", find.byIcon(Icons.inventory_2_rounded)), findsOneWidget);

    await tester.tap(_navItem("Chat"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 3);
    expect(_inNav("Chat", find.byIcon(Icons.forum_rounded)), findsOneWidget);
    expect(find.byType(AdminChatInboxPage), findsOneWidget);
    expect(find.text("No conversations yet"), findsOneWidget);

    await tester.tap(_navItem("More"));
    await _pumpFrames(tester);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 4);
    expect(_inNav("More", find.byIcon(Icons.grid_view_rounded)), findsOneWidget);
    expect(find.text("SHOP TOOLS"), findsOneWidget);
    expect(find.text("Customer messages"), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text("Open customer view"), 200);
    await _pumpFrames(tester);
    await tester.tap(find.text("Open customer view"));
    await _pumpFrames(tester);
    expect(openedCustomerView, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets("developer shell shows developer tools and Cloudflare usage", (tester) async {
    _usePhoneSize(tester);
    authService.current.value = _developer;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: appTheme,
          home: AdminShell(onCustomerView: () {}),
        ),
      ),
    );
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.text("DEVELOPER"), findsOneWidget);

    await tester.tap(_navItem("More"));
    await _pumpFrames(tester);
    expect(find.text("Cloudflare usage"), findsOneWidget);
    await tester.scrollUntilVisible(find.text("Cloudflare usage"), 160);
    await _pumpFrames(tester);
    await tester.tap(find.text("Cloudflare usage"));
    await _pumpFrames(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AdminCloudflareUsagePage), findsOneWidget);
    expect(find.text("CLOUDFLARE FREE-PLAN LIMITS"), findsOneWidget);
    expect(find.text("250"), findsOneWidget);
    expect(find.text("100,000 / day"), findsNWidgets(2));
    expect(find.text("5,000,000 / day"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("quick-add notice shows the item without covering the Menu or basket", (tester) async {
    _usePhoneSize(tester);
    tester.view.physicalSize = const Size(480, 760);
    authService.current.value = _customer;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      switch (options.path) {
        case "/catalog":
          return _json({
            "categories": [
              {"id": "bakery", "slug": "bakery", "name": "Bakery", "nameTa": "", "sortOrder": 1, "isActive": true},
            ],
            "products": [
              {
                "id": "coconut-bun",
                "slug": "coconut-bun",
                "name": "Coconut Bun",
                "nameTa": "",
                "description": "Fresh from the bakery",
                "categoryId": "bakery",
                "pricePaise": 6500,
                "imageUrl": "",
                "tags": <String>[],
                "isFeatured": false,
                "isAvailable": true,
                "availability": "available",
              },
            ],
          });
        case "/prices":
          return _json({"prices": <String, dynamic>{}});
        case "/offers":
          return _json({"offers": <dynamic>[]});
        case "/content/shop":
          return _json({
            "payload": {
              "name": "Mother India Food Shop",
              "phone": "+91 86678 34495",
              "address": "Woraiyur, Tiruchirappalli",
              "hours": "Daily, 8:00 AM - 9:00 PM",
              "mapUrl": "",
              "whatsappNumber": "+918667834495",
              "upiId": "shop@okaxis",
            },
          });
        case "/me":
          return _json({
            "customer": {"uid": _customer.uid, "name": _customer.name, "phone": ""},
            "session": {"role": "regular", "isAdmin": false},
            "orders": <dynamic>[],
          });
        default:
          return _json({});
      }
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: appTheme, home: const CustomerShell()),
      ),
    );
    await _pumpFrames(tester);
    await tester.tap(_navItem("Menu"));
    await _pumpFrames(tester);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text("Coconut Bun added to the basket"), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    final noticeRect = tester.getRect(find.text("Coconut Bun added to the basket"));
    final cardNameRect = tester.getRect(find.text("Coconut Bun"));
    expect(noticeRect.bottom, lessThanOrEqualTo(cardNameRect.top));
    final fabFinder = find.byType(FloatingActionButton);
    expect(fabFinder, findsOneWidget);
    final fabRect = tester.getRect(fabFinder);
    final navRect = tester.getRect(find.byType(FloatingNavBar));
    expect(fabRect.bottom, lessThanOrEqualTo(navRect.top));
    expect(find.descendant(of: fabFinder, matching: find.textContaining("Basket")), findsOneWidget);
    expect(fabFinder.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
