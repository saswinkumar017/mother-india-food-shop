import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "theme.dart";

/// Built-in, unpublished New Year 2027 campaign.
///
/// This is intentionally a static app-side campaign: it does not publish or
/// seed anything through the admin API. The customer side wears the full
/// midnight/gold midnight skin, while admin and developer consoles only pick
/// up restrained wine-and-gold chrome so counter operations stay legible.
class NewYearCampaign {
  const NewYearCampaign._();

  static const String id = "new-year-2027-midnight";
  static const String title = "Happy New Year 2027";
  static const String subtitle = "Midnight at the Counter";

  /// Flipping this off restores the regular campaign-driven chrome.
  static const bool active = true;
}

const Color newYearGold = Color(0xFFF3CF92);
const Color newYearGoldBright = Color(0xFFFFE7B4);
const Color newYearGoldDeep = Color(0xFFEFB877);
const Color newYearWine = Color(0xFF4C111C);
const Color newYearWineDeep = Color(0xFF300E15);
const Color newYearNight = Color(0xFF190D10);
const Color newYearCard = Color(0xFF221014);
const Color newYearCream = Color(0xFFFFF3DF);
const Color newYearMuted = Color(0xFFD8BFB3);
const Color newYearLine = Color(0xFF4A2B2D);

/// Exact embedded display (Playfair Display) and body (DM Sans) families from
/// the Midnight reference design.
const String newYearDisplayFamily = "NewYearDisplay";
const String newYearBodyFamily = "NewYearBody";

const LinearGradient newYearGoldGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [newYearGoldBright, newYearGold, newYearGoldDeep],
);

const LinearGradient newYearHeroGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF4C111C), Color(0xFF300E15), Color(0xFF190D10)],
);

final ThemeData newYearTheme = _buildNewYearTheme();

ThemeData _buildNewYearTheme() {
  final base = appTheme;
  final scheme = ColorScheme.fromSeed(
    seedColor: newYearGold,
    brightness: Brightness.dark,
  ).copyWith(
    primary: newYearGold,
    onPrimary: newYearWineDeep,
    secondary: newYearGoldBright,
    onSecondary: newYearWineDeep,
    tertiary: newYearGoldDeep,
    onTertiary: newYearWineDeep,
    surface: newYearNight,
    onSurface: newYearCream,
    onSurfaceVariant: newYearMuted,
    surfaceContainerLowest: newYearWineDeep,
    surfaceContainerLow: newYearNight,
    surfaceContainer: newYearCard,
    surfaceContainerHigh: Color(0xFF2C151A),
    surfaceContainerHighest: Color(0xFF3A1B20),
    outline: newYearLine,
    outlineVariant: Color(0xFF382125),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
  );

  final bodyText = base.textTheme.apply(
    fontFamily: newYearBodyFamily,
    bodyColor: newYearCream,
    displayColor: newYearCream,
  );
  final textTheme = bodyText.copyWith(
    displayLarge: const TextStyle(
      fontFamily: newYearDisplayFamily,
      fontSize: 40,
      height: 1.12,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.8,
      color: newYearCream,
    ),
    displayMedium: const TextStyle(
      fontFamily: newYearDisplayFamily,
      fontSize: 32,
      height: 1.15,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.6,
      color: newYearCream,
    ),
    headlineMedium: const TextStyle(
      fontFamily: newYearDisplayFamily,
      fontSize: 26,
      height: 1.18,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.9,
      color: newYearCream,
    ),
    headlineSmall: const TextStyle(
      fontFamily: newYearDisplayFamily,
      fontSize: 22,
      height: 1.2,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.5,
      color: newYearCream,
    ),
    titleLarge: const TextStyle(
      fontFamily: newYearDisplayFamily,
      fontSize: 24,
      height: 1.18,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.6,
      color: newYearCream,
    ),
    titleMedium: const TextStyle(
      fontFamily: newYearBodyFamily,
      fontSize: 15,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: newYearCream,
    ),
    titleSmall: const TextStyle(
      fontFamily: newYearBodyFamily,
      fontSize: 13,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: newYearCream,
    ),
    bodyLarge: const TextStyle(
      fontFamily: newYearBodyFamily,
      fontSize: 15,
      height: 1.45,
      fontWeight: FontWeight.w400,
      color: newYearCream,
    ),
    bodyMedium: const TextStyle(
      fontFamily: newYearBodyFamily,
      fontSize: 14,
      height: 1.45,
      fontWeight: FontWeight.w400,
      color: newYearCream,
    ),
    bodySmall: const TextStyle(
      fontFamily: newYearBodyFamily,
      fontSize: 12,
      height: 1.35,
      fontWeight: FontWeight.w400,
      color: newYearMuted,
    ),
    labelLarge: const TextStyle(
      fontFamily: newYearBodyFamily,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: newYearCream,
    ),
  );
  return base.copyWith(
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: newYearNight,
    canvasColor: newYearNight,
    textTheme: textTheme,
    iconTheme: const IconThemeData(color: newYearCream),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: newYearNight,
      foregroundColor: newYearCream,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: newYearNight,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemStatusBarContrastEnforced: false,
      ),
      titleTextStyle: textTheme.titleLarge?.copyWith(
        color: newYearCream,
        fontSize: 19,
      ),
    ),
    cardTheme: CardThemeData(
      color: newYearCard,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: newYearLine),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: newYearLine,
      thickness: 1,
      space: 1,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: newYearCard,
      modalBackgroundColor: newYearCard,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: Color(0xB3000000),
      showDragHandle: true,
      dragHandleColor: Color(0xFF7C625B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: newYearCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: newYearGold.withValues(alpha: 0.22)),
      ),
      titleTextStyle: textTheme.headlineSmall?.copyWith(
        color: newYearCream,
      ),
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: newYearMuted,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: newYearCard,
      surfaceTintColor: Colors.transparent,
      textStyle: const TextStyle(
        fontFamily: newYearBodyFamily,
        color: newYearCream,
        fontSize: 14,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: newYearLine),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: newYearGold,
        foregroundColor: newYearWineDeep,
        disabledBackgroundColor: newYearGold.withValues(alpha: 0.32),
        disabledForegroundColor: newYearWineDeep.withValues(alpha: 0.5),
        textStyle: const TextStyle(
          fontFamily: newYearBodyFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        foregroundColor: newYearGold,
        disabledForegroundColor: newYearGold.withValues(alpha: 0.38),
        side: BorderSide(color: newYearGold.withValues(alpha: 0.42)),
        textStyle: const TextStyle(
          fontFamily: newYearBodyFamily,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: newYearGold),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: newYearGold,
      foregroundColor: newYearWineDeep,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF2C151A),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(
        fontFamily: newYearBodyFamily,
        color: newYearMuted,
      ),
      labelStyle: const TextStyle(
        fontFamily: newYearBodyFamily,
        color: newYearMuted,
      ),
      prefixIconColor: newYearMuted,
      suffixIconColor: newYearMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: newYearLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: newYearLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: newYearGold, width: 1.4),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: newYearCard,
      selectedColor: newYearGold,
      checkmarkColor: newYearWineDeep,
      side: const BorderSide(color: newYearLine),
      labelStyle: const TextStyle(
        fontFamily: newYearBodyFamily,
        fontSize: 13,
        color: newYearCream,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: newYearBodyFamily,
        fontSize: 13,
        color: newYearWineDeep,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: newYearCard,
      surfaceTintColor: Colors.transparent,
      indicatorColor: newYearGold.withValues(alpha: 0.16),
      elevation: 0,
      height: 72,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: newYearBodyFamily,
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? newYearGoldBright
              : newYearMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? newYearGold
              : newYearMuted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF461922),
      contentTextStyle: const TextStyle(
        fontFamily: newYearBodyFamily,
        color: newYearCream,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: newYearGold.withValues(alpha: 0.3)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: newYearGold,
      linearTrackColor: newYearLine,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? newYearWineDeep
            : newYearMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? newYearGold : newYearLine,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      textColor: newYearCream,
      iconColor: newYearGold,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: newYearGold,
      selectionColor: newYearGold.withValues(alpha: 0.28),
      selectionHandleColor: newYearGold,
    ),
    extensions: const [ShopColors.midnightPalette],
  );
}

/// Admin and developer consoles keep their light operational canvas, but the
/// command bar and navigation pick up the New Year wine/gold metal so the
/// campaign is visibly reflected without forcing dark forms on staff.
ThemeData newYearAdminTheme() {
  final base = appTheme;
  final scheme = base.colorScheme.copyWith(
    primary: newYearGold,
    onPrimary: newYearWineDeep,
    secondary: newYearGoldBright,
    primaryContainer: newYearGold,
    onPrimaryContainer: newYearWineDeep,
  );
  return base.copyWith(
    colorScheme: scheme,
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: newYearWineDeep,
      foregroundColor: newYearCream,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: newYearWineDeep,
        systemStatusBarContrastEnforced: false,
      ),
      titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(
        color: newYearCream,
      ),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      backgroundColor: newYearCard,
      indicatorColor: newYearGold.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? newYearGoldBright
              : newYearMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? newYearGold
              : newYearMuted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: newYearGoldDeep,
        foregroundColor: newYearWineDeep,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: scheme.primary),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        foregroundColor: base.colorScheme.primary,
        side: BorderSide(color: newYearGoldDeep.withValues(alpha: 0.55)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    extensions: const [ShopColors.light],
  );
}
