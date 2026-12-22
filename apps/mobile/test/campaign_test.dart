import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/campaign_view.dart";

const _theme = CampaignTheme(
  primary: "#7e1d2d",
  accent: "#d99a1e",
  surface: "#fbf3e3",
  onSurface: "#fff8e7",
);

const _menu = MenuContent(
  categories: [],
  products: [
    Product(
      id: "sweet-bread-320",
      name: "Sweet Bread 320 g",
      nameTa: "",
      description: "",
      categoryId: "cat-bakery",
      pricePaise: 5500,
      imageUrl: "sweet-bread.jpg",
    ),
    Product(
      id: "butter-rusk",
      name: "Butter Rusk",
      nameTa: "",
      description: "",
      categoryId: "cat-bakery",
      pricePaise: 4500,
      imageUrl: "rusk.jpg",
    ),
  ],
);

const _offers = [
  Offer(
    id: "o-bakery-morning",
    title: "Bakery morning",
    titleTa: "",
    description: "10% off before noon",
    percentBps: 1000,
    flatOffPaise: 0,
    isActive: true,
    bannerImageUrl: "",
  ),
];

Campaign _campaign() => Campaign(
      id: "camp-bakery",
      name: "Morning bakery",
      slug: "morning-bakery",
      theme: _theme,
      hero: const CampaignHero(
        title: "Warm from the oven",
        subtitle: "Breads, rusks and puffs, baked before the shutters open.",
        imageUrl: "",
        ctaLabel: "See the menu",
        ctaHref: "/menu",
      ),
      sections: const [
        CampaignSection(
          type: "productCarousel",
          title: "Morning bakes",
          body: "",
          imageUrl: "",
          href: "",
          productIds: ["sweet-bread-320", "butter-rusk"],
        ),
        CampaignSection(
          type: "offerGrid",
          title: "Before noon",
          body: "",
          imageUrl: "",
          href: "",
          offerIds: ["o-bakery-morning"],
        ),
        CampaignSection(type: "regularOffers", title: "Legacy block", body: "", imageUrl: "", href: ""),
        CampaignSection(
          type: "textBlock",
          title: "Baked here, daily",
          body: "Our bakery runs on the same morning schedule as the sweet counter.",
          imageUrl: "",
          href: "",
        ),
        CampaignSection(type: "futureWebBlock", title: "Unknown", body: "", imageUrl: "", href: ""),
      ],
      version: 3,
      updatedAt: DateTime.utc(2026, 12, 14, 18, 10, 24),
      startsAt: DateTime.utc(2024, 1, 1),
      endsAt: DateTime.utc(2100, 1, 1),
    );

void main() {
  group("campaign model", () {
    test("reads the public payload including schedule, theme and sections", () {
      final campaign = Campaign.fromMap({
        "id": "camp-bakery",
        "name": "Morning bakery",
        "slug": "morning-bakery",
        "theme": {
          "primary": "#7e1d2d",
          "accent": "#d99a1e",
          "surface": "#fbf3e3",
          "onSurface": "#fff8e7",
        },
        "hero": {
          "title": "Warm from the oven",
          "subtitle": "Breads and puffs",
          "imageUrl": "/images/shop-counter.jpg",
          "ctaLabel": "See the menu",
          "ctaHref": "/menu",
        },
        "sections": [
          {"type": "productCarousel", "title": "Morning bakes", "productIds": ["sweet-bread-320"]},
          {"type": "futureBlock", "title": "Ignored on this build"},
        ],
        "version": 3,
        "updatedAt": "2026-12-14T18:10:24.056Z",
        "startsAt": "2024-01-01T00:00:00.000Z",
        "endsAt": "2100-01-01T00:00:00.000Z",
      });

      expect(campaign.theme?.primary, "#7e1d2d");
      expect(campaign.hero.title, "Warm from the oven");
      expect(campaign.sections, hasLength(2));
      expect(campaign.sections.first.productIds, ["sweet-bread-320"]);
      expect(campaign.version, 3);
      expect(campaign.updatedAt, DateTime.utc(2026, 12, 14, 18, 10, 24, 56));
    });

    test("the schedule hides a campaign before and after its window", () {
      final campaign = Campaign.fromMap({
        "id": "c",
        "startsAt": "2026-01-01T00:00:00.000Z",
        "endsAt": "2026-02-01T00:00:00.000Z",
      });

      expect(campaign.isLiveAt(DateTime.utc(2025, 12, 31, 23, 59)), isFalse);
      expect(campaign.isLiveAt(DateTime.utc(2026, 1, 15)), isTrue);
      expect(campaign.isLiveAt(DateTime.utc(2026, 2, 1)), isFalse);
    });

    test("a campaign with no window is live", () {
      expect(Campaign.fromMap({"id": "c"}).isLiveAt(DateTime.now()), isTrue);
    });

    test("the shop keeps the default theme it is given", () {
      final shop = Shop.fromMap({
        "name": "Mother India Food Shop",
        "defaultTheme": {
          "primary": "#7e1d2d",
          "accent": "#d99a1e",
          "surface": "#fbf3e3",
          "onSurface": "#2a1a13",
        },
      });
      expect(shop.defaultTheme?.onSurface, "#2a1a13");
    });
  });

  group("campaign palette", () {
    test("bad or missing colours fall back instead of throwing", () {
      expect(colorFromHex("#7e1d2d", fallback: ink), const Color(0xFF7E1D2D));
      expect(colorFromHex("nope", fallback: ink), ink);
      expect(CampaignPalette.fromTheme(null), CampaignPalette.base);
    });

    test("unreadable campaign text is replaced with a legible colour", () {
      // The seed campaign's onSurface is cream on a cream surface.
      expect(
        readableTextOn(const Color(0xFFFBF3E3), preferred: const Color(0xFFFFF8E7)),
        ink,
      );
      expect(readableTextOn(maroon, preferred: paper), paper);
    });

    test("the campaign theme carries the published palette into chrome", () {
      final palette = CampaignPalette.fromTheme(_theme);
      final theme = campaignThemeFor(palette);
      expect(theme.colorScheme.primary, palette.primary);
      expect(theme.colorScheme.secondary, palette.accent);
      // Campaign chrome changes but the page stays the fixed cream surface.
      expect(theme.scaffoldBackgroundColor, cream);
      expect(theme.colorScheme.surface, appTheme.colorScheme.surface);
      expect(theme.filledButtonTheme.style?.backgroundColor?.resolve({}), palette.primary);
      expect(theme.colorScheme.onSurface, ink);
    });
  });

  group("campaign home blocks", () {
    Future<void> pumpContent(WidgetTester tester, {VoidCallback? onMenu}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CampaignHomeContent(
                campaign: _campaign(),
                palette: CampaignPalette.fromTheme(_theme),
                menu: _menu,
                prices: const {"sweet-bread-320": 5500, "butter-rusk": 4500},
                offers: _offers,
                onOpenMenu: onMenu ?? () {},
                onOpenOffers: () {},
                onOpenVisit: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets("renders the hero and known sections, skips legacy and unknown blocks", (tester) async {
      await pumpContent(tester);

      expect(find.text("Warm from the oven"), findsOneWidget);
      expect(find.text("Morning bakes"), findsOneWidget);
      expect(find.text("Sweet Bread 320 g"), findsOneWidget);
      expect(find.text("Bakery morning"), findsOneWidget);
      expect(find.text("Before noon"), findsOneWidget);
      expect(find.text("Baked here, daily"), findsOneWidget);
      expect(find.text("Legacy block"), findsNothing);
      expect(find.text("Unknown"), findsNothing);
    });

    testWidgets("the campaign CTA opens the menu", (tester) async {
      var opened = 0;
      await pumpContent(tester, onMenu: () => opened++);
      await tester.tap(find.text("See the menu"));
      await tester.pump();
      expect(opened, 1);
    });
  });
}
