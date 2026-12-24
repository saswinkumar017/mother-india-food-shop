import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/campaign_scope.dart";
import "package:mother_india_mobile/core/shop_chrome.dart";
import "package:mother_india_mobile/core/theme.dart";

const _christmas = CampaignPalette(
  primary: Color(0xFF0B3D2E),
  accent: Color(0xFFD4AF37),
  surface: Color(0xFF14503C),
  onSurface: Color(0xFFFBF3E3),
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test("app bars share the same toolbar height and trailing inset", () {
    expect(appTheme.appBarTheme.toolbarHeight, 64);
    expect(appTheme.appBarTheme.actionsPadding, const EdgeInsets.only(right: 8));
  });

  testWidgets("BrandMark clips the square logo asset to a true circle", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: const Scaffold(body: Center(child: BrandMark(size: 48))),
      ),
    );

    expect(find.byType(ClipOval), findsOneWidget);
    expect(tester.getSize(find.byType(BrandMark)), const Size(48, 48));
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.cover);
    expect(image.width, 48);
    expect(image.height, 48);
    expect(image.semanticLabel, "Mother India Food Shop");
  });

  testWidgets("root top bar leads with the circular mark and centres title and actions", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: const Scaffold(
          appBar: ShopTopBar(
            title: "Profile",
            subtitle: "Mother India",
            actions: [Icon(Icons.refresh_rounded)],
          ),
          body: SizedBox.shrink(),
        ),
      ),
    );

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.toolbarHeight, 64);
    expect(appBar.backgroundColor, cream);
    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text("Profile"), findsOneWidget);
    expect(find.text("MOTHER INDIA"), findsOneWidget);

    final mark = tester.getRect(find.byType(BrandMark));
    expect(mark.size, const Size(38, 38));
    final titleColumn = tester.getRect(
      find.ancestor(of: find.text("Profile"), matching: find.byType(Column)).first,
    );
    expect(titleColumn.center.dy, closeTo(mark.center.dy, 0.5));
    expect(titleColumn.left, closeTo(mark.right + 10, 0.5));
    final action = tester.getRect(find.byIcon(Icons.refresh_rounded));
    expect(action.center.dy, closeTo(mark.center.dy, 0.5));

    final title = tester.widget<Text>(find.text("Profile"));
    expect(title.style?.color, ink);
    final eyebrow = tester.widget<Text>(find.text("MOTHER INDIA"));
    expect(_contrast(eyebrow.style!.color!, cream), greaterThanOrEqualTo(4.5));
  });

  testWidgets("pushed routes replace the mark with a back button and keep the title block", (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        navigatorKey: navigator,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          appBar: ShopTopBar(title: "Your basket", subtitle: "Mother India"),
          body: SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BrandMark), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.text("Your basket"), findsOneWidget);
    expect(find.text("MOTHER INDIA"), findsOneWidget);

    final back = tester.getRect(find.byType(BackButton));
    final titleColumn = tester.getRect(
      find.ancestor(of: find.text("Your basket"), matching: find.byType(Column)).first,
    );
    expect(titleColumn.center.dy, closeTo(back.center.dy, 0.5));
    expect(titleColumn.left, greaterThan(back.right));
  });

  testWidgets("admin chrome uses the campaign command bar with readable title and eyebrow", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: CampaignScope(
          campaign: null,
          palette: _christmas,
          refresh: () async {},
          child: Theme(
            data: adminChromeThemeFor(_christmas),
            child: Builder(
              builder: (context) => const Scaffold(
                appBar: ShopTopBar(title: "Orders", subtitle: "Admin console", accentSubtitle: true),
                body: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, _christmas.primary);
    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.text("ADMIN CONSOLE"), findsOneWidget);

    final title = tester.widget<Text>(find.text("Orders"));
    expect(_contrast(title.style!.color!, _christmas.primary), greaterThanOrEqualTo(4.5));
    final eyebrow = tester.widget<Text>(find.text("ADMIN CONSOLE"));
    expect(eyebrow.style?.color, readableTextOn(_christmas.primary, preferred: _christmas.accent));
    expect(_contrast(eyebrow.style!.color!, _christmas.primary), greaterThanOrEqualTo(4.5));
  });
}
