import "dart:ui" as ui;

import "package:flutter/material.dart";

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
double floatingNavClearance(BuildContext context, {double gap = 16}) => MediaQuery.paddingOf(context).bottom + gap;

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
    final theme = Theme.of(context).navigationBarTheme;
    final background = theme.backgroundColor ?? paper;
    final indicator = theme.indicatorColor ?? marigold.withValues(alpha: 0.28);
    final darkBar = background.computeLuminance() < 0.4;
    final selectedIcon = theme.iconTheme?.resolve({WidgetState.selected}) ?? const IconThemeData(size: 24, color: maroon);
    final unselectedIcon = theme.iconTheme?.resolve({}) ?? const IconThemeData(size: 24, color: muted);
    final selectedLabel = theme.labelTextStyle?.resolve({WidgetState.selected}) ?? _fallbackSelected;
    final unselectedLabel = theme.labelTextStyle?.resolve({}) ?? _fallbackUnselected;
    final border = darkBar ? Colors.white.withValues(alpha: 0.16) : line;
    final shadow = darkBar ? Colors.black : maroon;
    final iconSize = selectedIcon.size ?? 24;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            boxShadow: [
              BoxShadow(
                color: shadow.withValues(alpha: darkBar ? 0.34 : 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_radius),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: background.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(_radius),
                  border: Border.all(color: border),
                ),
                child: SizedBox(
                  height: barHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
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
                                icon: i == selectedIndex ? destinations[i].selectedIcon : destinations[i].icon,
                                iconSize: iconSize,
                                iconColor: (i == selectedIndex ? selectedIcon : unselectedIcon).color ?? (i == selectedIndex ? maroon : muted),
                                labelStyle: i == selectedIndex ? selectedLabel : unselectedLabel,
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected ? indicator : Colors.transparent,
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: iconSize, color: iconColor),
                const SizedBox(height: 1),
                Text(
                  destination.label,
                  maxLines: 1,
                  softWrap: false,
                  style: labelStyle.copyWith(height: 1.1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
