import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/campaign_scope.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/auth/auth_page.dart";

const _christmas = CampaignPalette(
  primary: Color(0xFF0B3D2E),
  accent: Color(0xFFD4AF37),
  surface: Color(0xFF14503C),
  onSurface: Color(0xFFFBF3E3),
);

const _pastel = CampaignPalette(
  primary: Color(0xFFFFF3C4),
  accent: Color(0xFFFFE082),
  surface: Color(0xFFFFF8E1),
  onSurface: Color(0xFF3E2723),
);

Widget _host({CampaignPalette palette = CampaignPalette.base, VoidCallback? onBack}) => MaterialApp(
      theme: campaignThemeFor(palette),
      home: CampaignScope(
        campaign: null,
        palette: palette,
        refresh: () async {},
        child: AuthPage(onBack: onBack ?? () {}),
      ),
    );

Future<void> _pumpAuth(WidgetTester tester, {CampaignPalette palette = CampaignPalette.base, VoidCallback? onBack}) async {
  await tester.pumpWidget(_host(palette: palette, onBack: onBack));
  await tester.pump(const Duration(milliseconds: 700));
}

EditableText _editable(WidgetTester tester, String key) => tester.widget<EditableText>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(EditableText)));

void main() {
  testWidgets("sign-in validates email and password before sending", (tester) async {
    await _pumpAuth(tester);

    expect(find.text("Welcome to the counter"), findsOneWidget);
    expect(find.text("அம்மா வீட்டு ருசி · fresh sweets and hot bakery"), findsOneWidget);
    expect(find.text("Forgot password?"), findsOneWidget);
    expect(find.byKey(const ValueKey("auth-name")), findsNothing);

    await tester.tap(find.byKey(const ValueKey("auth-submit")));
    await tester.pump();
    expect(find.text("Enter a valid email"), findsOneWidget);
    expect(find.text("At least 6 characters"), findsOneWidget);
    expect(find.byKey(const ValueKey("auth-error")), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.enterText(find.byKey(const ValueKey("auth-email")), "not-an-email");
    await tester.pump();
    expect(find.text("Enter a valid email"), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey("auth-email")), "asha@example.com");
    await tester.pump();
    expect(find.text("Enter a valid email"), findsNothing);
    expect(find.text("At least 6 characters"), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey("auth-password")), "12345");
    await tester.pump();
    expect(find.text("At least 6 characters"), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey("auth-password")), "123456");
    await tester.pump();
    expect(find.text("At least 6 characters"), findsNothing);
  });

  testWidgets("forgot password asks for an email and mode switches clear the banner", (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await _pumpAuth(tester);

      await tester.tap(find.byKey(const ValueKey("auth-forgot")));
      await tester.pump();
      expect(find.byKey(const ValueKey("auth-error")), findsOneWidget);
      expect(find.text("Enter your email first, then tap Forgot password."), findsOneWidget);

      await tester.tap(find.bySemanticsLabel("Create account tab"));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey("auth-error")), findsNothing);
      expect(find.text("Join the counter"), findsOneWidget);
    } finally {
      handle.dispose();
    }
  });

  testWidgets("create-account mode requires a name and keeps email and password across switches", (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await _pumpAuth(tester);

      await tester.enterText(find.byKey(const ValueKey("auth-email")), "asha@example.com");
      await tester.enterText(find.byKey(const ValueKey("auth-password")), "secret1");
      await tester.pump();

      await tester.tap(find.bySemanticsLabel("Create account tab"));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("Join the counter"), findsOneWidget);
      expect(find.byKey(const ValueKey("auth-name")), findsOneWidget);
      expect(find.text("Create my account"), findsOneWidget);
      expect(find.text("Forgot password?"), findsNothing);
      expect(find.text("Use at least 6 characters"), findsOneWidget);
      expect(_editable(tester, "auth-email").controller.text, "asha@example.com");
      expect(_editable(tester, "auth-password").controller.text, "secret1");

      await tester.tap(find.byKey(const ValueKey("auth-submit")));
      await tester.pump();
      expect(find.text("Enter your name"), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.enterText(find.byKey(const ValueKey("auth-name")), "Asha");
      await tester.pump();
      expect(find.text("Enter your name"), findsNothing);

      await tester.tap(find.bySemanticsLabel("Sign in tab"));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("Welcome to the counter"), findsOneWidget);
      expect(find.byKey(const ValueKey("auth-name")), findsNothing);
      expect(find.text("Forgot password?"), findsOneWidget);
      expect(_editable(tester, "auth-email").controller.text, "asha@example.com");
      expect(_editable(tester, "auth-password").controller.text, "secret1");
    } finally {
      handle.dispose();
    }
  });

  testWidgets("mode tabs expose distinct accessible controls with a selected state", (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await _pumpAuth(tester);

      final signIn = find.bySemanticsLabel("Sign in tab");
      final create = find.bySemanticsLabel("Create account tab");
      expect(tester.getSemantics(signIn), isSemantics(label: "Sign in tab", isButton: true, isSelected: true, hasSelectedState: true));
      expect(tester.getSemantics(create), isSemantics(label: "Create account tab", isButton: true, isSelected: false, hasSelectedState: true));

      await tester.tap(create);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSemantics(create), isSemantics(isSelected: true));
      expect(tester.getSemantics(signIn), isSemantics(isSelected: false));
    } finally {
      handle.dispose();
    }
  });

  testWidgets("password visibility toggle flips the field and its tooltip", (tester) async {
    await _pumpAuth(tester);
    expect(_editable(tester, "auth-password").obscureText, isTrue);

    await tester.tap(find.byTooltip("Show password"));
    await tester.pump();
    expect(_editable(tester, "auth-password").obscureText, isFalse);
    expect(find.byTooltip("Hide password"), findsOneWidget);

    await tester.tap(find.byTooltip("Hide password"));
    await tester.pump();
    expect(_editable(tester, "auth-password").obscureText, isTrue);
    expect(find.byTooltip("Show password"), findsOneWidget);
  });

  testWidgets("back control calls onBack", (tester) async {
    var backs = 0;
    await _pumpAuth(tester, onBack: () => backs++);
    await tester.tap(find.byTooltip("Back"));
    expect(backs, 1);
  });

  testWidgets("campaign palettes theme the hero and the small-phone form stays reachable", (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    for (final palette in [_christmas, _pastel, CampaignPalette.base]) {
      await _pumpAuth(tester, palette: palette);
      expect(tester.takeException(), isNull, reason: "layout overflow on $palette");
      expect(find.text("Welcome to the counter"), findsOneWidget);

      final gradients = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((decoration) => decoration.gradient)
          .whereType<LinearGradient>()
          .toList();
      expect(gradients.any((gradient) => gradient.colors.first == palette.primary && gradient.colors.length == 5), isTrue, reason: "hero gradient for $palette");

      await tester.scrollUntilVisible(find.byKey(const ValueKey("auth-google")), 120, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const ValueKey("auth-google")).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull, reason: "layout overflow after scrolling on $palette");
    }
  });
}
