import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "models.dart";
import "theme.dart";

/// Built-in, unpublished New Year 2027 campaign.
///
/// Midnight & Gold: deep teal night, warm gold light and cream paper. This is
/// intentionally a static campaign: only publish/unpublish is exposed through
/// the admin campaign row. Its live campaign feed entry is the single toggle
/// point for the isolated customer splash and Home experience.
class NewYearCampaign {
  const NewYearCampaign._();

  static const String id = "camp-new-year-2027-midnight";
  static const String legacyId = "new-year-2027-midnight";
  static const String slug = "new-year-2027-midnight";
  static const String title = "Happy New Year 2027";
  static const String subtitle = "Midnight at the Counter";

  static bool isBuiltIn({String? id, String? slug}) {
    final campaignId = (id ?? "").trim();
    final campaignSlug = (slug ?? "").trim();
    return campaignId == NewYearCampaign.id || campaignId == legacyId || campaignSlug == NewYearCampaign.slug;
  }
}

const Color newYearNight = Color(0xFF102C32);
const Color newYearDeep = Color(0xFF071F25);
const Color newYearTeal = Color(0xFF184B4E);
const Color newYearTealBright = Color(0xFF286164);
const Color newYearGold = Color(0xFFE9C47E);
const Color newYearGoldLight = Color(0xFFFFF0BF);
const Color newYearGoldDeep = Color(0xFFD7A75E);
const Color newYearLight = Color(0xFFFFF4D7);
const Color newYearCream = Color(0xFFFAF6EC);
const Color newYearCard = Color(0xFFFFFDF5);
const Color newYearInk = Color(0xFF223B39);
const Color newYearMuted = Color(0xFF65726A);
const Color newYearLine = Color(0xFFDDDCCC);
const Color newYearNavActive = Color(0xFF163E3A);
const Color newYearNavPill = Color(0xFFE7C681);

/// Display (Playfair Display) and body (DM Sans) families used by the
/// Midnight & Gold reference artwork.
const String newYearDisplayFamily = "NewYearDisplay";
const String newYearBodyFamily = "NewYearBody";

const LinearGradient newYearGoldGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFFF0BF), newYearGold, newYearGoldDeep],
);

const LinearGradient newYearHeroGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0A242B), Color(0xFF123D42)],
);

const LinearGradient newYearCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF10333A), Color(0xFF0B242B)],
);

const SystemUiOverlayStyle newYearOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemStatusBarContrastEnforced: false,
);

final ThemeData newYearTheme = _buildNewYearTheme();

ThemeData _buildNewYearTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: newYearTeal,
    brightness: Brightness.light,
  ).copyWith(
    primary: newYearTeal,
    onPrimary: newYearLight,
    secondary: newYearGold,
    onSecondary: newYearDeep,
    tertiary: newYearGoldDeep,
    onTertiary: newYearDeep,
    surface: newYearCream,
    onSurface: newYearInk,
    onSurfaceVariant: newYearMuted,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: newYearCard,
    surfaceContainer: newYearCard,
    surfaceContainerHigh: Color(0xFFF5F0E3),
    surfaceContainerHighest: Color(0xFFEDE7D8),
    outline: newYearLine,
    outlineVariant: Color(0xFFE9E5D8),
    error: Color(0xFFB3261E),
    onError: Colors.white,
  );

  const body = TextStyle(
    fontFamily: newYearBodyFamily,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: newYearInk,
  );
  const display = TextStyle(
    fontFamily: newYearDisplayFamily,
    fontSize: 32,
    height: 1.12,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.6,
    color: newYearInk,
  );
  final textTheme = appTheme.textTheme
      .apply(
        fontFamily: newYearBodyFamily,
        bodyColor: newYearInk,
        displayColor: newYearInk,
      )
      .copyWith(
        displayLarge: display.copyWith(fontSize: 40, height: 1.08, letterSpacing: -0.9),
        displayMedium: display.copyWith(fontSize: 33, height: 1.07, letterSpacing: -0.9, color: newYearLight),
        headlineMedium: display.copyWith(fontSize: 26, height: 1.15, letterSpacing: -0.4),
        headlineSmall: display.copyWith(fontSize: 22, height: 1.2, letterSpacing: -0.4),
        titleLarge: display.copyWith(fontSize: 24, height: 1.18, letterSpacing: -0.5),
        titleMedium: body.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        titleSmall: body.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
        bodyLarge: body.copyWith(fontSize: 15),
        bodyMedium: body.copyWith(fontSize: 14),
        bodySmall: body.copyWith(fontSize: 12, height: 1.35, color: newYearMuted),
        labelLarge: body.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
      );

  return appTheme.copyWith(
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: newYearCream,
    canvasColor: newYearCream,
    textTheme: textTheme,
    iconTheme: const IconThemeData(color: newYearTeal),
    appBarTheme: appTheme.appBarTheme.copyWith(
      backgroundColor: newYearCream,
      foregroundColor: newYearInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: newYearCream,
        systemStatusBarContrastEnforced: false,
      ),
      titleTextStyle: display.copyWith(fontSize: 22, color: newYearInk),
    ),
    cardTheme: CardThemeData(
      color: newYearCard,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: newYearLine),
      ),
    ),
    dividerTheme: const DividerThemeData(color: newYearLine, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: newYearTeal,
        foregroundColor: newYearLight,
        textStyle: const TextStyle(fontFamily: newYearBodyFamily, fontSize: 13, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        foregroundColor: newYearTeal,
        side: const BorderSide(color: newYearLine),
        textStyle: const TextStyle(fontFamily: newYearBodyFamily, fontSize: 13, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: newYearTeal),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: newYearCard,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(color: newYearMuted),
      labelStyle: const TextStyle(color: newYearMuted),
      border:
          OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: newYearLine)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: newYearLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: newYearTeal, width: 1.4),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFFFFFDF5),
      surfaceTintColor: Colors.transparent,
      indicatorColor: newYearNavPill,
      elevation: 0,
      height: 72,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: newYearBodyFamily,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: states.contains(WidgetState.selected) ? newYearNavActive : newYearMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected) ? newYearNavActive : newYearMuted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: newYearDeep,
      contentTextStyle: const TextStyle(fontFamily: newYearBodyFamily, color: newYearLight),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    chipTheme: appTheme.chipTheme.copyWith(
      backgroundColor: newYearCard,
      selectedColor: newYearTeal,
      side: const BorderSide(color: newYearLine),
      labelStyle: const TextStyle(fontFamily: newYearBodyFamily, fontSize: 12, color: newYearInk),
      secondaryLabelStyle: const TextStyle(fontFamily: newYearBodyFamily, fontSize: 12, color: newYearLight),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: newYearCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: newYearCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
  );
}

bool isNewYearCampaign(Campaign? campaign) {
  if (campaign == null) return false;
  return NewYearCampaign.isBuiltIn(id: campaign.id, slug: campaign.slug);
}

/// Matches the built-in campaign by id or slug for API/admin guards.
bool isBuiltInNewYearCampaign({String? id, String? slug}) => NewYearCampaign.isBuiltIn(id: id, slug: slug);
