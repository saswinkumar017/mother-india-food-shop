import "package:flutter/material.dart";

/// Exact New Year 2027 artwork extracted from the Midnight reference design.
class NewYearArt {
  const NewYearArt._();

  static const String _base = "assets/new_year";

  static const String night = "$_base/night.webp";
  static const String logo = "$_base/logo.png";
  static const String goldYear = "$_base/goldyear.png";
  static const String filigree = "$_base/thread.png";
  static const String wheel = "$_base/wheel.png";

  static String art(String name) => "$_base/art/$name.png";
  static String pick(String name) => "$_base/picks/$name.png";
  static String icon(String name) => "$_base/icons/$name.png";
}

/// White-on-transparent SVG artwork rendered at 4x, tinted to [color].
class NewYearIcon extends StatelessWidget {
  const NewYearIcon(this.name,
      {super.key, required this.size, this.color, this.opacity = 1});

  final String name;
  final double size;
  final Color? color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      NewYearArt.icon(name),
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    return opacity == 1 ? image : Opacity(opacity: opacity, child: image);
  }
}
