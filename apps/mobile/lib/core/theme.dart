import "package:flutter/material.dart";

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
  splashFactory: InkSparkle.splashFactory,
  textTheme: const TextTheme(
    displayLarge: TextStyle(fontFamily: displayFamily, fontSize: 40, height: 1.05, fontWeight: FontWeight.w700, color: ink),
    displayMedium: TextStyle(fontFamily: displayFamily, fontSize: 32, height: 1.1, fontWeight: FontWeight.w700, color: ink),
    headlineMedium: TextStyle(fontFamily: displayFamily, fontSize: 26, height: 1.15, fontWeight: FontWeight.w700, color: ink),
    headlineSmall: TextStyle(fontFamily: displayFamily, fontSize: 22, height: 1.2, fontWeight: FontWeight.w600, color: ink),
    titleLarge: TextStyle(fontFamily: displayFamily, fontSize: 20, fontWeight: FontWeight.w600, color: ink),
    titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
    bodyLarge: TextStyle(fontSize: 15, height: 1.45, color: ink),
    bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: muted),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: cream,
    surfaceTintColor: Colors.transparent,
    foregroundColor: ink,
    elevation: 0,
    centerTitle: false,
    titleTextStyle: TextStyle(fontFamily: displayFamily, fontSize: 22, fontWeight: FontWeight.w600, color: ink),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      backgroundColor: brand,
      foregroundColor: paper,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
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
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand, width: 1.4)),
  ),
  cardTheme: CardThemeData(
    color: paper,
    elevation: 0,
    surfaceTintColor: Colors.transparent,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: line)),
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
        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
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
    side: const BorderSide(color: line),
    labelStyle: const TextStyle(fontSize: 13, color: ink),
    secondaryLabelStyle: const TextStyle(fontSize: 13, color: paper),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: paper,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  ),
);

/// Admin keeps the same paper but a darker chrome, so the two shells are
/// instantly distinguishable.
final adminTheme = appTheme.copyWith(
  appBarTheme: const AppBarTheme(
    backgroundColor: maroon,
    surfaceTintColor: Colors.transparent,
    foregroundColor: paper,
    elevation: 0,
    centerTitle: false,
    titleTextStyle: TextStyle(fontFamily: displayFamily, fontSize: 22, fontWeight: FontWeight.w600, color: paper),
  ),
  navigationBarTheme: appTheme.navigationBarTheme.copyWith(
    backgroundColor: maroon,
    indicatorColor: marigold.withValues(alpha: 0.32),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => TextStyle(
        fontSize: 11,
        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        color: states.contains(WidgetState.selected) ? paper : paper.withValues(alpha: 0.62),
      ),
    ),
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        size: 24,
        color: states.contains(WidgetState.selected) ? paper : paper.withValues(alpha: 0.62),
      ),
    ),
  ),
);

String formatPaise(int paise) {
  final rupees = (paise / 100).toStringAsFixed(2);
  return "₹$rupees";
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r"\s+")).where((part) => part.isNotEmpty).toList();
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
