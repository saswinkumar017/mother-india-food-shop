import "dart:ui" as ui;

import "package:flutter/material.dart";

import "new_year_art.dart";
import "theme.dart";

/// One destination shown in [FloatingNavBar].
class FloatingNavDestination {
  const FloatingNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Bottom padding for scrollables inside a shell using `extendBody: true`.
///
/// The outer Scaffold already reports the bar's full height as
/// `MediaQuery.padding.bottom`, so this adds breathing room above the pill.
double floatingNavClearance(BuildContext context, {double gap = 16}) =>
    MediaQuery.paddingOf(context).bottom + gap;

/// Detached, frosted pill bottom bar shared by the customer and admin shells.
///
/// Colours are read from the ambient [NavigationBarThemeData], so the customer
/// shell keeps the cream/maroon brand and the admin shell follows the live
/// campaign palette without duplicating colour decisions here.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  }) : assert(destinations.length >= 2);

  final List<FloatingNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const double barHeight = 68;
  static const double _radius = barHeight / 2;

  static const _fallbackSelected = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: maroon,
  );
  static const _fallbackUnselected = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: muted,
  );

  @override
  Widget build(BuildContext context) {
    // Midnight customer chrome uses the reference's full-width wine footer
    // with the exact Home/Menu/Orders/Chat/Profile line icons.
    if (Theme.of(context).extension<ShopColors>()?.midnight ?? false) {
      return _MidnightFooterNav(
        destinations: destinations,
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
      );
    }
    final theme = Theme.of(context).navigationBarTheme;
    final background = theme.backgroundColor ?? paper;
    final indicator = theme.indicatorColor ?? marigold.withValues(alpha: 0.28);
    final darkBar = background.computeLuminance() < 0.4;
    final selectedIcon = theme.iconTheme?.resolve({WidgetState.selected}) ??
        const IconThemeData(size: 24, color: maroon);
    final unselectedIcon = theme.iconTheme?.resolve({}) ??
        const IconThemeData(size: 24, color: muted);
    final selectedLabel =
        theme.labelTextStyle?.resolve({WidgetState.selected}) ??
            _fallbackSelected;
    final unselectedLabel =
        theme.labelTextStyle?.resolve({}) ?? _fallbackUnselected;
    final border = darkBar ? Colors.white.withValues(alpha: 0.16) : line;
    final shadow = darkBar ? Colors.black : maroon;
    final iconSize = selectedIcon.size ?? 24;

    final surfaceTop = Color.alphaBlend(
      Colors.white.withValues(alpha: darkBar ? 0.06 : 0.24),
      background,
    ).withValues(alpha: 0.92);
    final surfaceBottom = background.withValues(alpha: 0.84);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Align(
          alignment: Alignment.center,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                boxShadow: [
                  BoxShadow(
                    color: shadow.withValues(alpha: darkBar ? 0.42 : 0.16),
                    blurRadius: 28,
                    spreadRadius: -2,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: shadow.withValues(alpha: darkBar ? 0.18 : 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_radius),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [surfaceTop, surfaceBottom],
                      ),
                      borderRadius: BorderRadius.circular(_radius),
                      border: Border.all(color: border),
                    ),
                    child: SizedBox(
                      height: barHeight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 6),
                        child: Material(
                          type: MaterialType.transparency,
                          child: Row(
                            children: [
                              for (var i = 0; i < destinations.length; i++)
                                Expanded(
                                  child: _FloatingNavItem(
                                    destination: destinations[i],
                                    selected: i == selectedIndex,
                                    indicator: indicator,
                                    icon: i == selectedIndex
                                        ? destinations[i].selectedIcon
                                        : destinations[i].icon,
                                    iconSize: iconSize,
                                    iconColor: (i == selectedIndex
                                                ? selectedIcon
                                                : unselectedIcon)
                                            .color ??
                                        (i == selectedIndex ? maroon : muted),
                                    labelStyle: i == selectedIndex
                                        ? selectedLabel
                                        : unselectedLabel,
                                    onTap: () => onDestinationSelected(i),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    required this.destination,
    required this.selected,
    required this.indicator,
    required this.icon,
    required this.iconSize,
    required this.iconColor,
    required this.labelStyle,
    required this.onTap,
  });

  final FloatingNavDestination destination;
  final bool selected;
  final Color indicator;
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final TextStyle labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey("floating-nav-${destination.label}"),
        onTap: onTap,
        customBorder: const StadiumBorder(),
        splashColor: iconColor.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                width: 44,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? indicator : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: selected
                        ? iconColor.withValues(alpha: 0.10)
                        : Colors.transparent,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: indicator.withValues(alpha: 0.38),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : const [],
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: iconSize, color: iconColor),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  destination.label,
                  maxLines: 1,
                  softWrap: false,
                  style: labelStyle.copyWith(
                    height: 1.1,
                    letterSpacing: selected ? 0.1 : 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-width reference footer used by the New Year Midnight theme.
class _MidnightFooterNav extends StatelessWidget {
  const _MidnightFooterNav({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<FloatingNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _selected = Color(0xFFF3CF92);
  static const _unselected = Color(0xFFCCB4AA);

  static String _iconFor(String label) => switch (label.trim().toLowerCase()) {
        "menu" => "menu",
        "orders" => "orders",
        "chat" => "chat",
        "profile" => "profile",
        _ => "home",
      };

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF200F12),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final u = constraints.maxWidth / 390.0;
                return Container(
                  height: 70 * u,
                  decoration: BoxDecoration(
                    color: const Color(0xFF200F12),
                    border: Border(
                        top: BorderSide(
                            color: const Color(0xFF4F302E), width: 1 * u)),
                  ),
                  padding: EdgeInsets.fromLTRB(8 * u, 0, 8 * u, 6 * u),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Row(
                      children: [
                        for (var i = 0; i < destinations.length; i++)
                          Expanded(
                            child: _MidnightNavItem(
                              u: u,
                              destination: destinations[i],
                              iconName: _iconFor(destinations[i].label),
                              selected: i == selectedIndex,
                              onTap: () => onDestinationSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MidnightNavItem extends StatelessWidget {
  const _MidnightNavItem({
    required this.u,
    required this.destination,
    required this.iconName,
    required this.selected,
    required this.onTap,
  });

  final double u;
  final FloatingNavDestination destination;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? _MidnightFooterNav._selected
        : _MidnightFooterNav._unselected;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey("floating-nav-${destination.label}"),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10 * u),
        splashColor: color.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            if (selected)
              Positioned(
                top: 0,
                child: Container(
                  width: 34 * u,
                  height: 2 * u,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEC582),
                    boxShadow: [
                      BoxShadow(
                          color: const Color(0x78F8CB87), blurRadius: 10 * u),
                    ],
                  ),
                ),
              ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                NewYearIcon(iconName, size: 21 * u, color: color),
                SizedBox(height: 5 * u),
                Text(
                  destination.label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: "NewYearBody",
                    fontSize: 11.3 * u,
                    height: 1.1,
                    letterSpacing: 0.005 * 11.3 * u,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
