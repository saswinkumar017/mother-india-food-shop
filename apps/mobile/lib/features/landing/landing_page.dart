import "dart:math" as math;

import "package:flutter/material.dart";

import "../../core/theme.dart";

/// The only screen a signed-out visitor sees. The app itself stays closed until
/// authentication finishes; this is the shopfront, not a guest mode.
class LandingPage extends StatefulWidget {
  const LandingPage({super.key, required this.onEnter});

  final VoidCallback onEnter;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> with TickerProviderStateMixin {
  late final AnimationController _kolam = AnimationController(vsync: this, duration: const Duration(seconds: 48))..repeat();
  late final AnimationController _steam = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void dispose() {
    _kolam.dispose();
    _steam.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [maroon, Color(0xFF6E0D18), brand],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -120,
              right: -110,
              child: AnimatedBuilder(
                animation: _kolam,
                builder: (context, _) => Transform.rotate(
                  angle: _kolam.value * 2 * math.pi,
                  child: CustomPaint(size: const Size(420, 420), painter: _KolamPainter()),
                ),
              ),
            ),
            Positioned(
              left: -140,
              bottom: 40,
              child: AnimatedBuilder(
                animation: _kolam,
                builder: (context, _) => Transform.rotate(
                  angle: -_kolam.value * 2 * math.pi,
                  child: CustomPaint(size: const Size(360, 360), painter: _KolamPainter(opacity: 0.07)),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _steam,
              builder: (context, _) => CustomPaint(
                size: MediaQuery.sizeOf(context),
                painter: _SteamPainter(progress: _steam.value),
              ),
            ),
            SafeArea(
              child: FadeTransition(
                opacity: fade,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(fade),
                  child: Column(
                    children: [
                      const Spacer(flex: 3),
                      Container(
                        width: 96,
                        height: 96,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cream,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 28, offset: const Offset(0, 12))],
                        ),
                        child: Image.asset("assets/logo.png", fit: BoxFit.contain),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        "MOTHER INDIA",
                        style: TextStyle(color: marigold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "Fresh from the counter,\nevery morning.",
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.displayMedium?.copyWith(color: cream, height: 1.08),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        "Sweets, halwa and hot bakery from our family counter —\npreorder, settle your card, and skip the queue.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFFEBD9C6), fontSize: 14, height: 1.5),
                      ),
                      const Spacer(flex: 2),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: FilledButton(
                          onPressed: widget.onEnter,
                          style: FilledButton.styleFrom(
                            backgroundColor: marigold,
                            foregroundColor: maroon,
                            minimumSize: const Size.fromHeight(58),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text("Step into the shop", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              SizedBox(width: 10),
                              Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        "Sign in or create an account to continue",
                        style: TextStyle(color: Color(0xFFD8BFA9), fontSize: 12),
                      ),
                      const Spacer(),
                      const _Marquee(),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Marquee extends StatefulWidget {
  const _Marquee();

  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 22))..repeat();
  final _scroll = ScrollController();

  static const _words = ["MYSORE PAK", "HALWA", "MURUKKU", "LADDU", "BUTTER BUN", "JANGIRI", "MIXTURE", "RUSK"];

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      // The first animation tick can arrive before the horizontal viewport has
      // measured its content; jumping then throws during the landing mount.
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      if (!position.hasContentDimensions || !position.hasViewportDimension) return;
      final target = _controller.value * 420;
      final max = position.maxScrollExtent;
      _scroll.jumpTo(target.clamp(0, max));
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            for (final word in _words) ...[
              Text(word, style: const TextStyle(color: Color(0xCCFBF4E6), fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 2.4)),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Icon(Icons.circle, size: 4, color: marigold),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KolamPainter extends CustomPainter {
  _KolamPainter({this.opacity = 0.12});

  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = marigold.withValues(alpha: opacity);
    final dot = Paint()..color = cream.withValues(alpha: opacity * 1.4);

    canvas.drawCircle(center, radius * 0.36, paint);
    canvas.drawCircle(center, radius * 0.62, paint);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final petal = center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.5;
      canvas.drawCircle(petal, radius * 0.2, paint);
      canvas.drawCircle(petal, 2.2, dot);
    }
    for (var i = 0; i < 16; i++) {
      final angle = i * math.pi / 8;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.82;
      canvas.drawCircle(point, 1.8, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _KolamPainter oldDelegate) => oldDelegate.opacity != opacity;
}

class _SteamPainter extends CustomPainter {
  _SteamPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = cream.withValues(alpha: 0.16);
    for (var i = 0; i < 4; i++) {
      final x = size.width * (0.2 + i * 0.2);
      final phase = (progress + i * 0.23) % 1;
      final path = Path()..moveTo(x, size.height * 0.62);
      for (var step = 0; step < 4; step++) {
        final y = size.height * 0.62 - step * 42 - phase * 60;
        path.cubicTo(x - 18, y - 14, x + 18, y - 30, x, y - 44);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SteamPainter oldDelegate) => oldDelegate.progress != progress;
}
