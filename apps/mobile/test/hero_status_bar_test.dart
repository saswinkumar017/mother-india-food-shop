import "dart:convert";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/images.dart";
import "package:mother_india_mobile/core/local_cache.dart";
import "package:mother_india_mobile/core/shop_chrome.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/offers_page.dart";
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

  void expectLightIconsOverTransparentBar(WidgetTester tester) {
    final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
    final style = appBar.systemOverlayStyle;
    expect(style, isNotNull);
    expect(style!.statusBarColor, Colors.transparent);
    expect(style.statusBarIconBrightness, Brightness.light);
  }

  testWidgets("Offers hero draws under the status bar with light icons", (tester) async {
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/offers") return _json({"offers": []});
      return _json({});
    });

    await tester.pumpWidget(MaterialApp(theme: appTheme, home: const OffersPage()));
    await tester.pumpAndSettle();

    expectLightIconsOverTransparentBar(tester);
  });

  testWidgets("Visit page uses the shared cream shop header", (tester) async {
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/content/shop") {
        return _json({
          "payload": {
            "name": "Mother India Food Shop",
            "phone": "+91 86678 34495",
            "address": "Main Road",
            "hours": "Daily, 8:00 AM - 9:00 PM",
            "whatsappNumber": "+918667834495",
            "upiId": "",
            "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
          },
        });
      }
      return _json({});
    });

    await tester.pumpWidget(MaterialApp(theme: appTheme, home: const VisitPage()));
    await tester.pumpAndSettle();

    expect(find.byType(ShopTopBar), findsOneWidget);
    expect(find.byType(SliverAppBar), findsNothing);
    expect(find.text("Visit the shop"), findsOneWidget);
    expect(find.text("MOTHER INDIA"), findsOneWidget);
    expect(find.byType(CounterImage), findsNothing);
    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Image) return false;
        final provider = widget.image;
        return provider is AssetImage &&
            (provider.assetName.contains("hero-counter-sweets") ||
                provider.assetName.contains("hero-jalebi") ||
                provider.assetName.contains("shop-counter"));
      }),
      findsNothing,
    );
    expect(find.text("Sweets, savouries and hot bakery at the shop."), findsOneWidget);
  });
}
