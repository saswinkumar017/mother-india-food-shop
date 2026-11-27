import "package:flutter/material.dart";

import "api_client.dart";

/// Images shipped inside the APK. The menu must render on a phone with no
/// connection, so the counter photography travels with the app.
const bundledImages = {
  "bread-loaf.jpg",
  "wheat-bread.jpg",
  "coconut-bun.jpg",
  "butter-biscuits.jpg",
  "chocolate-cake.jpg",
  "white-cake.jpg",
  "red-velvet-cake.jpg",
  "rusk.jpg",
  "veg-puff.jpg",
  "egg-puff.jpg",
  "pepper-sev.jpg",
  "jangiri.jpg",
  "rose-milk.jpg",
  "pista-milk.jpg",
  "vanilla-milk.jpg",
  "chocolate-milk.jpg",
  "badam-milk.jpg",
  "chandrakala.jpg",
  "cookies.jpg",
  "halwa-badam.jpg",
  "halwa-carrot.jpg",
  "halwa-moong.jpg",
  "halwa-wheat.jpg",
  "hero-counter-sweets.jpg",
  "hero-festive-sweets.jpg",
  "hero-jalebi.jpg",
  "hero-laddoo.jpg",
  "hero-murukku.jpg",
  "laddu.jpg",
  "marigold.jpg",
  "mixture.jpg",
  "murukku.jpg",
  "mysore-pak.jpg",
  "pakoda.jpg",
  "shop-counter.jpg",
  "sweet-bread.jpg",
  "diya.jpg",
};

Widget _placeholder() => const ColoredBox(
      color: Color(0xFFE7D8C3),
      child: Center(child: Icon(Icons.bakery_dining_outlined, color: Color(0xFF6B4A3A))),
    );

Widget _remote(String path, BoxFit fit) => Image.network(
      mediaUrl(path),
      fit: fit,
      errorBuilder: (_, __, ___) => _placeholder(),
    );

/// One crop, one warm scrim: every product photo reads as part of the same
/// counter, whether it comes from the bundle or the network.
class CounterImage extends StatelessWidget {
  const CounterImage({super.key, required this.path, this.fit = BoxFit.cover, this.radius = 18, this.scrim = true});

  final String path;
  final BoxFit fit;
  final double radius;
  final bool scrim;

  @override
  Widget build(BuildContext context) {
    final name = path.split("/").last;
    final image = bundledImages.contains(name)
        ? Image.asset(
            "assets/images/$name",
            fit: fit,
            errorBuilder: (_, __, ___) => _remote(path, fit),
          )
        : _remote(path, fit);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          image,
          if (scrim)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x3D000000)],
                    stops: [0.55, 1],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
