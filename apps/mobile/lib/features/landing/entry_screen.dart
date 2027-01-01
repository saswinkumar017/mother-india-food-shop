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
    this.crackers = false,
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

  /// Animated festive cracker/firework sparks over the artwork.
  final bool crackers;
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

const newYearSplash = SplashDesign(
  id: "new-year-midnight",
  label: "New Year Midnight & Gold",
  asset: "assets/campaigns/new-year-splash.webp",
  background: Color(0xFF102C32),
  tabletop: Color(0xFF071F25),
  slugAliases: ["new-year", "midnight"],
  crackers: true,
  button: SplashButtonStyle(
    right: 0.05,
    bottom: 0.02,
    widthFactor: 0.62,
    maxWidth: double.infinity,
    heightFactor: 0.068,
    radius: BorderRadius.all(Radius.circular(50)),
    border: Color(0xFFFFE0A1),
    gradient: [Color(0xFFFFF0BF), Color(0xFFE9C47E), Color(0xFFD7A75E)],
    labelColor: Color(0xFF142E30),
    arrowBackground: Color(0xFF142E30),
    arrowColor: Color(0xFFFFE7AF),
  ),
);

const splashRegistry = {
  "default-heritage": defaultSplash,
  "christmas-winter": christmasSplash,
  "new-year-midnight": newYearSplash,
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

SplashDesign splashDesignFor(Campaign? campaign) => splashRegistry[splashVisualIdFor(campaign)] ?? defaultSplash;

SplashDesign splashDesignForSlug(String slug) => splashRegistry[splashVisualIdForSlug(slug)] ?? defaultSplash;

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
                  RepaintBoundary(child: bundledArtwork),
                if (design.snow)
                  const Positioned.fill(
                    child: SnowLayer(key: ValueKey("snow")),
                  ),
                if (design.crackers)
                  const Positioned.fill(
                    child: NewYearCrackerLayer(key: ValueKey("new-year-crackers")),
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
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 12))
    ..repeat();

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

/// Festive gold sparkles, firework bursts and sparkler fountains for the New
/// Year splash. Painted entirely in Flutter (no sweet imagery) above the
/// artwork and below the entry button; reduced motion hides the layer.
///
/// Performance notes: this is a full-screen overlay, so every per-frame
/// allocation shows up on budget phones. The painter below therefore uses
/// precomputed particle tables, one reusable [Paint], no shaders and no Path
/// allocations, and repaints at 30 fps instead of fighting the display's
/// 60/90 Hz refresh rate for a gentle ambient effect.
class NewYearCrackerLayer extends StatefulWidget {
  const NewYearCrackerLayer({super.key});

  @override
  State<NewYearCrackerLayer> createState() => _NewYearCrackerLayerState();
}

class _NewYearCrackerLayerState extends State<NewYearCrackerLayer> with SingleTickerProviderStateMixin {
  static const double _seconds = 9;
  static const double _paintFps = 30;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );
  final ValueNotifier<double> _frame = ValueNotifier<double>(0);
  int _bucket = -1;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_sample);
    _controller.repeat();
  }

  void _sample() {
    final total = (_seconds * _paintFps).round();
    final bucket = (_controller.value * total).floor() % total;
    if (bucket == _bucket) return;
    _bucket = bucket;
    _frame.value = bucket / total;
  }

  @override
  void dispose() {
    _controller.removeListener(_sample);
    _controller.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return const SizedBox.shrink(key: ValueKey("crackers-off"));
    }
    return IgnorePointer(
      key: const ValueKey("crackers-on"),
      child: RepaintBoundary(
        child: ValueListenableBuilder<double>(
          valueListenable: _frame,
          builder: (context, progress, _) => CustomPaint(
            willChange: true,
            painter: _NewYearCrackerPainter(progress: progress),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

const Color _crackerGold = Color(0xFFE9C47E);
const Color _crackerLightGold = Color(0xFFFFF0BF);
const Color _crackerCream = Color(0xFFFFF6DF);
const Color _crackerMint = Color(0xFFC0DED2);
const Color _crackerSpark = Color(0xFFFFD98F);

const List<Color> _crackerStarColors = [_crackerGold, _crackerLightGold, _crackerMint];
const List<Color> _crackerParticleColors = [_crackerGold, _crackerLightGold, _crackerMint, _crackerCream];

class _StarSeed {
  const _StarSeed(this.x, this.y, this.radius, this.phase, this.freq, this.color, this.star);

  final double x;
  final double y;
  final double radius;
  final double phase;
  final int freq;
  final int color;
  final bool star;
}

List<_StarSeed> _buildStarSeeds() {
  final random = math.Random(19);
  return List.generate(30, (_) {
    return _StarSeed(
      random.nextDouble(),
      random.nextDouble() * 0.94,
      (0.6 + random.nextDouble() * 1.6),
      random.nextDouble() * math.pi * 2,
      1 + random.nextInt(3),
      random.nextInt(3),
      random.nextInt(3) == 0,
    );
  });
}

final List<_StarSeed> _crackerStarSeeds = _buildStarSeeds();

class _ParticleSeed {
  const _ParticleSeed(this.dirX, this.dirY, this.reach, this.bright, this.color, this.dot, this.dotRadius);

  final double dirX;
  final double dirY;
  final double reach;
  final double bright;
  final int color;
  final bool dot;
  final double dotRadius;
}

class _CrackleSeed {
  const _CrackleSeed(this.dx, this.dy, this.distance, this.radius);

  final double dx;
  final double dy;
  final double distance;
  final double radius;
}

class _CrackerBurst {
  _CrackerBurst({
    required this.x,
    required this.y,
    required this.delay,
    required this.duration,
    required this.radius,
    required this.color,
    required int seed,
  }) {
    final random = math.Random(seed);
    const count = 16;
    particles = List.generate(count, (i) {
      final angle = (i / count) * math.pi * 2 + (random.nextDouble() - 0.5) * 0.24;
      final colorIndex = i % 5 == 0
          ? 3
          : i % 7 == 0
              ? 2
              : -1;
      return _ParticleSeed(
        math.cos(angle),
        math.sin(angle),
        0.48 + random.nextDouble() * 0.52,
        0.65 + random.nextDouble() * 0.35,
        colorIndex,
        i % 3 == 0,
        0.9 + random.nextDouble() * 1.0,
      );
    });
    crackles = List.generate(6, (_) {
      final angle = random.nextDouble() * math.pi * 2;
      return _CrackleSeed(
        math.cos(angle),
        math.sin(angle),
        0.22 + random.nextDouble() * 0.25,
        0.8 + random.nextDouble() * 0.9,
      );
    });
  }

  final double x;
  final double y;
  final double delay;
  final double duration;
  final double radius;
  final Color color;
  late final List<_ParticleSeed> particles;
  late final List<_CrackleSeed> crackles;
}

final List<_CrackerBurst> _crackerBursts = [
  _CrackerBurst(x: 0.14, y: 0.15, delay: 0.0, duration: 1.9, radius: 0.23, color: _crackerGold, seed: 3),
  _CrackerBurst(x: 0.86, y: 0.18, delay: 0.14, duration: 1.7, radius: 0.21, color: _crackerLightGold, seed: 5),
  _CrackerBurst(x: 0.10, y: 0.44, delay: 0.30, duration: 1.8, radius: 0.20, color: _crackerMint, seed: 7),
  _CrackerBurst(x: 0.90, y: 0.46, delay: 0.43, duration: 1.7, radius: 0.19, color: _crackerGold, seed: 11),
  _CrackerBurst(x: 0.18, y: 0.70, delay: 0.58, duration: 1.7, radius: 0.18, color: _crackerLightGold, seed: 13),
  _CrackerBurst(x: 0.84, y: 0.70, delay: 0.72, duration: 1.8, radius: 0.19, color: _crackerGold, seed: 17),
  _CrackerBurst(x: 0.50, y: 0.10, delay: 0.86, duration: 1.6, radius: 0.16, color: _crackerMint, seed: 19),
];

class _SparkSeed {
  const _SparkSeed(this.angle, this.speed, this.phase, this.radius);

  final double angle;
  final double speed;
  final double phase;
  final double radius;
}

List<_SparkSeed> _buildSparkSeeds(int seed) {
  final random = math.Random(seed);
  return List.generate(16, (_) {
    return _SparkSeed(
      -math.pi / 2 + (random.nextDouble() - 0.5) * 1.55,
      0.06 + random.nextDouble() * 0.13,
      random.nextDouble(),
      0.7 + random.nextDouble() * 1.0,
    );
  });
}

final List<_SparkSeed> _leftSparkSeeds = _buildSparkSeeds(23);
final List<_SparkSeed> _rightSparkSeeds = _buildSparkSeeds(29);

class _NewYearCrackerPainter extends CustomPainter {
  _NewYearCrackerPainter({required this.progress});

  final double progress;
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final u = size.width / 390.0;
    _paint
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.srcOver;
    _paintAmbientStars(canvas, size, u);
    _paintShimmer(canvas, size, u);
    for (final burst in _crackerBursts) {
      final durationFraction = burst.duration / 9.0;
      var local = (progress - burst.delay / 9.0) / durationFraction;
      if (local < 0) local += 1.0 / durationFraction;
      if (local <= 0 || local >= 1) continue;
      _paintBurst(canvas, size, burst, local, u);
    }
    _paintSparkler(canvas, size, const Offset(0.07, 0.845), 0.06, _leftSparkSeeds, u);
    _paintSparkler(canvas, size, const Offset(0.93, 0.865), 0.21, _rightSparkSeeds, u);
  }

  void _paintAmbientStars(Canvas canvas, Size size, double u) {
    final phaseT = progress * math.pi * 2;
    for (final star in _crackerStarSeeds) {
      final twinkle = 0.5 + 0.5 * math.sin(phaseT * star.freq + star.phase);
      final alpha = 0.08 + 0.58 * twinkle * twinkle * twinkle;
      final cx = star.x * size.width + math.sin(phaseT + star.phase) * 3 * u;
      final cy = star.y * size.height + math.cos(phaseT + star.phase) * 2 * u;
      final radius = star.radius * u;
      _paint.color = _crackerStarColors[star.color].withValues(alpha: alpha);
      if (star.star) {
        _paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.05 * u
          ..strokeCap = StrokeCap.round;
        final arm = radius * 2.3;
        canvas.drawLine(Offset(cx - arm, cy), Offset(cx + arm, cy), _paint);
        canvas.drawLine(Offset(cx, cy - arm), Offset(cx, cy + arm), _paint);
        _paint.style = PaintingStyle.fill;
        canvas.drawCircle(Offset(cx, cy), radius * 0.9, _paint);
      } else {
        canvas.drawCircle(Offset(cx, cy), radius, _paint);
      }
    }
  }

  void _paintShimmer(Canvas canvas, Size size, double u) {
    final sweep = (progress * 2.0) % 1.0;
    final fade = math.sin(sweep * math.pi);
    if (fade <= 0.02) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.42);
    final centerX = (sweep - 0.5) * size.width * 1.7;
    final height = size.height * 1.6;
    _paint.color = _crackerCream.withValues(alpha: 0.035 * fade);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(centerX, 0), width: 190 * u, height: height),
      _paint,
    );
    _paint.color = _crackerLightGold.withValues(alpha: 0.055 * fade);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(centerX, 0), width: 78 * u, height: height),
      _paint,
    );
    canvas.restore();
  }

  void _paintBurst(Canvas canvas, Size size, _CrackerBurst burst, double t, double u) {
    final center = Offset(size.width * burst.x, size.height * burst.y);
    final maxRadius = size.width * burst.radius;
    final fade = math.pow(1 - t, 1.5).toDouble();
    final eased = 1 - math.pow(1 - t, 3).toDouble();
    final color = burst.color;

    // Layered translucent discs fake a soft radial glow without allocating a
    // gradient shader on every frame.
    _paint.color = color.withValues(alpha: 0.042 * fade);
    for (var ring = 0; ring < 4; ring++) {
      canvas.drawCircle(center, maxRadius * (0.58 - ring * 0.125), _paint);
    }

    if (t < 0.24) {
      final flash = 1 - t / 0.24;
      _paint.color = _crackerCream.withValues(alpha: 0.70 * flash);
      canvas.drawCircle(center, (5 + 15 * flash) * u, _paint);
    }

    final gravity = maxRadius * 0.30 * t * t;
    final previousT = math.max(0.0, t - 0.13);
    final previousEased = 1 - math.pow(1 - previousT, 3).toDouble();
    for (final particle in burst.particles) {
      final head = Offset(
        center.dx + particle.dirX * maxRadius * particle.reach * eased,
        center.dy + particle.dirY * maxRadius * particle.reach * eased + gravity,
      );
      final tail = Offset(
        center.dx + particle.dirX * maxRadius * particle.reach * previousEased,
        center.dy + particle.dirY * maxRadius * particle.reach * previousEased + gravity * 0.82,
      );
      final particleColor = particle.color < 0 ? color : _crackerParticleColors[particle.color];
      _paint
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.4 * u
        ..color = particleColor.withValues(alpha: 0.16 * fade * particle.bright);
      canvas.drawLine(tail, head, _paint);
      _paint
        ..strokeWidth = 1.25 * u
        ..color = particleColor.withValues(alpha: 0.86 * fade * particle.bright);
      canvas.drawLine(tail, head, _paint);
      if (particle.dot) {
        _paint.style = PaintingStyle.fill;
        _paint.color = _crackerCream.withValues(alpha: 0.82 * fade);
        canvas.drawCircle(head, particle.dotRadius * u, _paint);
      }
    }
    _paint
      ..style = PaintingStyle.fill
      ..color = _crackerLightGold.withValues(alpha: 0.50 * fade);
    for (final crackle in burst.crackles) {
      final distance = maxRadius * crackle.distance * eased;
      final spark = Offset(
        center.dx + crackle.dx * distance,
        center.dy + crackle.dy * distance + maxRadius * 0.12 * t * t,
      );
      canvas.drawCircle(spark, crackle.radius * u, _paint);
    }
  }

  void _paintSparkler(Canvas canvas, Size size, Offset base, double delay, List<_SparkSeed> seeds, double u) {
    final local = ((progress - delay) / 0.34) % 1.0;
    if (local > 0.82) return;
    final active = math.sin(math.pi * local / 0.82).clamp(0.0, 1.0).toDouble();
    if (active <= 0.02) return;
    final origin = Offset(base.dx * size.width, base.dy * size.height);
    _paint
      ..style = PaintingStyle.fill
      ..color = _crackerLightGold.withValues(alpha: 0.035 * active);
    for (var ring = 0; ring < 3; ring++) {
      canvas.drawCircle(origin, (40 - ring * 9) * u, _paint);
    }

    for (var i = 0; i < seeds.length; i++) {
      final seed = seeds[i];
      final age = (progress * 7.0 + seed.phase) % 1.0;
      final distance = seed.speed * size.height * age * (0.55 + active * 0.45);
      final x = origin.dx + math.cos(seed.angle) * distance + math.sin(age * 9 + i) * 3 * u * age;
      final y = origin.dy + math.sin(seed.angle) * distance + 0.035 * size.height * age * age;
      _paint.color = (i % 4 == 0 ? _crackerCream : _crackerSpark).withValues(alpha: (1 - age) * 0.82 * active);
      canvas.drawCircle(Offset(x, y), seed.radius * u, _paint);
    }
    _paint.color = _crackerCream.withValues(alpha: 0.85 * active);
    canvas.drawCircle(origin, 2.2 * u, _paint);
  }

  @override
  bool shouldRepaint(_NewYearCrackerPainter oldDelegate) => oldDelegate.progress != progress;
}
