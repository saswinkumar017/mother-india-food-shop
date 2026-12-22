import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/landing/entry_screen.dart";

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

Campaign _campaign(String slug) => Campaign(
      id: "camp-$slug",
      name: slug,
      slug: slug,
      theme: null,
      hero: CampaignHero.empty,
      sections: const [],
      version: 1,
      updatedAt: DateTime.utc(2026, 12, 20),
    );

void main() {
  group("admin chrome follows the campaign palette", () {
    test("Default keeps the heritage maroon command bar", () {
      final theme = adminChromeThemeFor(CampaignPalette.base);
      expect(theme.appBarTheme.backgroundColor, maroon);
      expect(theme.navigationBarTheme.backgroundColor, maroon);
      expect(theme.scaffoldBackgroundColor, cream);
      expect(_contrast(theme.appBarTheme.foregroundColor!, maroon), greaterThanOrEqualTo(4.5));
    });

    test("Christmas uses the evergreen command bar with readable text", () {
      final theme = adminChromeThemeFor(_christmas);
      expect(theme.appBarTheme.backgroundColor, _christmas.primary);
      expect(theme.navigationBarTheme.backgroundColor, _christmas.primary);
      // Admin chrome adds the palette to the command bars only; the page and
      // cards underneath stay fixed cream/paper.
      expect(theme.scaffoldBackgroundColor, cream);
      expect(theme.colorScheme.surface, appTheme.colorScheme.surface);
      final text = theme.appBarTheme.foregroundColor!;
      expect(_contrast(text, _christmas.primary), greaterThanOrEqualTo(4.5));
    });

    test("a campaign recolours brand chrome but leaves paper surfaces white", () {
      final theme = campaignThemeFor(_christmas);
      expect(theme.colorScheme.primary, _christmas.primary);
      expect(theme.colorScheme.secondary, _christmas.accent);
      // FAB and chips draw from primaryContainer, never the seeded vermilion.
      expect(theme.colorScheme.primaryContainer, _christmas.accent);
      expect(_contrast(theme.colorScheme.onPrimaryContainer, _christmas.accent), greaterThanOrEqualTo(4.5));
      // Page background, app bars, nav bar, cards, sheets and dialogs keep the
      // fixed cream/paper surfaces with dark ink — no green tint anywhere.
      expect(theme.scaffoldBackgroundColor, cream);
      expect(theme.colorScheme.surface, appTheme.colorScheme.surface);
      expect(theme.colorScheme.onSurface, appTheme.colorScheme.onSurface);
      expect(theme.appBarTheme.backgroundColor, cream);
      expect(theme.appBarTheme.foregroundColor, ink);
      expect(theme.navigationBarTheme.backgroundColor, paper);
      expect(theme.cardTheme.color, paper);
      expect(theme.bottomSheetTheme.backgroundColor, paper);
      expect(theme.dialogTheme.backgroundColor, paper);
      expect(theme.filledButtonTheme.style?.backgroundColor?.resolve({}), _christmas.primary);
      expect(theme.chipTheme.selectedColor, _christmas.primary);
    });

    test("selected pill ink stays readable on the primary fill", () {
      for (final palette in [CampaignPalette.base, _christmas]) {
        final ink = readableTextOn(palette.primary, preferred: paper);
        expect(_contrast(ink, palette.primary), greaterThanOrEqualTo(4.5), reason: "pill text on $palette");
      }
    });

    test("app bar titles stay readable on the fixed cream surface", () {
      for (final palette in [CampaignPalette.base, _christmas]) {
        final theme = campaignThemeFor(palette);
        final titleColor = theme.appBarTheme.titleTextStyle!.color!;
        expect(_contrast(titleColor, cream), greaterThanOrEqualTo(4.5), reason: "$palette title");
      }

      final admin = adminChromeThemeFor(_christmas);
      expect(_contrast(admin.appBarTheme.titleTextStyle!.color!, _christmas.primary), greaterThanOrEqualTo(4.5));
    });

    test("navigation selection stays legible on the fixed paper navigation bar", () {
      final christmas = campaignThemeFor(_christmas);
      final selected = christmas.navigationBarTheme.iconTheme!.resolve({WidgetState.selected})!.color!;
      expect(selected, _christmas.primary);
      expect(_contrast(selected, paper), greaterThanOrEqualTo(4.5));

      final base = campaignThemeFor(CampaignPalette.base);
      final selectedOnLight = base.navigationBarTheme.iconTheme!.resolve({WidgetState.selected})!.color!;
      expect(selectedOnLight, CampaignPalette.base.primary);
      expect(_contrast(selectedOnLight, paper), greaterThanOrEqualTo(4.5));
    });

    test("order status chips stay readable on cream paper cards", () {
      for (final status in ["placed", "confirmed", "ready", "completed", "cancelled", "paid", "void"]) {
        expect(_contrast(statusTextColor(status), paper), greaterThanOrEqualTo(4.5), reason: status);
      }
    });

    test("selected chip checkmarks contrast with their fill", () {
      for (final theme in [appTheme, campaignThemeFor(_christmas), campaignThemeFor(CampaignPalette.base)]) {
        final chip = theme.chipTheme;
        expect(_contrast(chip.checkmarkColor!, chip.selectedColor!), greaterThanOrEqualTo(4.5));
      }
    });
  });

  group("splash design registry", () {
    test("Christmas selects the winter design; everything else falls back to Default", () {
      expect(splashVisualIdFor(_campaign("christmas-at-the-counter")), christmasSplash.id);
      expect(splashVisualIdFor(_campaign("CHRISTMAS-2026")), christmasSplash.id);
      expect(splashVisualIdFor(_campaign("diwali-lights")), defaultSplash.id);
      expect(splashVisualIdFor(null), defaultSplash.id);
    });

    test("every non-default design declares at least one slug alias", () {
      for (final design in splashRegistry.values) {
        if (design.id == defaultSplash.id) {
          expect(design.slugAliases, isEmpty);
        } else {
          expect(design.slugAliases, isNotEmpty, reason: "${design.id} can never be selected");
        }
      }
    });
  });
}
