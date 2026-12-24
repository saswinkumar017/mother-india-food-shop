import "dart:io" show File;
import "dart:math" as math;

import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/api_client.dart";
import "../../core/models.dart";
import "../../core/splash_artwork_cache.dart";

/// One entry-screen design. The registry below maps a stable visual id to its
/// artwork, palette, button geometry/style and optional effect, so a new
/// festival needs a new registry entry, not a new screen.
class SplashDesign {
  const SplashDesign({
    required this.id,
    this.label = "",
    required this.asset,
    required this.background,
    required this.tabletop,
    required this.button,
    this.slugAliases = const [],
    this.snow = false,
  });

  final String id;
  final String label;
  final String asset;
  final Color background;
  final Color tabletop;
  final SplashButtonStyle button;

  /// Campaign slug fragments that select this design (case-insensitive).
  /// The entry without aliases is the permanent Default fallback, so a new
  /// festival is one registry entry: id, asset, palette, button style, aliases.
  final List<String> slugAliases;
  final bool snow;
}

class SplashButtonStyle {
  const SplashButtonStyle({
    required this.right,
    required this.bottom,
    required this.widthFactor,
    required this.maxWidth,
    required this.heightFactor,
    required this.radius,
    required this.border,
    required this.gradient,
    required this.labelColor,
    required this.arrowBackground,
    required this.arrowColor,
  });

  /// Insets are fractions of the painted artwork rectangle.
  final double right;
  final double bottom;
  final double widthFactor;
  final double maxWidth;

  /// Fraction of artwork height; 0 means "size to content" (min 48 dp).
  final double heightFactor;
  final BorderRadius radius;
  final Color border;
  final List<Color> gradient;
  final Color labelColor;
  final Color arrowBackground;
  final Color arrowColor;
}

const defaultSplash = SplashDesign(
  id: "default-heritage",
  label: "Default heritage",
  asset: "assets/campaigns/default-splash.webp",
  background: Color(0xFF430B12),
  tabletop: Color(0xFF70452F),
  button: SplashButtonStyle(
    right: 0.028,
    bottom: 0.0115,
    widthFactor: 0.49,
    maxWidth: double.infinity,
    heightFactor: 0.071,
    radius: BorderRadius.only(
      topLeft: Radius.circular(30),
      bottomLeft: Radius.circular(30),
      topRight: Radius.circular(8),
      bottomRight: Radius.circular(8),
    ),
    border: Color(0xFFFFC97A),
    gradient: [Color(0xFFFFFCDF), Color(0xFFFFEDC3), Color(0xFFE9BD76)],
    labelColor: Color(0xFF591423),
    arrowBackground: Color(0xFF67121E),
    arrowColor: Color(0xFFFFE3A4),
  ),
);

const christmasSplash = SplashDesign(
  id: "christmas-winter",
  label: "Christmas winter",
  asset: "assets/campaigns/christmas-splash.webp",
  background: Color(0xFF19374C),
  tabletop: Color(0xFF79513A),
  slugAliases: ["christmas"],
  snow: true,
  button: SplashButtonStyle(
    right: 0.04,
    bottom: 0.022,
    widthFactor: 0.59,
    maxWidth: 235,
    heightFactor: 0,
    radius: BorderRadius.all(Radius.circular(50)),
    border: Color(0xFFE6C88B),
    gradient: [Color(0xFFA63A4C), Color(0xFF74182C), Color(0xFF480E20)],
    labelColor: Color(0xFFFFF4DC),
    arrowBackground: Color(0xFFC69B50),
    arrowColor: Color(0xFF64182A),
  ),
);

const splashRegistry = {
  "default-heritage": defaultSplash,
  "christmas-winter": christmasSplash,
};

/// Stable visual id for a campaign slug. Designs are matched by their
/// registry aliases; anything unmatched falls back to Default. Adding a
/// festival = add one entry to [splashRegistry].
String splashVisualIdForSlug(String slug) {
  final normalized = slug.toLowerCase();
  if (normalized.isNotEmpty) {
    for (final design in splashRegistry.values) {
      if (design.slugAliases.any(normalized.contains)) return design.id;
    }
  }
  return defaultSplash.id;
}

/// Stable visual id for the live campaign.
String splashVisualIdFor(Campaign? campaign) => splashVisualIdForSlug(campaign?.slug ?? "");

SplashDesign splashDesignFor(Campaign? campaign) =>
    splashRegistry[splashVisualIdFor(campaign)] ?? defaultSplash;

SplashDesign splashDesignForSlug(String slug) =>
    splashRegistry[splashVisualIdForSlug(slug)] ?? defaultSplash;

/// The single interactive entry screen. It waits for a tap; it never replays on
/// resume because the root gate mounts it once per cold launch (and as the
/// signed-out shopfront after back or sign-out).
class EntryScreen extends StatelessWidget {
  const EntryScreen({
    super.key,
    this.onEnter,
    this.buttonLabel = "Enter Shop",
    this.campaign,
    this.artworkCache,
  });

  /// Runs when the entry button is tapped. Null while the app is restoring a
  /// saved session or entering it automatically; the button is then inactive.
  final VoidCallback? onEnter;

  /// Signed-out launches show "Enter Shop"; a restored session shows
  /// "Entering into shop..." until the next page opens automatically.
  final String buttonLabel;
  final Campaign? campaign;

  /// Optional override for widget tests; defaults to the persisted cache.
  final SplashArtworkCache? artworkCache;

  @override
  Widget build(BuildContext context) {
    final design = splashDesignFor(campaign);
    final customArtwork = campaign?.splashImageUrl ?? "";
    final cache = artworkCache ?? splashArtworkCache;
    final media = MediaQuery.of(context);
    final physicalWidth = math.max(1, (media.size.width * media.devicePixelRatio).round());
    // The bundled art is 1152 px wide; never ask the decoder to upscale it,
    // and decode smaller screens at their own density instead of full size.
    final bundledCacheWidth = math.min(physicalWidth, 1152);
    final bundledArtwork = Image.asset(
      design.asset,
      key: const ValueKey("splash-bundled-artwork"),
      fit: BoxFit.cover,
      cacheWidth: bundledCacheWidth,
      errorBuilder: (_, __, ___) => ColoredBox(color: design.background),
    );
    Widget customArtworkImage() {
      final cachedPath = cache.pathFor(customArtwork);
      if (cachedPath != null) {
        return Image.file(
          File(cachedPath),
          key: const ValueKey("splash-custom-artwork"),
          fit: BoxFit.cover,
          cacheWidth: math.min(physicalWidth, 2048),
          errorBuilder: (_, __, ___) => bundledArtwork,
        );
      }
      return Image.network(
        mediaUrl(customArtwork),
        key: const ValueKey("splash-custom-artwork"),
        fit: BoxFit.cover,
        cacheWidth: math.min(physicalWidth, 2048),
        errorBuilder: (_, __, ___) => bundledArtwork,
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The artwork is dark at the top edge; keep status icons light while the
      // splash is mounted, including when it launches a restored session.
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemStatusBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: design.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            return Stack(
              fit: StackFit.expand,
              children: [
                // Full-bleed artwork: cover scales up and crops the sides on
                // tall phones, so no top/bottom bands ever appear. An uploaded
                // campaign image replaces the bundled art, using the persisted
                // local copy offline and falling back to the bundled art only
                // if neither source can be loaded.
                if (customArtwork.isNotEmpty)
                  ListenableBuilder(
                    listenable: cache,
                    builder: (context, _) => customArtworkImage(),
                  )
                else
                  bundledArtwork,
                if (design.snow)
                  const Positioned.fill(
                    child: SnowLayer(key: ValueKey("snow")),
                  ),
                Positioned(
                  right: width * design.button.right,
                  bottom: height * design.button.bottom,
                  width: math.min(width * design.button.widthFactor, design.button.maxWidth),
                  child: SafeArea(
                    top: false,
                    left: false,
                    child: EntryButton(
                      style: design.button,
                      label: buttonLabel,
                      onPressed: onEnter,
                      height: design.button.heightFactor == 0 ? null : height * design.button.heightFactor,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class EntryButton extends StatefulWidget {
  const EntryButton({
    super.key,
    required this.style,
    this.onPressed,
    this.label = "Enter Shop",
    this.height,
  });

  final SplashButtonStyle style;
  final VoidCallback? onPressed;
  final String label;
  final double? height;

  @override
  State<EntryButton> createState() => _EntryButtonState();
}

class _EntryButtonState extends State<EntryButton> {
  bool _busy = false;

  void _tap() {
    if (_busy || widget.onPressed == null) return;
    _busy = true;
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.label,
      child: Material(
        color: Colors.transparent,
        borderRadius: style.radius,
        child: Ink(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: style.radius,
            border: Border.all(color: style.border),
            gradient: LinearGradient(colors: style.gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: const [BoxShadow(color: Color(0x55230600), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: InkWell(
            borderRadius: style.radius,
            onTap: widget.onPressed == null ? null : _tap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: style.labelColor,
                            fontFamily: "serif",
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: style.arrowBackground),
                      child: Icon(Icons.arrow_forward_rounded, size: 17, color: style.arrowColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sparse drifting snow behind the entry button. Tickers are muted offscreen by
/// Flutter, and reduced motion hides the layer entirely.
class SnowLayer extends StatefulWidget {
  const SnowLayer({super.key, this.flakes = 26});

  final int flakes;

  @override
  State<SnowLayer> createState() => _SnowLayerState();
}

class _SnowLayerState extends State<SnowLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return const SizedBox.shrink(key: ValueKey("snow-off"));
    }
    return IgnorePointer(
      key: const ValueKey("snow-on"),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _SnowPainter(progress: _controller.value, flakes: widget.flakes),
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter({required this.progress, required this.flakes});

  final double progress;
  final int flakes;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(7);
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.65);
    for (var i = 0; i < flakes; i++) {
      final x = random.nextDouble();
      final speed = 0.6 + random.nextDouble() * 0.8;
      final sizePx = 1.5 + random.nextDouble() * 2.5;
      final delay = random.nextDouble();
      final y = ((progress * speed + delay) % 1) * size.height;
      final drift = math.sin((progress + delay) * math.pi * 2) * 8;
      canvas.drawCircle(Offset(x * size.width + drift, y), sizePx, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.progress != progress || old.flakes != flakes;
}
