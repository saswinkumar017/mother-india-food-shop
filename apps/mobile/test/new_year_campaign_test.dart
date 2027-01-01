import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/new_year_campaign.dart";
import "package:mother_india_mobile/features/landing/entry_screen.dart";

Campaign _campaign(String id, String slug) => Campaign(
      id: id,
      name: slug,
      slug: slug,
      theme: null,
      hero: CampaignHero.empty,
      sections: const [],
      version: 1,
      updatedAt: DateTime.utc(2027, 1, 1),
    );

void main() {
  test("built-in New Year campaign matches only its own id or slug", () {
    expect(NewYearCampaign.isBuiltIn(id: "camp-new-year-2027-midnight"), isTrue);
    expect(NewYearCampaign.isBuiltIn(id: "new-year-2027-midnight"), isTrue);
    expect(NewYearCampaign.isBuiltIn(slug: "new-year-2027-midnight"), isTrue);
    expect(NewYearCampaign.isBuiltIn(id: "camp-christmas", slug: "christmas-at-the-counter"), isFalse);
    expect(isNewYearCampaign(_campaign("camp-new-year-2027-midnight", "new-year-2027-midnight")), isTrue);
    expect(isNewYearCampaign(_campaign("camp-christmas", "christmas-at-the-counter")), isFalse);
    expect(isNewYearCampaign(null), isFalse);
  });

  test("New Year splash is selected by campaign slug and falls back to default", () {
    final design = splashDesignFor(_campaign("camp-new-year-2027-midnight", "new-year-2027-midnight"));
    expect(design.id, "new-year-midnight");
    expect(design.asset, "assets/campaigns/new-year-splash.webp");
    expect(splashDesignFor(null).id, "default-heritage");
    expect(splashDesignFor(_campaign("camp-christmas", "christmas-at-the-counter")).id, "christmas-winter");
  });

  testWidgets("New Year campaign entry uses the static New Year splash", (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: EntryScreen(
        onEnter: () {},
        campaign: _campaign("camp-new-year-2027-midnight", "new-year-2027-midnight"),
      ),
    ));
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.byKey(const ValueKey("splash-bundled-artwork")), findsOneWidget);
    expect(find.byKey(const ValueKey("snow")), findsNothing);
    expect(find.byKey(const ValueKey("crackers-on")), findsOneWidget);
    final image = tester.widget<Image>(find.byKey(const ValueKey("splash-bundled-artwork")));
    final provider = image.image;
    expect(provider, isA<ResizeImage>());
    final asset = (provider as ResizeImage).imageProvider;
    expect(asset, isA<AssetImage>());
    expect((asset as AssetImage).assetName, "assets/campaigns/new-year-splash.webp");
  });
}
