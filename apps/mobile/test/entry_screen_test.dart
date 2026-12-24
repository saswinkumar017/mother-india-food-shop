import "dart:io";

import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/splash_artwork_cache.dart";
import "package:mother_india_mobile/features/landing/entry_screen.dart";

Campaign _campaign(String slug, {List<CampaignSection> sections = const []}) => Campaign(
      id: "camp-$slug",
      name: slug,
      slug: slug,
      theme: null,
      hero: CampaignHero.empty,
      sections: sections,
      version: 1,
      updatedAt: DateTime.utc(2026, 12, 20),
    );

Widget _host(Widget child, {bool reducedMotion = false, Size size = const Size(390, 844)}) {
  return MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: reducedMotion),
    child: MaterialApp(home: child),
  );
}

void main() {
  testWidgets("default design renders the heritage artwork and one entry button", (tester) async {
    await tester.pumpWidget(_host(EntryScreen(onEnter: () {})));
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.byKey(const ValueKey("snow")), findsNothing);
  });

  testWidgets("the Christmas campaign selects the winter design with snow", (tester) async {
    await tester.pumpWidget(_host(EntryScreen(onEnter: () {}, campaign: _campaign("christmas-at-the-counter"))));
    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.byKey(const ValueKey("snow")), findsOneWidget);
    expect(find.byKey(const ValueKey("snow-on")), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("reduced motion hides the snow", (tester) async {
    await tester.pumpWidget(_host(
      EntryScreen(onEnter: () {}, campaign: _campaign("christmas-at-the-counter")),
      reducedMotion: true,
    ));
    expect(find.byKey(const ValueKey("snow-off")), findsOneWidget);
    expect(find.byKey(const ValueKey("snow-on")), findsNothing);
  });

  testWidgets("a double tap enters only once", (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(EntryScreen(onEnter: () => taps++)));
    await tester.tap(find.text("Enter Shop"));
    await tester.tap(find.text("Enter Shop"), warnIfMissed: false);
    expect(taps, 1);
  });

  testWidgets("a restoring session shows Entering into shop and the button is inactive", (tester) async {
    await tester.pumpWidget(_host(EntryScreen(onEnter: null, buttonLabel: "Entering into shop...")));
    expect(find.text("Entering into shop..."), findsOneWidget);
    expect(find.text("Enter Shop"), findsNothing);
    final inkWell = tester.widget<InkWell>(find.byType(InkWell));
    expect(inkWell.onTap, isNull);
    await tester.tap(find.text("Entering into shop..."));
    await tester.pump();
    expect(find.text("Entering into shop..."), findsOneWidget);
  });

  testWidgets("the artwork covers the whole screen", (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_host(EntryScreen(onEnter: () {}), size: const Size(360, 800)));
    final size = tester.getSize(find.byType(Image));
    expect(size, const Size(360, 800));
  });

  testWidgets("an uploaded splash image overrides the bundled artwork while keeping the design style", (tester) async {
    final campaign = _campaign(
      "christmas-at-the-counter",
      sections: const [
        CampaignSection(
          type: "splash",
          title: "Launch screen",
          body: "",
          imageUrl: "/api/v1/media/media-splash",
          href: "",
        ),
      ],
    );
    await tester.pumpWidget(_host(EntryScreen(onEnter: () {}, campaign: campaign)));
    final image = tester.widget<Image>(find.byKey(const ValueKey("splash-custom-artwork")));
    expect(image.fit, BoxFit.cover);
    final resized = image.image as ResizeImage;
    expect(resized.width, 390);
    final provider = resized.imageProvider as NetworkImage;
    expect(provider.url, endsWith("/api/v1/media/media-splash"));
    expect(find.byKey(const ValueKey("splash-bundled-artwork")), findsNothing);
    expect(find.byKey(const ValueKey("snow")), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a saved uploaded splash file renders offline without the network image", (tester) async {
    final dir = Directory.systemTemp.createTempSync("mifs-entry-splash-");
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final bytes = File("assets/campaigns/default-splash.webp").readAsBytesSync();
    final file = File("${dir.path}/splash-pongal.img");
    file.writeAsBytesSync(bytes, flush: true);
    SharedPreferences.setMockInitialValues({
      "splash_artwork_url": mediaUrl("/api/v1/media/pongal-splash"),
      "splash_artwork_path": file.path,
    });
    final cache = SplashArtworkCache(directoryProvider: () async => dir);
    addTearDown(cache.dispose);
    await tester.runAsync(cache.init);
    final campaign = _campaign(
      "pongal-festival",
      sections: const [
        CampaignSection(
          type: "splash",
          title: "Launch screen",
          body: "",
          imageUrl: "/api/v1/media/pongal-splash",
          href: "",
        ),
      ],
    );
    await tester.pumpWidget(_host(EntryScreen(onEnter: () {}, campaign: campaign, artworkCache: cache)));
    final image = tester.widget<Image>(find.byKey(const ValueKey("splash-custom-artwork")));
    final resized = image.image as ResizeImage;
    expect(resized.width, 390);
    expect(resized.imageProvider, isA<FileImage>());
    expect(find.byKey(const ValueKey("splash-bundled-artwork")), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a splash section without an image keeps the bundled artwork", (tester) async {
    final campaign = _campaign(
      "christmas-at-the-counter",
      sections: const [
        CampaignSection(type: "splash", title: "Launch screen", body: "", imageUrl: "", href: ""),
      ],
    );
    await tester.pumpWidget(_host(EntryScreen(onEnter: () {}, campaign: campaign)));
    expect(find.byKey(const ValueKey("splash-custom-artwork")), findsNothing);
    final image = tester.widget<Image>(find.byKey(const ValueKey("splash-bundled-artwork")));
    final resized = image.image as ResizeImage;
    expect(resized.width, 390);
    expect((resized.imageProvider as AssetImage).assetName, "assets/campaigns/christmas-splash.webp");
    expect(campaign.splashImageUrl, isEmpty);
  });
}
