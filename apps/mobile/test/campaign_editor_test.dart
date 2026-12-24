import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/campaign_editor.dart";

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

Map<String, dynamic>? _bodyOf(Object? data) {
  if (data is Map) return data.cast<String, dynamic>();
  if (data is String && data.isNotEmpty) {
    final decoded = jsonDecode(data);
    return decoded is Map ? decoded.cast<String, dynamic>() : null;
  }
  return null;
}

// Smallest valid 1x1 PNG.
final _pngBytes = Uint8List.fromList(
  base64Decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="),
);

Map<String, dynamic> _campaignFixture() => {
      "id": "camp-christmas",
      "name": "Christmas at the counter",
      "slug": "christmas-at-the-counter",
      "status": "published",
      "startsAt": "2026-12-01T00:00:00.000Z",
      "endsAt": "2026-12-31T23:59:59.000Z",
      "theme": {
        "primary": "#0B3D2E",
        "accent": "#D4AF37",
        "surface": "#14503C",
        "onSurface": "#FBF3E3",
      },
      "hero": {
        "title": "Christmas at the counter",
        "subtitle": "Cakes, cookies and gift boxes",
        "imageUrl": "/images/hero-festive-sweets.jpg",
        "ctaLabel": "See the menu",
        "ctaHref": "/menu",
      },
      "sections": [
        {
          "type": "textBlock",
          "title": "Warm from the oven",
          "body": "Baked before the shutters open.",
        },
        {
          "type": "productCarousel",
          "title": "Bestsellers",
          "productIds": ["sweet-bread-320"],
        },
      ],
    };

void main() {
  late HttpClientAdapter originalAdapter;
  final requests = <RequestOptions>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    requests.clear();
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      requests.add(options);
      if (options.path == "/admin/media" && options.method == "POST") {
        return _json({
          "id": "media-1",
          "url": "/api/v1/media/media-1",
          "contentType": "image/png",
          "size": _pngBytes.length,
        }, status: 201);
      }
      if (options.path == "/catalog") {
        return _json({
          "categories": [
            {"id": "cat-bakery", "name": "Bakery", "sortOrder": 1},
          ],
          "products": [
            {
              "id": "sweet-bread-320",
              "name": "Sweet Bread 320 g",
              "categoryId": "cat-bakery",
              "pricePaise": 5500,
              "imageUrl": "sweet-bread.jpg",
            },
            {
              "id": "butter-rusk",
              "name": "Butter Rusk",
              "categoryId": "cat-bakery",
              "pricePaise": 4500,
              "imageUrl": "rusk.jpg",
            },
          ],
        });
      }
      if (options.path == "/offers") {
        return _json({
          "offers": [
            {
              "id": "o-bakery-morning",
              "title": "Bakery morning",
              "description": "10% off before noon",
              "percentBps": 1000,
              "isActive": true,
            },
          ],
        });
      }
      if (options.path == "/admin/campaigns/camp-christmas" && options.method == "PATCH") {
        return _json({"item": {..._campaignFixture(), ...?_bodyOf(options.data)}});
      }
      if (options.path == "/admin/campaigns/camp-christmas/reset" && options.method == "POST") {
        return _json({
          "item": {
            ..._campaignFixture(),
            "status": "draft",
            "discountPercent": 0,
            "discountProductIds": <String>[],
            "discountCategoryIds": <String>[],
          },
        });
      }
      if (options.path == "/admin/campaigns" && options.method == "POST") {
        return _json({"item": {"id": "camp-new", ...?_bodyOf(options.data)}}, status: 201);
      }
      return _json({"error": "not_found"}, status: 404);
    });
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    contentRepository.reset();
  });

  group("colour helpers", () {
    test("hex colours round trip and reject malformed input", () {
      expect(hexFromColor(const Color(0xFF0B3D2E)), "#0B3D2E");
      expect(normalizeHexColor(" #0b3d2e "), "#0B3D2E");
      expect(normalizeHexColor("7e1d2d"), "#7E1D2D");
      expect(normalizeHexColor("#12345"), isNull);
      expect(normalizeHexColor("#GGGGGG"), isNull);
      expect(colorFromHex("#0b3d2e", fallback: ink), const Color(0xFF0B3D2E));
    });
  });

  group("CampaignImageField", () {
    Future<void> pumpField(
      WidgetTester tester,
      TextEditingController controller, {
      Future<CampaignPickedImage?> Function()? pickImage,
      String keyName = "campaign-hero-image",
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: CampaignImageField(
                label: "Hero image",
                controller: controller,
                keyName: keyName,
                pickImage: pickImage,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets("uploads a picked image, fills the field and can be removed", (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpField(
        tester,
        controller,
        pickImage: () async => CampaignPickedImage(bytes: _pngBytes, contentType: "image/png"),
      );

      expect(find.text("No photo chosen"), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey("campaign-hero-image-upload")));
      await tester.pumpAndSettle();

      expect(controller.text, "/api/v1/media/media-1");
      final upload = requests.single;
      expect(upload.path, "/admin/media");
      expect(upload.method, "POST");
      expect(upload.contentType, startsWith("image/png"));
      expect(upload.headers["Idempotency-Key"], isNotEmpty);

      await tester.tap(find.byKey(const ValueKey("campaign-hero-image-remove")));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(find.text("No photo chosen"), findsOneWidget);
    });

    testWidgets("shows the server error when an upload is rejected", (tester) async {
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        requests.add(options);
        return _json({"error": "unsupported_media", "message": "Upload a JPEG, PNG or WebP image."}, status: 415);
      });
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpField(
        tester,
        controller,
        pickImage: () async => CampaignPickedImage(bytes: _pngBytes, contentType: "image/png"),
      );

      await tester.tap(find.byKey(const ValueKey("campaign-hero-image-upload")));
      await tester.pumpAndSettle();

      expect(controller.text, isEmpty);
      expect(find.text("Choose a JPEG, PNG or WebP image."), findsOneWidget);
    });

    testWidgets("rejects an oversized image before uploading", (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpField(
        tester,
        controller,
        pickImage: () async => CampaignPickedImage(bytes: Uint8List(900_001), contentType: "image/jpeg"),
      );

      await tester.tap(find.byKey(const ValueKey("campaign-hero-image-upload")));
      await tester.pumpAndSettle();

      expect(requests, isEmpty);
      expect(find.text("That image is too large. Choose a smaller photo."), findsOneWidget);
    });

    testWidgets("explains when the photo picker cannot open", (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpField(
        tester,
        controller,
        pickImage: () async => throw Exception("no picker"),
      );

      await tester.tap(find.byKey(const ValueKey("campaign-hero-image-upload")));
      await tester.pumpAndSettle();

      expect(requests, isEmpty);
      expect(find.text("Could not open your photos. Try choosing a photo again, or use an image link instead."), findsOneWidget);
    });
  });

  group("CampaignEditorSheet", () {
    Future<void> revealInEditor(WidgetTester tester, Finder target) async {
      final scrollable = find
          .descendant(
            of: find.byKey(const ValueKey("campaign-editor-list")),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(target, 200, scrollable: scrollable);
      await tester.pumpAndSettle();
    }

    Future<void> openEditor(WidgetTester tester, {Map<String, dynamic>? campaign}) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const ValueKey("open-editor"),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => CampaignEditorSheet(campaign: campaign),
                  ),
                  child: const Text("Open"),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey("open-editor")));
      await tester.pumpAndSettle();
    }

    testWidgets("validates required fields and auto-fills the slug", (tester) async {
      await openEditor(tester);

      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pump();
      expect(find.text("Enter a campaign name."), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey("campaign-name")), "New Year Special");
      await tester.pump();
      final slug = tester.widget<TextField>(find.byKey(const ValueKey("campaign-slug")));
      expect(slug.controller?.text, "new-year-special");
    });

    testWidgets("accepts custom hex colours and saves the whole campaign payload", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      expect(find.text("Edit campaign"), findsOneWidget);

      final previewFinder = find.byKey(const ValueKey("campaign-preview-chrome"));
      final primaryField = find.byKey(const ValueKey("campaign-primary-field"));
      await revealInEditor(tester, primaryField);
      await tester.enterText(primaryField, "#12");
      await tester.pump();
      expect(find.text("Enter a colour code like #0B3D2E."), findsOneWidget);

      await tester.enterText(primaryField, "#112233");
      await tester.pump();
      await tester.drag(find.byKey(const ValueKey("campaign-editor-list")), const Offset(0, 260));
      await tester.pumpAndSettle();
      final preview = tester.widget<Container>(previewFinder);
      expect((preview.decoration as BoxDecoration).color, const Color(0xFF112233));

      final accentField = find.byKey(const ValueKey("campaign-accent-field"));
      await revealInEditor(tester, accentField);
      await tester.enterText(accentField, "aabbcc");
      await tester.pump();

      final sections = find.byKey(const ValueKey("campaign-section-row-0"));
      await revealInEditor(tester, sections);
      expect(find.text("Warm from the oven"), findsOneWidget);
      expect(find.text("Bestsellers"), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final body = _bodyOf(patch.data)!;
      expect(body["name"], "Christmas at the counter");
      expect(body["slug"], "christmas-at-the-counter");
      expect(body["theme"]["primary"], "#112233");
      expect(body["theme"]["accent"], "#AABBCC");
      expect(body["theme"]["surface"], "#14503C");
      expect(body["theme"]["onSurface"], "#FBF3E3");
      expect((body["sections"] as List).length, 2);
      expect(body.containsKey("status"), isFalse);
    });

    testWidgets("saves a campaign discount scoped to chosen categories", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      final percent = find.byKey(const ValueKey("campaign-discount-percent"));
      await revealInEditor(tester, percent);
      await tester.enterText(percent, "12");
      await tester.pumpAndSettle();

      final categoriesScope = find.byKey(const ValueKey("campaign-discount-scope-categories"));
      await revealInEditor(tester, categoriesScope);
      await tester.tap(categoriesScope);
      await tester.pumpAndSettle();

      final category = find.byKey(const ValueKey("campaign-discount-category-cat-bakery"));
      await revealInEditor(tester, category);
      await tester.tap(category);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final body = _bodyOf(patch.data)!;
      expect(body["discountPercent"], 12);
      expect(body["discountCategoryIds"], ["cat-bakery"]);
      expect(body["discountProductIds"], isEmpty);
      expect(body.containsKey("status"), isFalse);
    });

    testWidgets("rejects a malformed discount and requires a chosen scope item", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      final percent = find.byKey(const ValueKey("campaign-discount-percent"));
      await revealInEditor(tester, percent);
      await tester.enterText(percent, "101");
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();
      expect(find.text("Enter a whole-number discount between 0 and 100."), findsOneWidget);

      await tester.enterText(percent, "10");
      await tester.pumpAndSettle();
      final productsScope = find.byKey(const ValueKey("campaign-discount-scope-products"));
      await revealInEditor(tester, productsScope);
      await tester.tap(productsScope);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();
      expect(find.text("Choose at least one product for the discount, or apply it to the whole menu."), findsOneWidget);
      expect(requests.where((request) => request.path == "/admin/campaigns/camp-christmas" && request.method == "PATCH"), isEmpty);
    });

    testWidgets("prefills a saved discount and resets the campaign after confirming", (tester) async {
      await openEditor(
        tester,
        campaign: {
          ..._campaignFixture(),
          "discountPercent": 15,
          "discountProductIds": ["sweet-bread-320"],
        },
      );
      await revealInEditor(tester, find.byKey(const ValueKey("campaign-discount-percent")));
      final percent = tester.widget<TextField>(find.byKey(const ValueKey("campaign-discount-percent")));
      expect(percent.controller?.text, "15");
      final product = find.byKey(const ValueKey("campaign-discount-product-sweet-bread-320"));
      await revealInEditor(tester, product);
      expect(tester.widget<FilterChip>(product).selected, isTrue);

      final reset = find.byKey(const ValueKey("campaign-reset"));
      await revealInEditor(tester, reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey("campaign-confirm-reset")));
      await tester.pumpAndSettle();

      final call = requests.where((request) => request.path == "/admin/campaigns/camp-christmas/reset").single;
      expect(call.method, "POST");
      expect(requests.where((request) => request.method == "PATCH"), isEmpty);
    });

    testWidgets("choosing a preset updates the colour fields and preview", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      final previewFinder = find.byKey(const ValueKey("campaign-preview-chrome"));
      final preset = find.byKey(const ValueKey("campaign-preset-Leaf green"));
      await revealInEditor(tester, preset);
      await tester.tap(preset);
      await tester.pumpAndSettle();

      final preview = tester.widget<Container>(previewFinder);
      expect((preview.decoration as BoxDecoration).color, const Color(0xFF1D5A3A));
      final primaryField = find.byKey(const ValueKey("campaign-primary-field"));
      await revealInEditor(tester, primaryField);
      final primary = tester.widget<TextField>(primaryField);
      expect(primary.controller?.text, "#1D5A3A");
    });

    testWidgets("reorders sections and sends the new order when saved", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      await revealInEditor(tester, find.byKey(const ValueKey("campaign-section-down-0")));
      await tester.tap(find.byKey(const ValueKey("campaign-section-down-0")));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final sections = (_bodyOf(patch.data)!["sections"] as List).cast<Map>();
      expect(sections.first["type"], "productCarousel");
      expect(sections.last["type"], "textBlock");
    });

    testWidgets("turns on the campaign offer popup and saves it", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      final toggle = find.byKey(const ValueKey("campaign-offer-popup-toggle"));
      await revealInEditor(tester, toggle);
      expect(find.text("Offer popup"), findsOneWidget);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final sections = (_bodyOf(patch.data)!["sections"] as List).cast<Map>();
      expect(sections.where((section) => section["type"] == "offerPopup").length, 1);
    });

    testWidgets("prefills an existing offer popup and removes it when switched off", (tester) async {
      final campaign = _campaignFixture();
      (campaign["sections"] as List).add({"type": "offerPopup"});
      await openEditor(tester, campaign: campaign);
      final toggle = find.byKey(const ValueKey("campaign-offer-popup-toggle"));
      await revealInEditor(tester, toggle);
      expect(tester.widget<Switch>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final sections = (_bodyOf(patch.data)!["sections"] as List).cast<Map>();
      expect(sections.where((section) => section["type"] == "offerPopup"), isEmpty);
    });

    testWidgets("exposes a splash image picker and saves uploaded artwork", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      await revealInEditor(tester, find.byKey(const ValueKey("campaign-splash-image-upload")));
      expect(find.text("Opening screen photo"), findsOneWidget);
      expect(find.textContaining("Christmas winter"), findsOneWidget);
      expect(find.byKey(const ValueKey("campaign-splash-image-upload")), findsOneWidget);

      final toggle = find.byKey(const ValueKey("campaign-splash-image-link-toggle"));
      await revealInEditor(tester, toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final splashField = find.byKey(const ValueKey("campaign-splash-image-url"));
      await revealInEditor(tester, splashField);
      await tester.enterText(splashField, "/api/v1/media/media-splash");
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final sections = (_bodyOf(patch.data)!["sections"] as List).cast<Map>();
      expect(sections.length, 3);
      expect(sections.last["type"], "splash");
      expect(sections.last["imageUrl"], "/api/v1/media/media-splash");
    });

    testWidgets("prefills an existing splash image and removes it when cleared", (tester) async {
      final campaign = _campaignFixture();
      (campaign["sections"] as List).add({
        "type": "splash",
        "title": "Christmas launch screen",
        "imageUrl": "/api/v1/media/media-old",
        "customFlag": true,
      });
      await openEditor(tester, campaign: campaign);
      await revealInEditor(tester, find.byKey(const ValueKey("campaign-splash-image-remove")));
      final toggle = find.byKey(const ValueKey("campaign-splash-image-link-toggle"));
      await revealInEditor(tester, toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final splashField = find.byKey(const ValueKey("campaign-splash-image-url"));
      await revealInEditor(tester, splashField);
      expect(tester.widget<TextField>(splashField).controller?.text, "/api/v1/media/media-old");

      final remove = find.byKey(const ValueKey("campaign-splash-image-remove"));
      await revealInEditor(tester, remove);
      await tester.tap(remove);
      await tester.pump();
      expect(tester.widget<TextField>(splashField).controller?.text, isEmpty);

      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final sections = (_bodyOf(patch.data)!["sections"] as List).cast<Map>();
      final splash = sections.firstWhere((section) => section["type"] == "splash");
      expect(splash.containsKey("imageUrl"), isFalse);
      expect(splash["title"], "Christmas launch screen");
      expect(splash["customFlag"], isTrue);
    });

    testWidgets("lets the admin choose a standard page for the button", (tester) async {
      await openEditor(tester, campaign: _campaignFixture());
      final destination = find.byKey(const ValueKey("campaign-cta-destination"));
      await revealInEditor(tester, destination);
      await tester.tap(destination);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Offers").last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey("campaign-save")));
      await tester.pumpAndSettle();

      final patch = requests.where((request) => request.path == "/admin/campaigns/camp-christmas").single;
      final hero = (_bodyOf(patch.data)!["hero"] as Map).cast<String, dynamic>();
      expect(hero["ctaHref"], "/offers");
    });
  });

  group("CampaignSectionEditorPage", () {
    Future<Map<String, dynamic>? Function()> openSection(
      WidgetTester tester,
      String type, {
      Map<String, dynamic>? initial,
    }) async {
      Map<String, dynamic>? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const ValueKey("open-section"),
                  onPressed: () async {
                    result = await Navigator.of(context).push<Map<String, dynamic>>(
                      MaterialPageRoute(
                        builder: (_) => CampaignSectionEditorPage(type: type, initial: initial),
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
      await tester.tap(find.byKey(const ValueKey("open-section")));
      await tester.pumpAndSettle();
      return () => result;
    }

    testWidgets("edits a text block with validation", (tester) async {
      final result = await openSection(tester, "textBlock");
      expect(find.text("Edit text"), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pump();
      expect(find.text("Enter a section title."), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey("section-title")), "Festival box");
      await tester.enterText(find.byKey(const ValueKey("section-body")), "Gift hampers packed at the counter.");
      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pumpAndSettle();

      final saved = result();
      expect(saved?["type"], "textBlock");
      expect(saved?["title"], "Festival box");
      expect(saved?["body"], "Gift hampers packed at the counter.");
    });

    testWidgets("lets an admin choose products for a carousel", (tester) async {
      final result = await openSection(tester, "productCarousel");
      expect(find.text("Sweet Bread 320 g"), findsOneWidget);
      expect(find.text("Butter Rusk"), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pump();
      expect(find.text("Choose at least one product."), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey("section-title")), "Bestsellers");
      await tester.tap(find.byKey(const ValueKey("section-product-butter-rusk")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pumpAndSettle();

      final saved = result();
      expect(saved?["type"], "productCarousel");
      expect(saved?["title"], "Bestsellers");
      expect(saved?["productIds"], ["butter-rusk"]);
    });

    testWidgets("lets an admin choose offers for an offer grid", (tester) async {
      final result = await openSection(tester, "offerGrid");
      expect(find.text("Bakery morning"), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey("section-offer-o-bakery-morning")));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pumpAndSettle();

      final saved = result();
      expect(saved?["type"], "offerGrid");
      expect(saved?["offerIds"], ["o-bakery-morning"]);
    });

    testWidgets("edits a splash section image and keeps extra fields", (tester) async {
      final result = await openSection(
        tester,
        "splash",
        initial: {
          "type": "splash",
          "title": "Launch screen",
          "imageUrl": "/api/v1/media/media-old",
          "weight": 3,
        },
      );
      final toggle = find.byKey(const ValueKey("section-splash-image-link-toggle"));
      await tester.scrollUntilVisible(toggle, 180, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey("section-splash-image-url"));
      await tester.scrollUntilVisible(field, 180, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller?.text, "/api/v1/media/media-old");

      await tester.enterText(field, "/api/v1/media/media-new");
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pumpAndSettle();

      final saved = result();
      expect(saved?["type"], "splash");
      expect(saved?["title"], "Launch screen");
      expect(saved?["imageUrl"], "/api/v1/media/media-new");
      expect(saved?["weight"], 3);
    });

    testWidgets("keeps unknown section fields when editing its title", (tester) async {
      final result = await openSection(
        tester,
        "customWidget",
        initial: {"type": "customWidget", "title": "Old", "weight": 2},
      );
      await tester.enterText(find.byKey(const ValueKey("section-title")), "New");
      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pumpAndSettle();

      final saved = result();
      expect(saved?["type"], "customWidget");
      expect(saved?["title"], "New");
      expect(saved?["weight"], 2);
    });

    testWidgets("lets the admin pick a standard page for a photo banner", (tester) async {
      final result = await openSection(tester, "banner");
      await tester.enterText(find.byKey(const ValueKey("section-title")), "Festival box");
      final destination = find.byKey(const ValueKey("section-href-destination"));
      await tester.scrollUntilVisible(destination, 180, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(destination);
      await tester.pumpAndSettle();
      await tester.tap(find.text("Visit us").last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey("section-save")));
      await tester.pumpAndSettle();

      final saved = result();
      expect(saved?["type"], "banner");
      expect(saved?["title"], "Festival box");
      expect(saved?["href"], "/visit");
    });
  });
}
