import "package:flutter/material.dart";

import "campaign_scope.dart";
import "new_year_art.dart";
import "new_year_campaign.dart";
import "theme.dart";

/// The shop's brand mark, always clipped to a true circle.
///
/// `assets/logo.png` is a square cream tile with the circular emblem inset.
/// Clipping the square to a circle removes the tile corners completely, so the
/// mark reads as one round badge at every size instead of a square in a circle.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 38,
    this.backgroundColor = paper,
    this.ringColor,
    this.ringWidth = 1.2,
    this.shadows,
  });

  final double size;
  final Color backgroundColor;
  final Color? ringColor;
  final double ringWidth;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final ring = ringColor;
    final logoAsset =
        context.shop.midnight ? NewYearArt.logo : "assets/logo.png";
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        boxShadow: shadows,
      ),
      foregroundDecoration: ring == null
          ? null
          : BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ring, width: ringWidth),
            ),
      child: ClipOval(
        child: Image.asset(
          logoAsset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          semanticLabel: "Mother India Food Shop",
        ),
      ),
    );
  }
}

/// Shared top bar for customer and admin pages.
///
/// On root routes it leads with the circular [BrandMark], the page title and a
/// compact brand eyebrow. On pushed routes the brand mark yields to the normal
/// back button while the title stays on the same horizontal line. Action
/// buttons share one trailing inset, so icons line up with the page's 20dp
/// content margin in both shells.
class ShopTopBar extends StatelessWidget implements PreferredSizeWidget {
  const ShopTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.uppercaseSubtitle = true,
    this.subtitleColor,
    this.accentSubtitle = false,
    this.showBrandMark,
    this.toolbarHeight = 64,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool uppercaseSubtitle;
  final Color? subtitleColor;

  /// Prefer the campaign accent for the eyebrow; admin chrome uses this so its
  /// second line keeps the festival highlight against the darker command bar.
  final bool accentSubtitle;

  /// Defaults to showing the mark on root routes and the back button when the
  /// route can be popped.
  final bool? showBrandMark;
  final double toolbarHeight;

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final midnight = context.shop.midnight;
    final appBarTheme = theme.appBarTheme;
    final background = appBarTheme.backgroundColor ?? cream;
    final foreground = appBarTheme.foregroundColor ?? ink;
    final palette =
        CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final impliesDismissal =
        ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final showMark = showBrandMark ?? !impliesDismissal;
    final hasBack = !showMark && impliesDismissal;

    final preferredAccent = accentSubtitle ? palette.accent : palette.primary;
    final eyebrowColor =
        subtitleColor ?? readableTextOn(background, preferred: preferredAccent);
    final eyebrow = subtitle?.trim();
    final eyebrowStyle = uppercaseSubtitle
        ? TextStyle(
            fontFamily: midnight ? newYearBodyFamily : null,
            color: eyebrowColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            height: 1.2,
          )
        : TextStyle(
            fontFamily: midnight ? newYearBodyFamily : null,
            color: eyebrowColor,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
            height: 1.25,
          );

    final titleColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: midnight ? newYearDisplayFamily : displayFamily,
            fontSize: 19,
            fontWeight: midnight ? FontWeight.w400 : FontWeight.w700,
            height: 1.15,
            color: foreground,
          ),
        ),
        if (eyebrow != null && eyebrow.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            uppercaseSubtitle ? eyebrow.toUpperCase() : eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: eyebrowStyle,
          ),
        ],
      ],
    );

    final titleWidget = showMark
        ? Row(
            children: [
              BrandMark(
                size: 38,
                backgroundColor: paper,
                ringColor: foreground.withValues(alpha: 0.18),
                shadows: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(child: titleColumn),
            ],
          )
        : titleColumn;

    return AppBar(
      toolbarHeight: toolbarHeight,
      backgroundColor: background,
      foregroundColor: foreground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: hasBack,
      titleSpacing: showMark ? 20 : (hasBack ? 12 : 20),
      title: titleWidget,
      actions: actions.isEmpty ? null : actions,
      actionsPadding: const EdgeInsets.only(right: 8),
    );
  }
}
