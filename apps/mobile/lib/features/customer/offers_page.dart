import "dart:math" as math;

import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/auth_service.dart";
import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/theme.dart";

/// The offers board. Every offer comes from the shared catalogue and is
/// available to guests and signed-in customers alike.
class OffersPage extends StatefulWidget {
  const OffersPage({super.key, this.focusOfferId});

  /// When opened from a notification, the linked offer is brought to the top
  /// of its section and highlighted.
  final String? focusOfferId;

  @override
  State<OffersPage> createState() => _OffersPageState();
}

class _OffersPageState extends State<OffersPage> {
  late Future<List<Offer>> _data = _load();

  Future<List<Offer>> _load({bool refresh = false}) => contentRepository.offers(refresh: refresh);

  Future<void> _refresh() async {
    setState(() {
      _data = _load(refresh: true);
    });
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    final user = authService.current.value;
    final scheme = Theme.of(context).colorScheme;
    final barInk = readableTextOn(scheme.primary, preferred: scheme.onSurface);
    return Scaffold(
      body: RefreshIndicator(
        color: surfaceAccent(context),
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 216,
              backgroundColor: scheme.primary,
              foregroundColor: barInk,
              surfaceTintColor: Colors.transparent,
              systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemStatusBarContrastEnforced: false,
              ),
              title: Text("Offers", style: TextStyle(color: barInk)),
              flexibleSpace: FlexibleSpaceBar(
                background: _OffersHeader(name: user?.name ?? ""),
              ),
            ),
            FutureBuilder<List<Offer>>(
              future: _data,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator(color: surfaceAccent(context))),
                  );
                }
                if (snapshot.hasError) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(
                      icon: Icons.wifi_off_rounded,
                      title: "The offer board is out of reach",
                      body: "Check your connection and pull down to try again.",
                      action: OutlinedButton(
                          onPressed: _refresh,
                          style: surfaceOutlinedButtonStyle(context),
                          child: const Text("Try again")),
                    ),
                  );
                }
                List<Offer> prioritize(List<Offer> source) {
                  final focus = widget.focusOfferId;
                  if (focus == null) return source;
                  final index = source.indexWhere((offer) => offer.id == focus);
                  if (index <= 0) return source;
                  return [source[index], ...source.sublist(0, index), ...source.sublist(index + 1)];
                }

                final offers = prioritize(snapshot.data ?? const []);
                if (offers.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(
                      icon: Icons.local_offer_outlined,
                      title: "No offers running",
                      body:
                          "The counter is between festivals. New offers appear here the moment the shop publishes them.",
                      action: OutlinedButton(
                          onPressed: _refresh,
                          style: surfaceOutlinedButtonStyle(context),
                          child: const Text("Check again")),
                    ),
                  );
                }
                return SliverList(
                  delegate: SliverChildListDelegate([
                    const _SectionHeading(
                        title: "Running now", caption: "Open to everyone — just come to the counter."),
                    for (final offer in offers) _OfferCard(offer: offer, highlighted: offer.id == widget.focusOfferId),
                    const _FinePrint(),
                  ]),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _OffersHeader extends StatelessWidget {
  const _OffersHeader({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primary = scheme.primary;
    final accent = scheme.secondary;
    final onHero = readableTextOn(primary, preferred: scheme.onSurface);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, Color.lerp(primary, accent, 0.55)!],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -40,
            child: CustomPaint(size: const Size(240, 240), painter: _BloomPainter(color: accent, dot: onHero)),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 64, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    "ஒரு சிறு சந்தோஷம்",
                    style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "A reason to smile.",
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(color: onHero, height: 1.02),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name.isEmpty
                        ? "Set by the shop, not by code."
                        : "Set by the shop, for ${name.split(" ").first} and everyone else.",
                    style: TextStyle(color: onHero.withValues(alpha: 0.82), fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BloomPainter extends CustomPainter {
  const _BloomPainter({required this.color, required this.dot});

  final Color color;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withValues(alpha: 0.22);
    for (var ring = 1; ring <= 4; ring++) {
      canvas.drawCircle(center, size.width * ring / 9, paint);
    }
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * size.width * 0.42;
      canvas.drawCircle(point, 2.2, Paint()..color = dot.withValues(alpha: 0.28));
    }
  }

  @override
  bool shouldRepaint(covariant _BloomPainter oldDelegate) => oldDelegate.color != color || oldDelegate.dot != dot;
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.caption});

  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
          const SizedBox(height: 2),
          Text(caption,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72), fontSize: 12)),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, this.highlighted = false});

  final Offer offer;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = offer.bannerImageUrl.isEmpty ? "/images/hero-festive-sweets.jpg" : offer.bannerImageUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Container(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: highlighted ? scheme.primary : line,
            width: highlighted ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(alpha: highlighted ? 0.16 : 0.06),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 156,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CounterImage(path: image, radius: 0),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: scheme.secondary,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.18),
                              blurRadius: 12,
                              offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Text(
                        offer.valueLabel,
                        style: TextStyle(
                            color: readableTextOn(scheme.secondary, preferred: ink),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (offer.titleTa.isNotEmpty)
                    Text(
                      offer.titleTa,
                      style: TextStyle(color: scheme.primary, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  const SizedBox(height: 3),
                  Text(offer.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19)),
                  const SizedBox(height: 6),
                  Text(offer.description, style: const TextStyle(color: muted, fontSize: 13, height: 1.45)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.verified_rounded, size: 15, color: leaf),
                      const SizedBox(width: 6),
                      Expanded(
                        child: const Text(
                          "Applied at the counter",
                          style: TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ),
                    ],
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

class _FinePrint extends StatelessWidget {
  const _FinePrint();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 15, color: surfaceMuted(context)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "Offers cannot be combined beyond the shop's stacking rule. The counter always calculates the final amount.",
              style: TextStyle(color: surfaceMuted(context), fontSize: 11.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.body, required this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(icon, color: surfaceAccent(context), size: 28),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 6),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72), fontSize: 13, height: 1.5)),
            const SizedBox(height: 18),
            action,
          ],
        ),
      ),
    );
  }
}
