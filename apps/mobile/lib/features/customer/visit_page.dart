import "package:flutter/material.dart";
import "package:url_launcher/url_launcher.dart";

import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/theme.dart";

class VisitPage extends StatefulWidget {
  const VisitPage({super.key});

  @override
  State<VisitPage> createState() => _VisitPageState();
}

class _VisitPageState extends State<VisitPage> {
  late Future<Shop> _shop = contentRepository.shop();

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not open $url")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Shop>(
      future: _shop,
      builder: (context, snapshot) {
        final shop = snapshot.data ?? Shop.fallback;
        return Scaffold(
          body: RefreshIndicator(
            color: brand,
            onRefresh: () async {
              setState(() => _shop = contentRepository.shop(refresh: true));
              await _shop;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 260,
                  backgroundColor: maroon,
                  foregroundColor: cream,
                  surfaceTintColor: Colors.transparent,
                  title: const Text("Visit the shop", style: TextStyle(color: cream)),
                  flexibleSpace: const FlexibleSpaceBar(background: _Shopfront()),
                ),
                SliverList(
                  delegate: SliverChildListDelegate([
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: line),
                        ),
                        child: Column(
                          children: [
                            _InfoRow(
                              icon: Icons.schedule_rounded,
                              label: "Open today",
                              value: shop.hours.isEmpty ? "Daily, 8:00 AM – 9:00 PM" : shop.hours,
                              accent: leaf,
                            ),
                            const Divider(height: 26),
                            _InfoRow(
                              icon: Icons.place_outlined,
                              label: "Address",
                              value: shop.address.isEmpty ? "Ask the counter for the exact address." : shop.address,
                              accent: brand,
                            ),
                            const Divider(height: 26),
                            _InfoRow(
                              icon: Icons.call_outlined,
                              label: "Phone",
                              value: shop.phone.isEmpty ? "Not published yet" : shop.phone,
                              accent: marigold,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: shop.phone.isEmpty ? null : () => _open("tel:${shop.phone.replaceAll(RegExp(r"[^\d+]"), "")}"),
                              icon: const Icon(Icons.call_rounded, size: 18),
                              label: const Text("Call the shop"),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _open(shop.mapUrl),
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text("Open map"),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: OutlinedButton.icon(
                        onPressed: shop.whatsappNumber.isEmpty
                            ? null
                            : () => _open("https://wa.me/${shop.whatsappNumber.replaceAll(RegExp(r"[^\d]"), "")}"),
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                        label: const Text("Message on WhatsApp"),
                        style: OutlinedButton.styleFrom(foregroundColor: leaf),
                      ),
                    ),
                    const SizedBox(height: 26),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text("At the counter", style: Theme.of(context).textTheme.titleLarge),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          const _Note(
                            icon: Icons.local_fire_department_outlined,
                            title: "Hot batches through the day",
                            body: "Puffs, buns and halwa are refreshed morning and evening. Call ahead for a large order.",
                          ),
                          const SizedBox(height: 10),
                          _Note(
                            icon: Icons.workspace_premium_outlined,
                            title: "Your privilege card works here",
                            body: shop.discountRateBps > 0
                                ? "Show the card at the counter. Settle the full outstanding balance to receive the "
                                    "${(shop.discountRateBps / 100).toStringAsFixed(shop.discountRateBps % 100 == 0 ? 0 : 1)}% discount."
                                : "Show the card at the counter. The settlement discount is calculated there.",
                          ),
                          const SizedBox(height: 10),
                          const _Note(
                            icon: Icons.cake_outlined,
                            title: "Festival preorders",
                            body: "Sweets and savouries are made to order during Deepavali, Pongal and family functions.",
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        "Mother India Food Shop · the family counter",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 28),
                  ]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Shopfront extends StatelessWidget {
  const _Shopfront();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const CounterImage(path: "/images/shop-counter.jpg", radius: 0, scrim: false),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x66000000), Color(0x11000000), Color(0xCC430B12)],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("MOTHER INDIA", style: TextStyle(color: marigold, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 3)),
              const SizedBox(height: 4),
              Text("Come to the counter.", style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: cream)),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, required this.accent});

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
          child: Icon(icon, color: accent, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: const TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
              const SizedBox(height: 3),
              Text(value, style: const TextStyle(color: ink, fontSize: 14, height: 1.4, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: maroon, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                const SizedBox(height: 3),
                Text(body, style: const TextStyle(color: muted, fontSize: 12, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
