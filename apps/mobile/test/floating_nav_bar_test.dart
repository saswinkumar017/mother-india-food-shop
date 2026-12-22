import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/floating_nav_bar.dart";
import "package:mother_india_mobile/core/theme.dart";

const _destinations = [
  FloatingNavDestination(label: "Home", icon: Icons.storefront_outlined, selectedIcon: Icons.storefront_rounded),
  FloatingNavDestination(label: "Menu", icon: Icons.grid_view_outlined, selectedIcon: Icons.grid_view_rounded),
  FloatingNavDestination(label: "Orders", icon: Icons.receipt_long_outlined, selectedIcon: Icons.receipt_long_rounded),
  FloatingNavDestination(label: "Chat", icon: Icons.forum_outlined, selectedIcon: Icons.forum_rounded),
  FloatingNavDestination(label: "Profile", icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded),
];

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

class _BarHarness extends StatefulWidget {
  const _BarHarness({
    required this.theme,
    this.initialIndex = 0,
    this.safeBottom = 24,
    this.size = const Size(360, 720),
  });

  final ThemeData theme;
  final int initialIndex;
  final double safeBottom;
  final Size size;

  @override
  State<_BarHarness> createState() => _BarHarnessState();
}

class _BarHarnessState extends State<_BarHarness> {
  late int _index = widget.initialIndex;
  double? bodyBottomPadding;
  double? clearance;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: widget.theme,
      home: MediaQuery(
        data: MediaQueryData(size: widget.size, padding: EdgeInsets.only(bottom: widget.safeBottom)),
        child: Scaffold(
          extendBody: true,
          body: Builder(
            builder: (context) {
              bodyBottomPadding = MediaQuery.paddingOf(context).bottom;
              clearance = floatingNavClearance(context);
              return const SizedBox.expand();
            },
          ),
          bottomNavigationBar: FloatingNavBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: _destinations,
          ),
        ),
      ),
    );
  }
}

Finder _item(String label) => find.byKey(ValueKey("floating-nav-$label"));

void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Finder _inItem(String label, Finder matching) => find.descendant(of: _item(label), matching: matching);

Color? _labelColor(WidgetTester tester, String label) => tester.widget<Text>(find.text(label)).style?.color;

Color? _indicatorColor(WidgetTester tester, String label) {
  final box = tester.widget<AnimatedContainer>(_inItem(label, find.byType(AnimatedContainer)));
  return (box.decoration as BoxDecoration?)?.color;
}

void main() {
  testWidgets("renders every destination label", (tester) async {
    await tester.pumpWidget(_BarHarness(theme: appTheme));

    for (final destination in _destinations) {
      expect(find.text(destination.label), findsOneWidget);
      expect(_item(destination.label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets("tapping a destination moves the highlight and swaps to the selected icon", (tester) async {
    await tester.pumpWidget(_BarHarness(theme: appTheme));

    expect(_inItem("Home", find.byIcon(Icons.storefront_rounded)), findsOneWidget);
    expect(_inItem("Menu", find.byIcon(Icons.grid_view_outlined)), findsOneWidget);
    expect(_indicatorColor(tester, "Home"), marigold.withValues(alpha: 0.28));
    expect(_indicatorColor(tester, "Menu"), Colors.transparent);

    await tester.tap(_item("Menu"));
    await tester.pumpAndSettle();

    expect(_inItem("Home", find.byIcon(Icons.storefront_outlined)), findsOneWidget);
    expect(_inItem("Menu", find.byIcon(Icons.grid_view_rounded)), findsOneWidget);
    expect(_indicatorColor(tester, "Home"), Colors.transparent);
    expect(_indicatorColor(tester, "Menu"), marigold.withValues(alpha: 0.28));
    expect(_labelColor(tester, "Menu"), maroon);
    expect(_labelColor(tester, "Home"), muted);

    await tester.tap(_item("Profile"));
    await tester.pumpAndSettle();

    expect(_inItem("Profile", find.byIcon(Icons.person_rounded)), findsOneWidget);
    expect(_indicatorColor(tester, "Profile"), marigold.withValues(alpha: 0.28));
    expect(_indicatorColor(tester, "Menu"), Colors.transparent);

    await tester.tap(_item("Chat"));
    await tester.pumpAndSettle();

    expect(_inItem("Chat", find.byIcon(Icons.forum_rounded)), findsOneWidget);
    expect(_indicatorColor(tester, "Chat"), marigold.withValues(alpha: 0.28));
    expect(_indicatorColor(tester, "Profile"), Colors.transparent);
  });

  testWidgets("each destination is one semantics button with its selected state", (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_BarHarness(theme: appTheme, initialIndex: 1));

      for (var i = 0; i < _destinations.length; i++) {
        final label = _destinations[i].label;
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(
          node,
          isSemantics(label: label, isButton: true, hasTapAction: true, isSelected: i == 1, hasSelectedState: true),
          reason: label,
        );
      }

      tester.semantics.tap(find.semantics.byLabel("Orders"));
      await tester.pumpAndSettle();

      expect(tester.getSemantics(find.bySemanticsLabel("Orders")), isSemantics(isSelected: true));
      expect(tester.getSemantics(find.bySemanticsLabel("Menu")), isSemantics(isSelected: false));
      expect(_inItem("Orders", find.byIcon(Icons.receipt_long_rounded)), findsOneWidget);
    } finally {
      handle.dispose();
    }
  });

  testWidgets("sits as a 68px pill inset from both edges above the safe area, with body content reaching under it", (tester) async {
    _useScreen(tester, const Size(360, 720));
    await tester.pumpWidget(_BarHarness(theme: appTheme));
    final state = tester.state<_BarHarnessState>(find.byType(_BarHarness));

    final pill = tester.getRect(find.descendant(of: find.byType(FloatingNavBar), matching: find.byType(ClipRRect)));
    expect(pill.left, 16);
    expect(pill.right, 360 - 16);
    expect(pill.height, FloatingNavBar.barHeight);
    expect(pill.bottom, 720 - 24 - 14);

    expect(find.descendant(of: find.byType(FloatingNavBar), matching: find.byType(BackdropFilter)), findsOneWidget);
    expect(state.bodyBottomPadding, 24 + 14 + FloatingNavBar.barHeight);
    expect(state.clearance, state.bodyBottomPadding! + 16);
    // Scroll clearance leaves the last line 16px above the pill's top edge.
    expect(720 - state.clearance!, pill.top - 16);
  });

  testWidgets("keeps all labels readable on a narrow phone without overflow", (tester) async {
    _useScreen(tester, const Size(320, 568));
    await tester.pumpWidget(_BarHarness(theme: appTheme, safeBottom: 0, size: const Size(320, 568)));

    expect(tester.takeException(), isNull);
    for (final destination in _destinations) {
      expect(find.text(destination.label), findsOneWidget);
    }
  });

  testWidgets("customer theme reads the maroon/marigold brand and the active campaign palette", (tester) async {
    await tester.pumpWidget(_BarHarness(theme: campaignThemeFor(_christmas)));

    expect(_indicatorColor(tester, "Home"), _christmas.accent.withValues(alpha: 0.28));
    expect(_labelColor(tester, "Home"), _christmas.primary);
    expect(_labelColor(tester, "Menu"), muted);
    expect(tester.widget<Icon>(_inItem("Home", find.byIcon(Icons.storefront_rounded))).color, _christmas.primary);
    expect(tester.widget<Icon>(_inItem("Menu", find.byIcon(Icons.grid_view_outlined))).color, muted);
    expect(_contrast(_labelColor(tester, "Home")!, paper), greaterThanOrEqualTo(4.5));
  });

  testWidgets("admin chrome paints the pill from the live campaign palette with legible labels", (tester) async {
    await tester.pumpWidget(_BarHarness(theme: adminChromeThemeFor(_christmas)));
    final chromeText = readableTextOn(_christmas.primary, preferred: paper);

    for (final label in ["Home", "Menu", "Orders", "Chat", "Profile"]) {
      expect(find.text(label), findsOneWidget);
    }
    final selectedInk = _labelColor(tester, "Home")!;
    final unselectedInk = _labelColor(tester, "Menu")!;
    expect(selectedInk, chromeText);
    expect(unselectedInk, chromeText.withValues(alpha: 0.72));
    expect(_contrast(selectedInk, _christmas.primary), greaterThanOrEqualTo(4.5));
    expect(_contrast(unselectedInk, _christmas.primary), greaterThanOrEqualTo(4.5));
    expect(_indicatorColor(tester, "Home"), _christmas.accent.withValues(alpha: 0.32));
    expect(tester.widget<Icon>(_inItem("Home", find.byIcon(Icons.storefront_rounded))).color, selectedInk);
    expect(tester.widget<Icon>(_inItem("Menu", find.byIcon(Icons.grid_view_outlined))).color, unselectedInk);
  });

  testWidgets("default admin chrome keeps the fixed maroon bar", (tester) async {
    await tester.pumpWidget(_BarHarness(theme: adminChromeThemeFor(CampaignPalette.base)));

    expect(_labelColor(tester, "Home"), paper);
    expect(_labelColor(tester, "Menu"), paper.withValues(alpha: 0.72));
    expect(_indicatorColor(tester, "Home"), marigold.withValues(alpha: 0.32));
  });
}
