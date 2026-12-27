import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "models.dart";

/// Warm counter palette: maroon shutters, vermilion signage, marigold garlands
/// and cream paper.
const cream = Color(0xFFFBF4E6);
const paper = Color(0xFFFFFBF3);
const ink = Color(0xFF241512);
const brand = Color(0xFFA5121F);
const maroon = Color(0xFF430B12);
const marigold = Color(0xFFE6A41C);
const leaf = Color(0xFF1D5A3A);
const muted = Color(0xFF6B4A3A);
const line = Color(0xFFE7D8C3);

const displayFamily = "serif";

final appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: brand,
    primary: brand,
    secondary: marigold,
    surface: cream,
    onSurface: ink,
  ),
  scaffoldBackgroundColor: cream,
  extensions: const [ShopColors.light],
  splashFactory: InkSparkle.splashFactory,
  textTheme: const TextTheme(
    displayLarge: TextStyle(
        fontFamily: displayFamily,
        fontSize: 40,
        height: 1.05,
        fontWeight: FontWeight.w700,
        color: ink),
    displayMedium: TextStyle(
        fontFamily: displayFamily,
        fontSize: 32,
        height: 1.1,
        fontWeight: FontWeight.w700,
        color: ink),
    headlineMedium: TextStyle(
        fontFamily: displayFamily,
        fontSize: 26,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: ink),
    headlineSmall: TextStyle(
        fontFamily: displayFamily,
        fontSize: 22,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: ink),
    titleLarge: TextStyle(
        fontFamily: displayFamily,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: ink),
    titleMedium:
        TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
    bodyLarge: TextStyle(fontSize: 15, height: 1.45, color: ink),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: muted),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
  ),
  appBarTheme: AppBarTheme(
    backgroundColor: cream,
    surfaceTintColor: Colors.transparent,
    foregroundColor: ink,
    elevation: 0,
    toolbarHeight: 64,
    actionsPadding: const EdgeInsets.only(right: 8),
    centerTitle: false,
    // Light app bars with dark icons: paint the bar with the page colour and
    // turn off Android's contrast scrim, which otherwise dims cream to grey.
    systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: cream,
      systemStatusBarContrastEnforced: false,
    ),
    titleTextStyle: const TextStyle(
        fontFamily: displayFamily,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: ink),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      backgroundColor: brand,
      foregroundColor: paper,
      textStyle: const TextStyle(
          fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      foregroundColor: maroon,
      side: const BorderSide(color: line),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: brand),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: paper,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    hintStyle: const TextStyle(color: muted),
    labelStyle: const TextStyle(color: muted),
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line)),
    enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line)),
    focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: brand, width: 1.4)),
  ),
  cardTheme: CardThemeData(
    color: paper,
    elevation: 0,
    surfaceTintColor: Colors.transparent,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: line)),
  ),
  dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: paper,
    surfaceTintColor: Colors.transparent,
    indicatorColor: marigold.withValues(alpha: 0.28),
    elevation: 0,
    height: 72,
    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => TextStyle(
        fontSize: 11,
        fontWeight: states.contains(WidgetState.selected)
            ? FontWeight.w700
            : FontWeight.w500,
        color: states.contains(WidgetState.selected) ? maroon : muted,
      ),
    ),
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        size: 24,
        color: states.contains(WidgetState.selected) ? maroon : muted,
      ),
    ),
  ),
  snackBarTheme: SnackBarThemeData(
    backgroundColor: maroon,
    contentTextStyle: const TextStyle(color: paper),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ),
  chipTheme: ChipThemeData(
    backgroundColor: paper,
    selectedColor: maroon,
    checkmarkColor: paper,
    side: const BorderSide(color: line),
    labelStyle: const TextStyle(fontSize: 13, color: ink),
    secondaryLabelStyle: const TextStyle(fontSize: 13, color: paper),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: paper,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  ),
);

/// Admin keeps a darker command bar over the campaign palette, so the two
/// shells stay instantly distinguishable without leaving the festival identity.
/// The colours come from the same [CampaignPalette] the customer shell wears.
ThemeData adminChromeThemeFor(CampaignPalette palette) {
  final branded = campaignThemeFor(palette);
  final chromeText = readableTextOn(palette.primary, preferred: paper);
  final softChromeText = chromeText.withValues(alpha: 0.72);
  final overlay = chromeText.computeLuminance() > 0.5
      ? SystemUiOverlayStyle.light
      : SystemUiOverlayStyle.dark;
  return branded.copyWith(
    appBarTheme: branded.appBarTheme.copyWith(
      backgroundColor: palette.primary,
      foregroundColor: chromeText,
      systemOverlayStyle: overlay.copyWith(
        statusBarColor: palette.primary,
        systemStatusBarContrastEnforced: false,
      ),
      titleTextStyle:
          branded.appBarTheme.titleTextStyle?.copyWith(color: chromeText),
    ),
    navigationBarTheme: branded.navigationBarTheme.copyWith(
      backgroundColor: palette.primary,
      indicatorColor: palette.accent.withValues(alpha: 0.32),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? chromeText
              : softChromeText,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? chromeText
              : softChromeText,
        ),
      ),
    ),
  );
}

String formatPaise(int paise) {
  final rupees = (paise / 100).toStringAsFixed(2);
  return "₹$rupees";
}

/// Parses `#rrggbb` (or `#aarrggbb`) without trusting campaign input.
Color colorFromHex(String value, {required Color fallback}) {
  var raw = value.trim().replaceFirst("#", "");
  if (raw.length == 6) raw = "FF$raw";
  if (raw.length != 8) return fallback;
  final parsed = int.tryParse(raw, radix: 16);
  return parsed == null ? fallback : Color(parsed);
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

/// Chooses text that stays legible on [background]. Campaign palettes are
/// owner-entered values, so a low-contrast `onSurface` is rejected rather than
/// shipped as unreadable copy.
Color readableTextOn(Color background, {Color preferred = ink}) {
  if (_contrast(preferred, background) >= 4.5) return preferred;
  final onLight = _contrast(paper, background);
  final onDark = _contrast(ink, background);
  return onLight >= onDark ? paper : ink;
}

/// Foreground accent for content drawn straight on the page surface.
///
/// Inside a cream paper card the campaign primary is always legible, but on a
/// dark festival surface (Christmas evergreen) a dark primary disappears, so
/// bare-surface icons, prices and links switch to the festival accent.
Color surfaceAccent(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return _contrast(scheme.primary, scheme.surface) >= 3
      ? scheme.primary
      : scheme.secondary;
}

/// Secondary copy drawn straight on the page surface, matching the alpha
/// steps used for muted copy inside paper cards.
Color surfaceMuted(BuildContext context, {double alpha = 0.72}) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: alpha);

/// Error copy/icon drawn straight on the page surface; switches to a light
/// red on dark campaign surfaces so the message stays legible.
Color surfaceError(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return _contrast(brand, scheme.surface) >= 3
      ? brand
      : const Color(0xFFFFB4AB);
}

/// Success copy/icon drawn straight on the page surface; switches to a light
/// green on dark campaign surfaces so confirmations stay legible.
Color surfaceSuccess(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  if (_contrast(leaf, scheme.surface) >= 3) return leaf;
  const lightLeaf = Color(0xFFA6E7C1);
  if (_contrast(lightLeaf, scheme.surface) >= 3) return lightLeaf;
  return scheme.onSurface;
}

/// [TextButton] styling for actions that sit straight on the page surface.
ButtonStyle surfaceTextButtonStyle(BuildContext context) =>
    TextButton.styleFrom(foregroundColor: surfaceAccent(context));

/// [OutlinedButton] styling for actions that sit straight on the page surface.
ButtonStyle surfaceOutlinedButtonStyle(BuildContext context) {
  final accent = surfaceAccent(context);
  return OutlinedButton.styleFrom(
    foregroundColor: accent,
    side: BorderSide(color: accent.withValues(alpha: 0.45)),
  );
}

/// [FilledButton] styling for primary actions drawn straight on the page
/// surface (instead of inside a paper card). On a dark festival surface the
/// primary fill would merge into the page, so the accent carries the action.
/// Returns null on light surfaces, where the theme's primary button is correct.
ButtonStyle? surfaceFilledButtonStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  if (_contrast(scheme.primary, scheme.surface) >= 3) return null;
  final accent = surfaceAccent(context);
  return FilledButton.styleFrom(
    backgroundColor: accent,
    foregroundColor: readableTextOn(accent, preferred: scheme.primary),
  );
}

/// Foreground used inside a [FilledButton] styled with
/// [surfaceFilledButtonStyle]; also matches the default button on light pages.
Color surfaceFilledForeground(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return readableTextOn(surfaceAccent(context), preferred: scheme.primary);
}

/// Resolved surface and ink palette for customer-facing pages.
///
/// Light mode keeps the shipped cream/paper/maroon counter look. The New Year
/// "Midnight" campaign swaps the whole palette to wine-dark cards with gold
/// ink, while admin tools keep their readable cream canvas. Pages read these
/// tokens from the ambient theme instead of hard-coding [paper] and [ink], so
/// light and festival appearances stay in sync from one source.
@immutable
class ShopColors extends ThemeExtension<ShopColors> {
  const ShopColors({
    required this.midnight,
    required this.page,
    required this.card,
    required this.raised,
    required this.ink,
    required this.muted,
    required this.line,
    required this.brand,
    required this.deep,
    required this.accent,
    required this.leaf,
    required this.onBrand,
    required this.gold,
    required this.goldBright,
    required this.goldDeep,
    required this.wine,
    required this.wineDeep,
  });

  final bool midnight;
  final Color page;
  final Color card;
  final Color raised;
  final Color ink;
  final Color muted;
  final Color line;
  final Color brand;
  final Color deep;
  final Color accent;
  final Color leaf;
  final Color onBrand;
  final Color gold;
  final Color goldBright;
  final Color goldDeep;
  final Color wine;
  final Color wineDeep;

  static const light = ShopColors(
    midnight: false,
    page: cream,
    card: paper,
    raised: Color(0xFFF7F2E8),
    ink: Color(0xFF241512),
    muted: Color(0xFF6B4A3A),
    line: Color(0xFFE7D8C3),
    brand: Color(0xFFA5121F),
    deep: maroon,
    accent: marigold,
    leaf: Color(0xFF1D5A3A),
    onBrand: paper,
    gold: marigold,
    goldBright: Color(0xFFFFE7B4),
    goldDeep: Color(0xFFEFB877),
    wine: maroon,
    wineDeep: Color(0xFF241512),
  );

  static const midnightPalette = ShopColors(
    midnight: true,
    page: Color(0xFF190D10),
    card: Color(0xFF221014),
    raised: Color(0xFF2C151A),
    ink: Color(0xFFFFF3DF),
    muted: Color(0xFFD8BFB3),
    line: Color(0xFF4A2B2D),
    brand: Color(0xFFF3CF92),
    deep: Color(0xFF300E15),
    accent: Color(0xFFF3CF92),
    leaf: Color(0xFF9FE7BD),
    onBrand: Color(0xFF2A1014),
    gold: Color(0xFFF3CF92),
    goldBright: Color(0xFFFFE7B4),
    goldDeep: Color(0xFFEFB877),
    wine: Color(0xFF4C111C),
    wineDeep: Color(0xFF190D10),
  );

  static ShopColors of(BuildContext context) =>
      Theme.of(context).extension<ShopColors>() ?? light;

  /// Filled status pill colour, softened for dark wine cards.
  Color statusFill(String status) {
    if (!midnight) return statusColor(status);
    return switch (status) {
      "completed" || "paid" => const Color(0xFF2B5A43),
      "cancelled" || "void" => const Color(0xFF51413D),
      "ready" => const Color(0xFF755424),
      _ => const Color(0xFF5E1B23),
    };
  }

  /// Readable label/icon colour on [statusFill].
  Color statusInk(String status) {
    if (!midnight) return statusTextColor(status);
    return switch (status) {
      "completed" || "paid" => const Color(0xFFB7F3CE),
      "cancelled" || "void" => const Color(0xFFE5D4C9),
      "ready" => const Color(0xFFFFDC96),
      _ => const Color(0xFFFFB9B9),
    };
  }

  @override
  ShopColors copyWith({
    bool? midnight,
    Color? page,
    Color? card,
    Color? raised,
    Color? ink,
    Color? muted,
    Color? line,
    Color? brand,
    Color? deep,
    Color? accent,
    Color? leaf,
    Color? onBrand,
    Color? gold,
    Color? goldBright,
    Color? goldDeep,
    Color? wine,
    Color? wineDeep,
  }) =>
      ShopColors(
        midnight: midnight ?? this.midnight,
        page: page ?? this.page,
        card: card ?? this.card,
        raised: raised ?? this.raised,
        ink: ink ?? this.ink,
        muted: muted ?? this.muted,
        line: line ?? this.line,
        brand: brand ?? this.brand,
        deep: deep ?? this.deep,
        accent: accent ?? this.accent,
        leaf: leaf ?? this.leaf,
        onBrand: onBrand ?? this.onBrand,
        gold: gold ?? this.gold,
        goldBright: goldBright ?? this.goldBright,
        goldDeep: goldDeep ?? this.goldDeep,
        wine: wine ?? this.wine,
        wineDeep: wineDeep ?? this.wineDeep,
      );

  @override
  ShopColors lerp(ThemeExtension<ShopColors>? other, double t) {
    if (other is! ShopColors) return this;
    return ShopColors(
      midnight: t < 0.5 ? midnight : other.midnight,
      page: Color.lerp(page, other.page, t)!,
      card: Color.lerp(card, other.card, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      deep: Color.lerp(deep, other.deep, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      leaf: Color.lerp(leaf, other.leaf, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldBright: Color.lerp(goldBright, other.goldBright, t)!,
      goldDeep: Color.lerp(goldDeep, other.goldDeep, t)!,
      wine: Color.lerp(wine, other.wine, t)!,
      wineDeep: Color.lerp(wineDeep, other.wineDeep, t)!,
    );
  }
}

/// Convenience accessor: `context.shop` resolves the ambient [ShopColors].
extension ShopColorContext on BuildContext {
  ShopColors get shop => ShopColors.of(this);
}

/// The active colours for the customer shell. [base] is exactly today's shipped
/// maroon/cream look, so no campaign (or an expired one) rolls back to it.
class CampaignPalette {
  const CampaignPalette({
    required this.primary,
    required this.accent,
    required this.surface,
    required this.onSurface,
  });

  final Color primary;
  final Color accent;
  final Color surface;
  final Color onSurface;

  static const base = CampaignPalette(
    primary: maroon,
    accent: marigold,
    surface: cream,
    onSurface: paper,
  );

  factory CampaignPalette.fromTheme(CampaignTheme? theme) {
    if (theme == null) return base;
    return CampaignPalette(
      primary: colorFromHex(theme.primary, fallback: base.primary),
      accent: colorFromHex(theme.accent, fallback: base.accent),
      surface: colorFromHex(theme.surface, fallback: base.surface),
      onSurface: colorFromHex(theme.onSurface, fallback: base.onSurface),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CampaignPalette &&
      other.primary == primary &&
      other.accent == accent &&
      other.surface == surface &&
      other.onSurface == onSurface;

  @override
  int get hashCode => Object.hash(primary, accent, surface, onSurface);
}

/// A campaign recolours the shop's brand chrome — the elements that carry the
/// heritage maroon and marigold (buttons, links, selected states, admin
/// command bar, campaign hero) — while page backgrounds, app bars, navigation
/// bars, cards, sheets and dialogs stay the fixed cream/paper with dark ink.
/// Changing seasons never tints the white page green.
ThemeData campaignThemeFor(CampaignPalette palette) {
  final base = appTheme;
  final onPrimary = readableTextOn(palette.primary, preferred: paper);
  final onAccent = readableTextOn(palette.accent, preferred: paper);
  // Selected customer nav items sit on the fixed paper navigation bar, so the
  // campaign primary is checked against paper rather than a themed surface.
  final navSelected =
      _contrast(palette.primary, paper) >= 3 ? palette.primary : palette.accent;
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: palette.primary,
      onPrimary: onPrimary,
      secondary: palette.accent,
      onSecondary: onAccent,
      // Material 3 draws the FAB, chips and other containers from these, so a
      // campaign can never leak the seeded vermilion/pink defaults.
      primaryContainer: palette.accent,
      onPrimaryContainer:
          readableTextOn(palette.accent, preferred: palette.primary),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: palette.primary,
        foregroundColor: onPrimary,
        textStyle: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: palette.primary),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        foregroundColor: palette.primary,
        side: BorderSide(color: palette.primary.withValues(alpha: 0.35)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.primary, width: 1.4),
      ),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      indicatorColor: palette.accent.withValues(alpha: 0.28),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? navSelected : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected) ? navSelected : muted,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: palette.primary,
      // Material's default checkmark comes from secondaryContainer, which is
      // still the seed's dark maroon and vanishes on a dark selected chip.
      checkmarkColor: onPrimary,
      secondaryLabelStyle: TextStyle(fontSize: 13, color: onPrimary),
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      backgroundColor: palette.primary,
      contentTextStyle: TextStyle(color: onPrimary),
    ),
    // Dialogs and pickers always sit on cream paper in this app, even while a
    // festival palette re-colours the chrome. Material's M3 defaults paint
    // titles with colorScheme.onSurface, so pin the paper ink colours.
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: base.textTheme.headlineSmall?.copyWith(color: ink),
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(color: muted),
    ),
  );
}

String initialsOf(String name) {
  final parts = name
      .trim()
      .split(RegExp(r"\s+"))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return "MI";
  if (parts.length == 1) {
    final single = parts.first;
    return single.substring(0, single.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

Color statusColor(String status) => switch (status) {
      "completed" || "paid" => leaf,
      "cancelled" || "void" => muted,
      "ready" => marigold,
      _ => brand,
    };

/// Readable status text on a cream paper card. Marigold ("ready") is too pale
/// for text, so it darkens to amber while keeping the same hue family.
Color statusTextColor(String status) {
  final color = statusColor(status);
  return color == marigold ? const Color(0xFF7A4E00) : color;
}
