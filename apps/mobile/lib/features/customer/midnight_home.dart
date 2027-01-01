import "dart:async";
import "dart:math" as math;
import "dart:ui" show ImageFilter;

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/auth_service.dart";
import "../../core/cart.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/new_year_campaign.dart";
import "../../core/notifications.dart";

/// Isolated New Year 2027 "Midnight & Gold" customer Home.
///
/// Everything in this file is rendered only while the built-in New Year
/// campaign is live. The default Home and the rest of the shop are untouched.
class MidnightHome extends StatefulWidget {
  const MidnightHome({
    super.key,
    required this.user,
    required this.loading,
    required this.failed,
    required this.menu,
    required this.prices,
    required this.onRefresh,
    required this.onOpenMenu,
    required this.onOpenBasket,
    required this.onOpenVisit,
    required this.onOpenNotifications,
  });

  final AuthUser? user;
  final bool loading;
  final bool failed;
  final MenuContent? menu;
  final Map<String, int> prices;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenBasket;
  final VoidCallback onOpenVisit;
  final VoidCallback onOpenNotifications;

  @override
  State<MidnightHome> createState() => _MidnightHomeState();
}

class _MidnightHomeState extends State<MidnightHome> {
  final List<_BurstSpec> _bursts = [];
  int _nextBurst = 0;
  bool _introOpen = true;
  bool _introBurstsScheduled = false;
  final List<Timer> _timers = [];
  Size _surface = Size.zero;

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  void _scheduleIntroBursts(double width, double height) {
    if (_introBurstsScheduled) return;
    _introBurstsScheduled = true;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) return;
    final now = DateTime.now();
    _timers.add(Timer(const Duration(milliseconds: 500), () {
      if (!mounted || !_introOpen) return;
      _spawnBurst(Offset(width * 0.24, height * 0.30), 13, now.millisecondsSinceEpoch + 1);
      _spawnBurst(Offset(width * 0.76, height * 0.34), 13, now.millisecondsSinceEpoch + 2);
    }));
    _timers.add(Timer(const Duration(milliseconds: 760), () {
      if (!mounted || !_introOpen) return;
      _spawnBurst(Offset(width * 0.50, height * 0.48), 15, now.millisecondsSinceEpoch + 3);
    }));
  }

  void _spawnBurst(Offset origin, int count, int seed) {
    if ((MediaQuery.maybeOf(context)?.disableAnimations ?? false)) return;
    final id = _nextBurst++;
    setState(() {
      if (_bursts.length >= 12) _bursts.removeAt(0);
      _bursts.add(_BurstSpec(id: id, origin: origin, count: count, seed: seed));
    });
  }

  void _removeBurst(int id) {
    if (!mounted) return;
    setState(() => _bursts.removeWhere((b) => b.id == id));
  }

  void _openIntro() {
    setState(() => _introOpen = true);
    _introBurstsScheduled = false;
  }

  void _closeIntro() {
    setState(() => _introOpen = false);
  }

  void _celebrate() {
    final size = _surface;
    setState(() => _introOpen = false);
    if (size.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _spawnBurst(Offset(size.width * 0.27, size.height * 0.30), 16, now + 11);
    _spawnBurst(Offset(size.width * 0.74, size.height * 0.26), 14, now + 12);
    _timers.add(Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      _spawnBurst(Offset(size.width * 0.50, size.height * 0.44), 18, now + 13);
    }));
  }

  void _backdropTap(Offset local, Size size) {
    _spawnBurst(local, 14, DateTime.now().microsecondsSinceEpoch);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: newYearTheme,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          _surface = Size(width, height);
          final u = width / 390.0;
          if (_introOpen) {
            _scheduleIntroBursts(width, height);
          }
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: newYearOverlayStyle,
            child: ColoredBox(
              color: newYearCream,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _StarsLayer(u: u, count: 24, opacity: 0.24, seed: 11),
                    ),
                  ),
                  Positioned.fill(
                    child: TickerMode(
                      enabled: !_introOpen,
                      child: RefreshIndicator(
                        color: newYearGoldDeep,
                        backgroundColor: newYearCard,
                        onRefresh: widget.onRefresh,
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            SliverToBoxAdapter(
                              child: _MidnightHeader(
                                u: u,
                                user: widget.user,
                                onOpenNotifications: widget.onOpenNotifications,
                              ),
                            ),
                            if (widget.loading && widget.menu == null)
                              const SliverFillRemaining(
                                hasScrollBody: false,
                                child: Center(
                                  child: CircularProgressIndicator(color: newYearTeal),
                                ),
                              )
                            else if (widget.menu == null)
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: _MidnightError(u: u, onRetry: widget.onRefresh),
                              )
                            else ...[
                              SliverToBoxAdapter(
                                child: _MidnightBody(
                                  u: u,
                                  menu: widget.menu!,
                                  prices: widget.prices,
                                  onOpenMenu: widget.onOpenMenu,
                                  onOpenBasket: widget.onOpenBasket,
                                  onOpenVisit: widget.onOpenVisit,
                                  onReplay: _openIntro,
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: SizedBox(height: floatingNavClearance(context, gap: 18 * u + 8)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_introOpen)
                    Positioned.fill(
                      child: _IntroOverlay(
                        u: u,
                        onClose: _closeIntro,
                        onCelebrate: _celebrate,
                        onBackdropTap: (local, size) => _backdropTap(local, size),
                      ),
                    ),
                  for (final burst in _bursts)
                    Positioned(
                      left: burst.origin.dx,
                      top: burst.origin.dy,
                      child: IgnorePointer(
                        child: _StarBurst(
                          key: ValueKey(burst.id),
                          u: u,
                          count: burst.count,
                          seed: burst.seed,
                          onDone: () => _removeBurst(burst.id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BurstSpec {
  const _BurstSpec({required this.id, required this.origin, required this.count, required this.seed});

  final int id;
  final Offset origin;
  final int count;
  final int seed;
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _MidnightHeader extends StatelessWidget {
  const _MidnightHeader({required this.u, required this.user, required this.onOpenNotifications});

  final double u;
  final AuthUser? user;
  final VoidCallback onOpenNotifications;

  String _initials(String? name) {
    final parts = (name ?? "").trim().split(RegExp(r"\s+")).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return "MI";
    if (parts.length == 1) return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    final name = (user?.name ?? "").trim();
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A242B), Color(0xFF123D42)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30 * u)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF071F25).withValues(alpha: 0.18),
            blurRadius: 26 * u,
            offset: Offset(0, 14 * u),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30 * u)),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.7, -0.8),
                    radius: 1.1,
                    colors: [const Color(0xFF286164).withValues(alpha: 0.9), const Color(0x00286164)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(child: CustomPaint(painter: _HeaderRingsPainter(u: u))),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: _HomeCrackerLayer(
                  u: u,
                  seed: 5,
                  opacity: 0.8,
                  bursts: const [Offset(0.16, 0.24), Offset(0.84, 0.20), Offset(0.72, 0.80)],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(22 * u, topPad + 23 * u, 22 * u, 25 * u),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _BrandMark(u: u),
                      SizedBox(width: 10 * u),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "MOTHER INDIA",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: newYearBodyFamily,
                                fontSize: 13 * u,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6 * u,
                                color: newYearLight,
                              ),
                            ),
                            SizedBox(height: 4 * u),
                            Text(
                              "FOOD SHOP",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: newYearBodyFamily,
                                fontSize: 9 * u,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.7 * u,
                                color: newYearGold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _BellButton(u: u, onTap: onOpenNotifications),
                      SizedBox(width: 10 * u),
                      Container(
                        width: 34 * u,
                        height: 34 * u,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: newYearGold,
                          shape: BoxShape.circle,
                          border: Border.all(color: newYearGold.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          _initials(name),
                          style: TextStyle(
                            fontFamily: newYearBodyFamily,
                            fontSize: 12 * u,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF173438),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 20 * u),
                  Text(
                    "A fresh chapter begins",
                    style: TextStyle(
                      fontFamily: newYearBodyFamily,
                      fontSize: 12 * u,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFFBFCebF).withValues(alpha: 0.95),
                    ),
                  ),
                  SizedBox(height: 5 * u),
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontFamily: newYearDisplayFamily,
                        fontSize: 31 * u,
                        height: 1.12,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.8 * u,
                        color: newYearLight,
                      ),
                      children: [
                        const TextSpan(text: "Hello, "),
                        TextSpan(
                          text: "2027.",
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            color: const Color(0xFFF1CC85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 6 * u),
                  Text(
                    "Here's to a year of warm bakes and sweeter moments.",
                    style: TextStyle(
                      fontFamily: newYearBodyFamily,
                      fontSize: 12 * u,
                      height: 1.45,
                      color: const Color(0xFFD4DFD4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.u});

  final double u;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60 * u,
      height: 60 * u,
      child: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: CustomPaint(size: Size(60 * u, 60 * u), painter: _OrbitPainter(u: u)),
          ),
          Container(
            width: 53 * u,
            height: 53 * u,
            padding: EdgeInsets.all(3 * u),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF0D2C33),
              border: Border.all(color: const Color(0xFFF9DFAC), width: 1.1 * u),
              boxShadow: [
                BoxShadow(
                  color: newYearGold.withValues(alpha: 0.24),
                  blurRadius: 14 * u,
                  spreadRadius: 1 * u,
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                "assets/new_year/midnight_logo.png",
                fit: BoxFit.cover,
                cacheWidth: (53 * u * MediaQuery.devicePixelRatioOf(context)).round(),
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF10373C)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({required this.u});

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2 * u;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 * u
      ..color = newYearGold.withValues(alpha: 0.34);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -0.9, 3.6, false, ring);
    final spark = Paint()..color = const Color(0xFFFFE7AF);
    final pos = Offset(center.dx + math.cos(-0.85) * radius, center.dy + math.sin(-0.85) * radius);
    canvas.drawCircle(pos, 2.4 * u, spark);
    canvas.drawCircle(Offset(center.dx + math.cos(2.6) * radius, center.dy + math.sin(2.6) * radius), 1.4 * u,
        Paint()..color = newYearGold.withValues(alpha: 0.8));
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) => oldDelegate.u != u;
}

class _HeaderRingsPainter extends CustomPainter {
  const _HeaderRingsPainter({required this.u});

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.9, size.height * 0.02);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * u
      ..color = newYearGold.withValues(alpha: 0.22);
    for (final r in [52.0, 78.0, 112.0, 152.0]) {
      canvas.drawCircle(center, r * u, paint);
    }
    final dot = Paint()..color = newYearGold.withValues(alpha: 0.52);
    canvas.drawCircle(Offset(size.width * 0.16, size.height * 0.3), 2.2 * u, dot);
    canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.5), 1.6 * u, dot);
  }

  @override
  bool shouldRepaint(covariant _HeaderRingsPainter oldDelegate) => oldDelegate.u != u;
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.u, required this.onTap});

  final double u;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: "Notifications",
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ListenableBuilder(
          listenable: notificationsController,
          builder: (context, _) {
            final count = notificationsController.unreadCount;
            return SizedBox(
              width: 42 * u,
              height: 42 * u,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 38 * u,
                    height: 38 * u,
                    decoration: BoxDecoration(
                      color: newYearLight.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                      border: Border.all(color: newYearGold.withValues(alpha: 0.24)),
                    ),
                    child: Icon(Icons.notifications_none_rounded, size: 22 * u, color: newYearLight),
                  ),
                  if (count > 0)
                    Positioned(
                      right: 1 * u,
                      top: 1 * u,
                      child: Container(
                        constraints: BoxConstraints(minWidth: 17 * u, minHeight: 17 * u),
                        padding: EdgeInsets.symmetric(horizontal: 4 * u),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: newYearGold,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [BoxShadow(color: Color(0xFF071F25), spreadRadius: 1.2)],
                        ),
                        child: Text(
                          count > 99 ? "99+" : "$count",
                          style: TextStyle(
                            fontFamily: newYearBodyFamily,
                            fontSize: 9.5 * u,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF173438),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scroll body
// ---------------------------------------------------------------------------

class _MidnightBody extends StatelessWidget {
  const _MidnightBody({
    required this.u,
    required this.menu,
    required this.prices,
    required this.onOpenMenu,
    required this.onOpenBasket,
    required this.onOpenVisit,
    required this.onReplay,
  });

  final double u;
  final MenuContent menu;
  final Map<String, int> prices;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenBasket;
  final VoidCallback onOpenVisit;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CampaignHeroCard(u: u, onExplore: onOpenMenu),
        _ReplayRow(u: u, onReplay: onReplay),
        Padding(
          padding: EdgeInsets.fromLTRB(20 * u, 12 * u, 20 * u, 0),
          child: _FreshCard(u: u),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20 * u, 20 * u, 20 * u, 24 * u),
          child: _QuickActions(
            u: u,
            onOpenMenu: onOpenMenu,
            onOpenBasket: onOpenBasket,
            onOpenVisit: onOpenVisit,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20 * u),
          child: _PicksSection(
            u: u,
            menu: menu,
            prices: prices,
            onOpenBasket: onOpenBasket,
          ),
        ),
      ],
    );
  }
}

class _CampaignHeroCard extends StatelessWidget {
  const _CampaignHeroCard({required this.u, required this.onExplore});

  final double u;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(16 * u, 17 * u, 16 * u, 0),
      constraints: BoxConstraints(minHeight: 216 * u),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF10333A), Color(0xFF0B242B)],
        ),
        borderRadius: BorderRadius.circular(24 * u),
        border: Border.all(color: const Color(0xFFA8864E).withValues(alpha: 0.44)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF071F25).withValues(alpha: 0.24),
            blurRadius: 22 * u,
            offset: Offset(0, 12 * u),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24 * u),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.55, -0.55),
                    radius: 1.0,
                    colors: [const Color(0xFF2E6867).withValues(alpha: 0.9), const Color(0x002E6867)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: _HomeCrackerLayer(
                  u: u,
                  seed: 9,
                  opacity: 0.55,
                  bursts: const [Offset(0.12, 0.22), Offset(0.30, 0.80), Offset(0.86, 0.88)],
                ),
              ),
            ),
            Positioned(
              right: -13 * u,
              top: 8 * u,
              bottom: 0,
              width: 196 * u,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.9,
                  child: RepaintBoundary(child: CustomPaint(painter: _ClockMotifPainter(u: u))),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: EdgeInsets.all(7 * u),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18 * u),
                      border: Border.all(color: const Color(0xFFD9B978).withValues(alpha: 0.27)),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(21 * u, 21 * u, 21 * u, 20 * u),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10 * u, vertical: 5 * u),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [newYearGoldLight, newYearGold, newYearGoldDeep],
                        ),
                        borderRadius: BorderRadius.circular(20 * u),
                        border: Border.all(color: const Color(0xFFFFE9B8), width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: newYearGold.withValues(alpha: 0.38),
                            blurRadius: 12 * u,
                            offset: Offset(0, 4 * u),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 11 * u, color: const Color(0xFF142E30)),
                          SizedBox(width: 5 * u),
                          Text(
                            "HAPPY NEW YEAR 2027",
                            style: TextStyle(
                              fontFamily: newYearBodyFamily,
                              fontSize: 9 * u,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5 * u,
                              color: const Color(0xFF142E30),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 10 * u),
                    RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: newYearDisplayFamily,
                          fontSize: 33 * u,
                          height: 1.07,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.9 * u,
                          color: newYearLight,
                        ),
                        children: [
                          const TextSpan(text: "A sweeter\n"),
                          TextSpan(
                            text: "new beginning.",
                            style: TextStyle(color: const Color(0xFFF2D091)),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8 * u),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 205 * u),
                      child: Text(
                        "Celebrate the little joys. Share something freshly baked.",
                        style: TextStyle(
                          fontFamily: newYearBodyFamily,
                          fontSize: 12 * u,
                          height: 1.55,
                          color: const Color(0xFFD2DDD1),
                        ),
                      ),
                    ),
                    SizedBox(height: 14 * u),
                    _GoldButton(
                      u: u,
                      label: "Explore the counter",
                      onTap: onExplore,
                      trailingArrow: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClockMotifPainter extends CustomPainter {
  const _ClockMotifPainter({required this.u});

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.58, size.height * 0.55);
    final r = size.shortestSide * 0.46;
    _paintClock(canvas, center, r, u, opacity: 0.55, includeYear: true);
  }

  @override
  bool shouldRepaint(covariant _ClockMotifPainter oldDelegate) => oldDelegate.u != u;
}

void _paintClock(
  Canvas canvas,
  Offset center,
  double r,
  double u, {
  double opacity = 1,
  bool includeYear = false,
}) {
  final gold = newYearGold.withValues(alpha: 0.78 * opacity);
  final faint = newYearGold.withValues(alpha: 0.32 * opacity);
  // Halo
  final haloRect = Rect.fromCircle(center: center, radius: r * 1.25);
  canvas.drawCircle(
    center,
    r * 1.25,
    Paint()
      ..shader = RadialGradient(
        colors: [newYearGold.withValues(alpha: 0.18 * opacity), newYearGold.withValues(alpha: 0)],
      ).createShader(haloRect),
  );
  // Rings
  canvas.drawCircle(
    center,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * u
      ..color = gold,
  );
  canvas.drawCircle(
    center,
    r * 0.82,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 * u
      ..color = faint,
  );
  // Dashed outer ring dots
  final dot = Paint()..color = newYearGold.withValues(alpha: 0.55 * opacity);
  for (var i = 0; i < 28; i++) {
    final a = i * math.pi * 2 / 28;
    canvas.drawCircle(center + Offset(math.cos(a), math.sin(a)) * (r * 1.12), 1.3 * u, dot);
  }
  // Hour ticks
  final tick = Paint()
    ..strokeWidth = 1.4 * u
    ..strokeCap = StrokeCap.round
    ..color = gold;
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi * 2 / 12;
    final inner = center + Offset(math.cos(a), math.sin(a)) * (r * 0.70);
    final outer = center + Offset(math.cos(a), math.sin(a)) * (r * 0.88);
    canvas.drawLine(inner, outer, tick);
  }
  // Hands
  final hand = Paint()
    ..strokeWidth = 2.2 * u
    ..strokeCap = StrokeCap.round
    ..color = newYearGold.withValues(alpha: 0.9 * opacity);
  canvas.drawLine(center, center + Offset(-r * 0.42, -r * 0.30), hand);
  canvas.drawLine(center, center + Offset(r * 0.05, -r * 0.62), hand);
  canvas.drawCircle(center, 3.4 * u, Paint()..color = newYearGold.withValues(alpha: 0.95 * opacity));
  canvas.drawCircle(center, 1.4 * u, Paint()..color = const Color(0xFF10333A));

  if (includeYear) {
    final painter = TextPainter(
      text: TextSpan(
        text: "2027",
        style: TextStyle(
          fontFamily: newYearDisplayFamily,
          fontSize: 19 * u,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.6 * u,
          color: newYearGold.withValues(alpha: 0.9 * opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Place the year inside the lower half of the clock face.
    painter.paint(canvas, center + Offset(-painter.width / 2, r * 0.04));
  }
}

class _ReplayRow extends StatelessWidget {
  const _ReplayRow({required this.u, required this.onReplay});

  final double u;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20 * u, 12 * u, 20 * u, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              "NEW YEAR CELEBRATION Â· 2027",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 10 * u,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8 * u,
                color: const Color(0xFF61766C),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: "Replay magic",
            child: InkWell(
              onTap: onReplay,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4 * u, vertical: 6 * u),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh_rounded, size: 15 * u, color: const Color(0xFF285650)),
                    SizedBox(width: 4 * u),
                    Text(
                      "Replay magic",
                      style: TextStyle(
                        fontFamily: newYearBodyFamily,
                        fontSize: 11 * u,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF285650),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FreshCard extends StatelessWidget {
  const _FreshCard({required this.u});

  final double u;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14 * u),
      decoration: BoxDecoration(
        color: newYearCard,
        borderRadius: BorderRadius.circular(18 * u),
        border: Border.all(color: const Color(0xFFDDDCCC)),
      ),
      child: Row(
        children: [
          Container(
            width: 38 * u,
            height: 38 * u,
            decoration: BoxDecoration(
              color: const Color(0xFFE7EDE2),
              borderRadius: BorderRadius.circular(12 * u),
            ),
            child: Icon(Icons.schedule_rounded, size: 20 * u, color: const Color(0xFF225750)),
          ),
          SizedBox(width: 12 * u),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Fresh through the day",
                  style: TextStyle(
                    fontFamily: newYearBodyFamily,
                    fontSize: 13 * u,
                    fontWeight: FontWeight.w700,
                    color: newYearInk,
                  ),
                ),
                SizedBox(height: 2 * u),
                Text(
                  "Sweet bread and buns, baked fresh.",
                  style: TextStyle(
                    fontFamily: newYearBodyFamily,
                    fontSize: 11 * u,
                    height: 1.35,
                    color: newYearMuted,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8 * u),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 11 * u, vertical: 7 * u),
            decoration: BoxDecoration(
              color: const Color(0xFFF2E5C9),
              borderRadius: BorderRadius.circular(20 * u),
            ),
            child: Text(
              "9 AM",
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 11 * u,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF5D4826),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions({
    required this.u,
    required this.onOpenMenu,
    required this.onOpenBasket,
    required this.onOpenVisit,
  });

  final double u;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenBasket;
  final VoidCallback onOpenVisit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final basketCount = ref.watch(cartProvider).fold<int>(0, (sum, line) => sum + line.qty);
    return Row(
      children: [
        Expanded(
          child: _QuickTile(
            u: u,
            icon: Icons.grid_view_rounded,
            label: "Menu",
            onTap: onOpenMenu,
          ),
        ),
        SizedBox(width: 12 * u),
        Expanded(
          child: _QuickTile(
            u: u,
            icon: Icons.shopping_basket_outlined,
            label: "Basket",
            badge: basketCount > 0 ? (basketCount > 99 ? "99+" : "$basketCount") : null,
            onTap: onOpenBasket,
          ),
        ),
        SizedBox(width: 12 * u),
        Expanded(
          child: _QuickTile(
            u: u,
            icon: Icons.storefront_outlined,
            label: "Visit",
            onTap: onOpenVisit,
          ),
        ),
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.u, required this.icon, required this.label, required this.onTap, this.badge});

  final double u;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18 * u),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 51 * u,
                  height: 51 * u,
                  decoration: BoxDecoration(
                    color: newYearCard,
                    borderRadius: BorderRadius.circular(17 * u),
                    border: Border.all(color: const Color(0xFFDEDFD0)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF223B39).withValues(alpha: 0.06),
                        blurRadius: 12 * u,
                        offset: Offset(0, 4 * u),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 24 * u, color: const Color(0xFF245752)),
                ),
                if (badge != null)
                  Positioned(
                    right: -4 * u,
                    top: -4 * u,
                    child: Container(
                      constraints: BoxConstraints(minWidth: 19 * u, minHeight: 19 * u),
                      padding: EdgeInsets.symmetric(horizontal: 5 * u),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: newYearGold,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: newYearCream, width: 1.5 * u),
                      ),
                      child: Text(
                        badge!,
                        style: TextStyle(
                          fontFamily: newYearBodyFamily,
                          fontSize: 9.5 * u,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF173438),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 7 * u),
            Text(
              label,
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 12 * u,
                fontWeight: FontWeight.w600,
                color: newYearInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PicksSection extends ConsumerWidget {
  const _PicksSection({
    required this.u,
    required this.menu,
    required this.prices,
    required this.onOpenBasket,
  });

  final double u;
  final MenuContent menu;
  final Map<String, int> prices;
  final VoidCallback onOpenBasket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = menu.products.where((p) => p.isAvailable).toList();
    final ordered = [
      ...available.where((p) => p.isFeatured),
      ...available.where((p) => !p.isFeatured),
    ];
    final picks = ordered.take(2).toList();
    if (picks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                "Today's picks",
                style: TextStyle(
                  fontFamily: newYearDisplayFamily,
                  fontSize: 26 * u,
                  height: 1.15,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.4 * u,
                  color: newYearInk,
                ),
              ),
            ),
            Text(
              "Freshly baked",
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 12 * u,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF527267),
              ),
            ),
          ],
        ),
        SizedBox(height: 12 * u),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: picks.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 16 * u,
            crossAxisSpacing: 13 * u,
            childAspectRatio: 0.76,
          ),
          itemBuilder: (context, index) {
            final product = picks[index];
            final price = prices[product.id] ?? product.pricePaise;
            return _PickTile(
              key: ValueKey("midnight-pick-${product.id}"),
              u: u,
              product: product,
              price: price,
              onTap: () {
                _addToCart(ref, product, price);
                ScaffoldMessenger.maybeOf(context)
                  ?..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text("${product.name} added to basket"),
                      duration: const Duration(seconds: 2),
                      action: SnackBarAction(
                        label: "View",
                        textColor: newYearGold,
                        onPressed: onOpenBasket,
                      ),
                    ),
                  );
              },
            );
          },
        ),
      ],
    );
  }

  static void _addToCart(WidgetRef ref, Product product, int price) {
    ref.read(cartProvider.notifier).update((state) {
      final index = state.indexWhere((line) => line.productId == product.id);
      if (index >= 0) {
        final next = [...state];
        next[index] = next[index].copyWith(qty: next[index].qty + 1);
        return next;
      }
      return [
        ...state,
        CartLine(
          productId: product.id,
          name: product.name,
          pricePaise: price,
          imageUrl: product.imageUrl,
        ),
      ];
    });
  }
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    super.key,
    required this.u,
    required this.product,
    required this.price,
    required this.onTap,
  });

  final double u;
  final Product product;
  final int price;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: "${product.name}, ${_rupeeLabel(price)}. Add to basket",
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16 * u),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.1,
              child: product.imageUrl.trim().isEmpty
                  ? Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7EDE2),
                        borderRadius: BorderRadius.circular(16 * u),
                      ),
                      child: Icon(Icons.bakery_dining_rounded, size: 36 * u, color: const Color(0xFF245752)),
                    )
                  : CounterImage(
                      path: product.imageUrl,
                      radius: 16 * u,
                      scrim: false,
                      fit: BoxFit.cover,
                    ),
            ),
            SizedBox(height: 7 * u),
            Text(
              product.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 13 * u,
                fontWeight: FontWeight.w700,
                color: newYearInk,
              ),
            ),
            SizedBox(height: 3 * u),
            Text(
              _rupeeLabel(price),
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 13 * u,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF285650),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _rupeeLabel(int paise) => "â‚¹${(paise / 100).toStringAsFixed(2)}";

// ---------------------------------------------------------------------------
// Intro overlay
// ---------------------------------------------------------------------------

class _IntroOverlay extends StatelessWidget {
  const _IntroOverlay({
    required this.u,
    required this.onClose,
    required this.onCelebrate,
    required this.onBackdropTap,
  });

  final double u;
  final VoidCallback onClose;
  final VoidCallback onCelebrate;
  final void Function(Offset local, Size size) onBackdropTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => onBackdropTap(event.localPosition, size),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: ColoredBox(
                // Translucent scrim: the shop Home stays visible as a soft blur behind the card.
                color: const Color(0xA6071F25),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0, -0.42),
                              radius: 0.95,
                              colors: [const Color(0x332B6868), const Color(0x002B6868)],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: _StarsLayer(u: u, count: 32, opacity: 0.55, seed: 23, edgeFocused: true),
                      ),
                    ),
                    SafeArea(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.symmetric(horizontal: 24 * u, vertical: 18 * u),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: 366 * u),
                            child: _IntroCard(
                              u: u,
                              onClose: onClose,
                              onCelebrate: onCelebrate,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.u, required this.onClose, required this.onCelebrate});

  final double u;
  final VoidCallback onClose;
  final VoidCallback onCelebrate;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0, 0.8],
          colors: [Color(0xFF0B2830), Color(0xFF041318)],
        ),
        borderRadius: BorderRadius.circular(29 * u),
        border: Border.all(color: const Color(0xFFC8A56E)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF040F14).withValues(alpha: 0.45),
            blurRadius: 36 * u,
            offset: Offset(0, 20 * u),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28 * u),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.48),
                      radius: 0.9,
                      colors: [const Color(0xFF1E5052).withValues(alpha: 0.72), const Color(0x001E5052)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: EdgeInsets.all(8 * u),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(23 * u),
                      border: Border.all(color: const Color(0xFFD6B477).withValues(alpha: 0.33)),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: EdgeInsets.all(13 * u),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(19 * u),
                      border: Border.all(color: const Color(0xFFD6B477).withValues(alpha: 0.09)),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(23 * u, 28 * u, 23 * u, 24 * u),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 32 * u,
                        height: 32 * u,
                        padding: EdgeInsets.all(2 * u),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0D2C33),
                          border: Border.all(color: const Color(0xFFEFD29B), width: 1 * u),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            "assets/new_year/midnight_logo.png",
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF10373C)),
                          ),
                        ),
                      ),
                      SizedBox(width: 8 * u),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "MOTHER INDIA",
                            style: TextStyle(
                              fontFamily: newYearBodyFamily,
                              fontSize: 11 * u,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6 * u,
                              color: newYearLight,
                            ),
                          ),
                          SizedBox(height: 2 * u),
                          Text(
                            "FOOD SHOP",
                            style: TextStyle(
                              fontFamily: newYearBodyFamily,
                              fontSize: 8 * u,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.5 * u,
                              color: newYearGold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 4 * u),
                  SizedBox(
                    height: 154 * u,
                    width: 280 * u,
                    child: RepaintBoundary(child: CustomPaint(painter: _ClockArtPainter(u: u))),
                  ),
                  Text(
                    "HAPPY NEW YEAR",
                    style: TextStyle(
                      fontFamily: newYearBodyFamily,
                      fontSize: 10 * u,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3 * u,
                      color: newYearGold,
                    ),
                  ),
                  SizedBox(height: 2 * u),
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFF0BD), Color(0xFFF3CE88), Color(0xFFBD8744)],
                      stops: [0, 0.48, 1],
                    ).createShader(bounds),
                    child: Text(
                      "2027",
                      style: TextStyle(
                        fontFamily: newYearDisplayFamily,
                        fontSize: 86 * u,
                        height: 0.96,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -5 * u,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(height: 10 * u),
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: TextStyle(
                        fontFamily: newYearDisplayFamily,
                        fontSize: 29 * u,
                        height: 1.08,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.6 * u,
                        color: newYearLight,
                      ),
                      children: [
                        const TextSpan(text: "May your year be\n"),
                        TextSpan(
                          text: "sweet & golden.",
                          style: TextStyle(color: const Color(0xFFF2D18C), fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 10 * u),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 260 * u),
                    child: Text(
                      "From our family to yours, wishing you a beautiful year filled with happiness, warmth and little celebrations.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: newYearBodyFamily,
                        fontSize: 12 * u,
                        height: 1.6,
                        color: const Color(0xFFCFDCD1),
                      ),
                    ),
                  ),
                  SizedBox(height: 18 * u),
                  _GoldButton(
                    u: u,
                    label: "Let the celebration begin",
                    onTap: onCelebrate,
                    expanded: true,
                    leadingSpark: true,
                    trailingSpark: true,
                    fontSize: 13 * u,
                    minHeight: 46 * u,
                  ),
                  SizedBox(height: 13 * u),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_awesome, size: 12 * u, color: newYearGold),
                      SizedBox(width: 6 * u),
                      Flexible(
                        child: Text(
                          "Tap anywhere on the backdrop to scatter a little stardust.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: newYearBodyFamily,
                            fontSize: 10 * u,
                            height: 1.35,
                            color: const Color(0xFFC5C7A6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              top: 16 * u,
              right: 16 * u,
              child: Semantics(
                button: true,
                label: "Close celebration",
                child: InkWell(
                  onTap: onClose,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 31 * u,
                    height: 31 * u,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x88102F35).withValues(alpha: 0.53),
                      border: Border.all(color: const Color(0xFFC5B78B).withValues(alpha: 0.31)),
                    ),
                    child: Icon(Icons.close_rounded, size: 17 * u, color: const Color(0xFFF1D6A1)),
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

class _ClockArtPainter extends CustomPainter {
  const _ClockArtPainter({required this.u});

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.52);
    final r = size.height * 0.30;
    // Metal glow behind the clock.
    final glowRadius = r * 2.4;
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [newYearGold.withValues(alpha: 0.26), newYearGold.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius)),
    );
    // Firework rays around the clock.
    final rayPaint = Paint()
      ..strokeWidth = 1 * u
      ..strokeCap = StrokeCap.round
      ..color = newYearGold.withValues(alpha: 0.42);
    final rnd = math.Random(7);
    for (var i = 0; i < 14; i++) {
      final a = i * math.pi * 2 / 14 + 0.18;
      final len = r * (0.7 + rnd.nextDouble() * 0.55);
      final start = center + Offset(math.cos(a), math.sin(a)) * (r * 1.35);
      final end = start + Offset(math.cos(a), math.sin(a)) * len * 0.42;
      canvas.drawLine(start, end, rayPaint);
      final sparkSize = (1.4 + rnd.nextDouble() * 1.8) * u;
      canvas.drawCircle(end, sparkSize, Paint()..color = newYearGold.withValues(alpha: 0.62));
    }
    // Stylised star clusters.
    void starAt(Offset p, double s, double opacity) {
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 - math.pi / 2;
        final radius = i.isEven ? s : s * 0.32;
        final point = p + Offset(math.cos(a), math.sin(a)) * radius;
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, Paint()..color = newYearGold.withValues(alpha: opacity));
    }

    starAt(Offset(size.width * 0.18, size.height * 0.32), 7 * u, 0.72);
    starAt(Offset(size.width * 0.82, size.height * 0.28), 6 * u, 0.62);
    starAt(Offset(size.width * 0.24, size.height * 0.70), 4.5 * u, 0.5);
    starAt(Offset(size.width * 0.78, size.height * 0.68), 5 * u, 0.5);
    // Gold clock.
    _paintClock(canvas, center, r, u);
    // MIDNIGHT label.
    final label = TextPainter(
      text: TextSpan(
        text: "M I D N I G H T",
        style: TextStyle(
          fontFamily: newYearBodyFamily,
          fontSize: 7.5 * u,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.2 * u,
          color: newYearGold.withValues(alpha: 0.72),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(center.dx - label.width / 2, center.dy + r * 0.44));
  }

  @override
  bool shouldRepaint(covariant _ClockArtPainter oldDelegate) => oldDelegate.u != u;
}

// ---------------------------------------------------------------------------
// Stars, bursts, gold button, error
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Homepage crackers
// ---------------------------------------------------------------------------

/// Lightweight looping fireworks over the dark New Year panels. Hidden when
/// the system asks for reduced motion.
///
/// The particle table is generated once per widget and the painter repaints at
/// 30 fps using a single reusable Paint and no shaders, keeping these ambient
/// accents cheap even on budget devices.
class _HomeCrackerLayer extends StatefulWidget {
  const _HomeCrackerLayer({
    required this.u,
    required this.seed,
    required this.bursts,
    this.opacity = 1,
  });

  final double u;
  final int seed;
  final List<Offset> bursts;
  final double opacity;

  @override
  State<_HomeCrackerLayer> createState() => _HomeCrackerLayerState();
}

class _HomeCrackerLayerState extends State<_HomeCrackerLayer> with SingleTickerProviderStateMixin {
  static const double _seconds = 7.6;
  static const double _paintFps = 30;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7600),
  );
  final ValueNotifier<double> _frame = ValueNotifier<double>(0);
  int _bucket = -1;
  late _HomeCrackerScene _scene;

  @override
  void initState() {
    super.initState();
    _scene = _HomeCrackerScene(
      u: widget.u,
      seed: widget.seed,
      bursts: widget.bursts,
      opacity: widget.opacity,
    );
    _controller.addListener(_sample);
    _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _HomeCrackerLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.u != widget.u ||
        oldWidget.seed != widget.seed ||
        oldWidget.opacity != widget.opacity ||
        oldWidget.bursts != widget.bursts) {
      _scene = _HomeCrackerScene(
        u: widget.u,
        seed: widget.seed,
        bursts: widget.bursts,
        opacity: widget.opacity,
      );
    }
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
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return const SizedBox.shrink();
    }
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _frame,
        builder: (context, progress, _) => CustomPaint(
          willChange: true,
          painter: _HomeCrackerPainter(progress: progress, scene: _scene),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _HomeCrackerStar {
  const _HomeCrackerStar(this.x, this.y, this.phase, this.radius, this.color);

  final double x;
  final double y;
  final double phase;
  final double radius;
  final Color color;
}

class _HomeCrackerRay {
  const _HomeCrackerRay({
    required this.dx,
    required this.dy,
    required this.speed,
    required this.color,
    required this.dot,
    required this.dotRadius,
    required this.crackle,
  });

  final double dx;
  final double dy;
  final double speed;
  final Color color;
  final bool dot;
  final double dotRadius;
  final double crackle;
}

class _HomeCrackerBurstSeed {
  const _HomeCrackerBurstSeed(this.phase, this.rays);

  final double phase;
  final List<_HomeCrackerRay> rays;
}

class _HomeCrackerScene {
  _HomeCrackerScene({
    required this.u,
    required int seed,
    required this.bursts,
    required this.opacity,
  }) {
    const mint = Color(0xFFC0DED2);
    const light = Color(0xFFFFF0BF);
    const gold = Color(0xFFE9C47E);
    const deep = Color(0xFFD7A75E);
    final starRnd = math.Random(seed + 31);
    stars = List.generate(7, (i) {
      return _HomeCrackerStar(
        starRnd.nextDouble(),
        starRnd.nextDouble(),
        0.25 + 0.75 * starRnd.nextDouble(),
        (0.8 + starRnd.nextDouble() * 1.2) * u,
        i % 3 == 0 ? mint : (i.isEven ? light : gold),
      );
    });
    burstSeeds = List.generate(bursts.length, (b) {
      final rnd = math.Random(seed * 97 + b * 41);
      final twist = rnd.nextDouble() * math.pi * 2;
      const rays = 12;
      final list = List.generate(rays, (i) {
        final angle = twist + i * math.pi * 2 / rays;
        return _HomeCrackerRay(
          dx: math.cos(angle),
          dy: math.sin(angle),
          speed: 0.62 + rnd.nextDouble() * 0.38,
          color: i % 4 == 0 ? mint : (i.isEven ? light : deep),
          dot: i.isEven,
          dotRadius: 1.2 + rnd.nextDouble() * 0.9,
          crackle: i % 3 == 0 ? 5 + rnd.nextDouble() * 4 : -1,
        );
      });
      return _HomeCrackerBurstSeed((b * 0.37 + seed * 0.13) % 1.0, list);
    });
  }

  final double u;
  final List<Offset> bursts;
  final double opacity;
  late final List<_HomeCrackerStar> stars;
  late final List<_HomeCrackerBurstSeed> burstSeeds;
}

class _HomeCrackerPainter extends CustomPainter {
  const _HomeCrackerPainter({required this.progress, required this.scene});

  final double progress;
  final _HomeCrackerScene scene;
  static final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final u = scene.u;
    const mint = Color(0xFFC0DED2);
    const light = Color(0xFFFFF0BF);
    const gold = Color(0xFFE9C47E);
    final opacity = scene.opacity;
    final baseRadius = math.min(size.width, size.height) * 0.34;
    final paint = _paint
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.srcOver;

    for (final star in scene.stars) {
      final pulse = 0.25 + 0.75 * (0.5 + 0.5 * math.sin((progress * 2 + star.phase) * math.pi * 2));
      paint.color = star.color.withValues(alpha: 0.55 * pulse * opacity);
      canvas.drawCircle(Offset(star.x * size.width, star.y * size.height), star.radius, paint);
    }

    for (var b = 0; b < scene.bursts.length; b++) {
      final seed = scene.burstSeeds[b];
      final raw = (progress + seed.phase) % 1.0;
      final life = raw / 0.42;
      if (life <= 0 || life >= 1) continue;
      final t = Curves.easeOutCubic.transform(life);
      final fade = (1 - life).clamp(0.0, 1.0);
      final center = Offset(scene.bursts[b].dx * size.width, scene.bursts[b].dy * size.height);
      final radius = baseRadius * (0.35 + 0.65 * t);

      paint.color = gold.withValues(alpha: 0.038 * fade * opacity);
      for (var ring = 0; ring < 4; ring++) {
        canvas.drawCircle(center, radius * (1.05 - ring * 0.2), paint);
      }
      paint.color = light.withValues(alpha: 0.7 * fade * opacity);
      canvas.drawCircle(center, (2.2 + (1 - life) * 1.6) * u, paint);

      paint
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.15 * u;
      for (final ray in seed.rays) {
        final reach = radius * ray.speed;
        final head = Offset(center.dx + ray.dx * reach, center.dy + ray.dy * reach);
        final tail = Offset(center.dx + ray.dx * reach * 0.55, center.dy + ray.dy * reach * 0.55);
        paint.color = ray.color.withValues(alpha: 0.82 * fade * opacity);
        canvas.drawLine(tail, head, paint);
        if (ray.crackle > 0) {
          paint.color = light.withValues(alpha: 0.55 * fade * opacity);
          canvas.drawLine(
            head,
            Offset(head.dx + ray.dx * ray.crackle * u, head.dy + ray.dy * ray.crackle * u),
            paint,
          );
        }
      }
      paint.style = PaintingStyle.fill;
      for (final ray in seed.rays.where((ray) => ray.dot)) {
        final reach = radius * ray.speed;
        final head = Offset(center.dx + ray.dx * reach, center.dy + ray.dy * reach);
        paint.color = (ray.color == mint ? light : gold).withValues(alpha: 0.75 * fade * opacity);
        canvas.drawCircle(head, ray.dotRadius * u, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HomeCrackerPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.scene != scene;
}

class _StarsLayer extends StatelessWidget {
  const _StarsLayer({
    required this.u,
    required this.count,
    required this.opacity,
    required this.seed,
    this.edgeFocused = false,
  });

  final double u;
  final int count;
  final double opacity;
  final int seed;
  final bool edgeFocused;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _StarsPainter(u: u, count: count, opacity: opacity, seed: seed, edgeFocused: edgeFocused),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter({
    required this.u,
    required this.count,
    required this.opacity,
    required this.seed,
    required this.edgeFocused,
  });

  final double u;
  final int count;
  final double opacity;
  final int seed;
  final bool edgeFocused;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = math.Random(seed);
    final paint = Paint()..color = const Color(0xFFDBB36B).withValues(alpha: opacity);
    for (var i = 0; i < count; i++) {
      final x = edgeFocused && i.isEven
          ? (i % 4 == 0 ? rnd.nextDouble() * size.width * 0.16 : size.width * (1 - rnd.nextDouble() * 0.16))
          : rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final s = (1.2 + rnd.nextDouble() * 2.0) * u;
      if (i % 3 == 0) {
        canvas.drawCircle(
            Offset(x, y), s * 0.72, paint..color = const Color(0xFFDBB36B).withValues(alpha: opacity * 0.8));
      } else {
        final path = Path();
        final center = Offset(x, y);
        for (var p = 0; p < 8; p++) {
          final a = p * math.pi / 4;
          final radius = p.isEven ? s * 1.6 : s * 0.42;
          final point = center + Offset(math.cos(a), math.sin(a)) * radius;
          if (p == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint..color = const Color(0xFFDBB36B).withValues(alpha: opacity));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter oldDelegate) =>
      oldDelegate.u != u ||
      oldDelegate.count != count ||
      oldDelegate.opacity != opacity ||
      oldDelegate.seed != seed ||
      oldDelegate.edgeFocused != edgeFocused;
}

class _StarBurst extends StatefulWidget {
  const _StarBurst({super.key, required this.u, required this.count, required this.seed, required this.onDone});

  final double u;
  final int count;
  final int seed;
  final VoidCallback onDone;

  @override
  State<_StarBurst> createState() => _StarBurstState();
}

class _StarBurstState extends State<_StarBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_BurstParticle> _particles;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random(widget.seed);
    _particles = List.generate(widget.count, (i) {
      final angle = rnd.nextDouble() * math.pi * 2;
      final distance = (28 + rnd.nextDouble() * 98) * widget.u;
      final colors = [const Color(0xFFFFE7AF), const Color(0xFFD5AC69), const Color(0xFFC0DED2)];
      return _BurstParticle(
        dx: math.cos(angle) * distance,
        dy: math.sin(angle) * distance - 8 * widget.u,
        size: (3 + rnd.nextDouble() * 5) * widget.u,
        rotation: (rnd.nextDouble() - 0.5) * 5,
        color: colors[rnd.nextInt(colors.length)],
      );
    });
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          willChange: true,
          painter: _StarBurstPainter(progress: _controller.value, u: widget.u, particles: _particles),
          child: const SizedBox(width: 1, height: 1),
        ),
      ),
    );
  }
}

/// Paints the celebration click burst as lightweight vector sparkles instead
/// of rebuilding a stack of Transform/Opacity/Icon widgets every frame.
class _StarBurstPainter extends CustomPainter {
  _StarBurstPainter({required this.progress, required this.u, required this.particles});

  final double progress;
  final double u;
  final List<_BurstParticle> particles;
  final Paint _paint = Paint()
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);
    _paint.strokeWidth = math.max(1.0, 1.1 * u);
    for (final p in particles) {
      final cx = p.dx * t;
      final cy = p.dy * t + 14 * u * t * t;
      final arm = p.size * 0.62;
      final angle = p.rotation * t;
      final ax = math.cos(angle) * arm;
      final ay = math.sin(angle) * arm;
      _paint.color = p.color.withValues(alpha: 0.86 * fade);
      canvas.drawLine(Offset(cx - ax, cy - ay), Offset(cx + ax, cy + ay), _paint);
      canvas.drawLine(Offset(cx + ay, cy - ax), Offset(cx - ay, cy + ax), _paint);
      _paint
        ..style = PaintingStyle.fill
        ..color = p.color.withValues(alpha: fade);
      canvas.drawCircle(Offset(cx, cy), arm * 0.34, _paint);
      _paint.style = PaintingStyle.stroke;
    }
  }

  @override
  bool shouldRepaint(_StarBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.particles != particles;
}

class _BurstParticle {
  const _BurstParticle({
    required this.dx,
    required this.dy,
    required this.size,
    required this.rotation,
    required this.color,
  });

  final double dx;
  final double dy;
  final double size;
  final double rotation;
  final Color color;
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({
    required this.u,
    required this.label,
    required this.onTap,
    this.trailingArrow = false,
    this.expanded = false,
    this.leadingSpark = false,
    this.trailingSpark = false,
    this.fontSize,
    this.minHeight,
  });

  final double u;
  final String label;
  final VoidCallback onTap;
  final bool trailingArrow;
  final bool expanded;
  final bool leadingSpark;
  final bool trailingSpark;
  final double? fontSize;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final size = fontSize ?? 12 * u;
    final child = Container(
      constraints: BoxConstraints(minHeight: minHeight ?? 42 * u),
      padding: EdgeInsets.symmetric(horizontal: 17 * u, vertical: 11 * u),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8E0AA), Color(0xFFD7A75E)],
        ),
        borderRadius: BorderRadius.circular(30 * u),
        border: Border.all(color: const Color(0xFFFFE0A1)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF071F25).withValues(alpha: 0.26),
            blurRadius: 14 * u,
            offset: Offset(0, 7 * u),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leadingSpark) ...[
            Icon(Icons.auto_awesome, size: 14 * u, color: const Color(0xFF142E30)),
            SizedBox(width: 7 * u),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: size,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1 * u,
                color: const Color(0xFF142E30),
              ),
            ),
          ),
          if (trailingArrow) ...[
            SizedBox(width: 9 * u),
            Icon(Icons.arrow_forward_rounded, size: 17 * u, color: const Color(0xFF142E30)),
          ],
          if (trailingSpark) ...[
            SizedBox(width: 7 * u),
            Icon(Icons.auto_awesome, size: 14 * u, color: const Color(0xFF142E30)),
          ],
        ],
      ),
    );
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30 * u),
        child: child,
      ),
    );
  }
}

class _MidnightError extends StatelessWidget {
  const _MidnightError({required this.u, required this.onRetry});

  final double u;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(28 * u),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 40 * u, color: newYearMuted),
            SizedBox(height: 12 * u),
            const Text("The counter is out of reach right now.", style: TextStyle(color: newYearMuted)),
            SizedBox(height: 16 * u),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text("Try again"),
            ),
          ],
        ),
      ),
    );
  }
}
