import "package:flutter/material.dart";
import "package:url_launcher/url_launcher.dart";

import "../../core/contact.dart";
import "../../core/contact_actions.dart";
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
        final phoneIsReal = !isPlaceholderPhone(shop.phone);
        final scheme = Theme.of(context).colorScheme;
        final onHero = readableTextOn(scheme.primary, preferred: scheme.onSurface);
        return Scaffold(
          body: RefreshIndicator(
            color: surfaceAccent(context),
            onRefresh: () async {
              setState(() {
                _shop = contentRepository.shop(refresh: true);
              });
              await _shop;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 260,
                  backgroundColor: scheme.primary,
                  foregroundColor: onHero,
                  surfaceTintColor: Colors.transparent,
                  title: Text("Visit the shop", style: TextStyle(color: onHero)),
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
                              accent: scheme.primary,
                            ),
                            const Divider(height: 26),
                            _InfoRow(
                              icon: Icons.call_outlined,
                              label: "Phone",
                              value: shop.phone.isEmpty ? "Not published yet" : shop.phone,
                              // This info card is cream paper, so the phone icon
                              // uses the dark campaign primary, not the gold accent.
                              accent: scheme.primary,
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
                              onPressed: phoneIsReal ? () => _open("tel:${shop.phone.replaceAll(RegExp(r"[^\d+]"), "")}") : null,
                              style: surfaceFilledButtonStyle(context),
                              icon: const Icon(Icons.call_rounded, size: 18),
                              label: const Text("Call the shop"),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _open(shop.mapUrl),
                              style: surfaceOutlinedButtonStyle(context),
                              icon: const Icon(Icons.map_outlined, size: 18),
                              label: const Text("Open map"),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (whatsappTargetDigits(shop.whatsappNumber) != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                        child: WhatsAppAction(
                          number: shop.whatsappNumber,
                          message: "Hello Mother India Food Shop — I have a question.",
                          label: "Message on WhatsApp",
                          style: surfaceOutlinedButtonStyle(context),
                        ),
                      ),
                    const SizedBox(height: 26),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text("At the counter", style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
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
                          const _Note(
                            icon: Icons.cake_outlined,
                            title: "Festival preorders",
                            body: "Sweets and savouries are made to order during Deepavali, Pongal and family functions.",
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        "Mother India Food Shop · the family counter",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: surfaceMuted(context, alpha: 0.6), fontSize: 11),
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
    final scheme = Theme.of(context).colorScheme;
    final onHero = readableTextOn(scheme.primary, preferred: scheme.onSurface);
    return Stack(
      fit: StackFit.expand,
      children: [
        const CounterImage(path: "/images/shop-counter.jpg", radius: 0, scrim: false),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [const Color(0x66000000), const Color(0x11000000), scheme.primary.withValues(alpha: 0.8)],
              stops: const [0, 0.45, 1],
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
              Text("MOTHER INDIA", style: TextStyle(color: scheme.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 3)),
              const SizedBox(height: 4),
              Text("Come to the counter.", style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: onHero)),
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
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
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
