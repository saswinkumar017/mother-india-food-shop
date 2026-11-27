import "dart:math" as math;

import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/theme.dart";

/// The offers board. Public offers come from the shared catalogue; regular
/// customers also receive the member-only offers from the API, which is why
/// this screen needs a live session.
class OffersPage extends StatefulWidget {
  const OffersPage({super.key});

  @override
  State<OffersPage> createState() => _OffersPageState();
}

class _OffersPageState extends State<OffersPage> {
  late Future<List<Offer>> _data = _load();

  Future<List<Offer>> _load({bool refresh = false}) => contentRepository.offers(refresh: refresh, includeMember: true);

  Future<void> _refresh() async {
    setState(() => _data = _load(refresh: true));
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    final user = authService.current.value;
    return Scaffold(
      body: RefreshIndicator(
        color: brand,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 216,
              backgroundColor: maroon,
              foregroundColor: cream,
              surfaceTintColor: Colors.transparent,
              title: const Text("Offers", style: TextStyle(color: cream)),
              flexibleSpace: FlexibleSpaceBar(
                background: _OffersHeader(name: user?.name ?? ""),
              ),
            ),
            FutureBuilder<List<Offer>>(
              future: _data,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator(color: brand)),
                  );
                }
                if (snapshot.hasError) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(
                      icon: Icons.wifi_off_rounded,
                      title: "The offer board is out of reach",
                      body: "Check your connection and pull down to try again.",
                      action: OutlinedButton(onPressed: _refresh, child: const Text("Try again")),
                    ),
                  );
                }
                final offers = snapshot.data ?? const [];
                final public = offers.where((offer) => !offer.isMemberOnly).toList();
                final member = offers.where((offer) => offer.isMemberOnly).toList();
                if (offers.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(
                      icon: Icons.local_offer_outlined,
                      title: "No offers running",
                      body: "The counter is between festivals. New offers appear here the moment the shop publishes them.",
                      action: OutlinedButton(onPressed: _refresh, child: const Text("Check again")),
                    ),
                  );
                }
                return SliverList(
                  delegate: SliverChildListDelegate([
                    if (public.isNotEmpty) ...[
                      const _SectionHeading(title: "For everyone", caption: "No card needed — just come to the counter."),
                      for (final offer in public) _OfferCard(offer: offer),
                    ],
                    if (member.isNotEmpty) ...[
                      _SectionHeading(
                        title: "For regulars",
                        caption: user == null
                            ? "Sign in to see the member board."
                            : "Applied when the counter settles your card.",
                      ),
                      for (final offer in member) _OfferCard(offer: offer, member: true),
                    ],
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
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [maroon, Color(0xFF7A101C), brand],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -40,
            child: CustomPaint(size: const Size(240, 240), painter: _BloomPainter()),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 64, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    "ஒரு சிறு சந்தோஷம்",
                    style: TextStyle(color: marigold, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "A reason to smile.",
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(color: cream, height: 1.02),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name.isEmpty
                        ? "Set by the shop, not by code."
                        : "Set by the shop, for ${name.split(" ").first} and every regular.",
                    style: const TextStyle(color: Color(0xFFEBD9C6), fontSize: 13),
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
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = marigold.withValues(alpha: 0.22);
    for (var ring = 1; ring <= 4; ring++) {
      canvas.drawCircle(center, size.width * ring / 9, paint);
    }
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * size.width * 0.42;
      canvas.drawCircle(point, 2.2, Paint()..color = cream.withValues(alpha: 0.28));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(caption, style: const TextStyle(color: muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, this.member = false});

  final Offer offer;
  final bool member;

  @override
  Widget build(BuildContext context) {
    final image = offer.bannerImageUrl.isEmpty ? "/images/hero-festive-sweets.jpg" : offer.bannerImageUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Container(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: member ? brand.withValues(alpha: 0.28) : line),
          boxShadow: [
            BoxShadow(
              color: maroon.withValues(alpha: 0.06),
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
                        color: marigold,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(color: maroon.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Text(
                        offer.valueLabel.toUpperCase(),
                        style: const TextStyle(color: maroon, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1),
                      ),
                    ),
                  ),
                  if (member)
                    Positioned(
                      right: 14,
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: maroon.withValues(alpha: 0.86),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.workspace_premium_rounded, color: marigold, size: 13),
                            SizedBox(width: 5),
                            Text("REGULARS", style: TextStyle(color: cream, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
                          ],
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
                      style: const TextStyle(color: brand, fontSize: 11.5, fontWeight: FontWeight.w600),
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
                        child: Text(
                          member ? "Applied at settlement" : "Applied at the counter",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, size: 16, color: brand),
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
          const Icon(Icons.info_outline_rounded, size: 15, color: muted),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              "Offers cannot be combined beyond the shop's stacking rule. The counter always calculates the final amount.",
              style: TextStyle(color: muted, fontSize: 11.5, height: 1.5),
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
              decoration: BoxDecoration(color: marigold.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(icon, color: brand, size: 28),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 13, height: 1.5)),
            const SizedBox(height: 18),
            action,
          ],
        ),
      ),
    );
  }
}
