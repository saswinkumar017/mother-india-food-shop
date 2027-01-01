import "dart:async";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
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

  @override
  void initState() {
    super.initState();
    publicContentRevision.addListener(_onPublicContentChanged);
    unawaited(_refreshShop());
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentChanged);
    super.dispose();
  }

  void _onPublicContentChanged() {
    if (!mounted) return;
    setState(() {
      _shop = contentRepository.shop();
    });
  }

  Future<void> _refreshShop() async {
    final fresh = await contentRepository.shop(refresh: true);
    if (!mounted) return;
    setState(() {
      _shop = Future.value(fresh);
    });
  }

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not open $uri")));
    }
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$label copied.")));
  }

  /// Uses the owner's map link when it is a real web URL, otherwise searches
  /// the published shop address so directions still work when the link is
  /// empty or malformed.
  Uri? _directionsUri(Shop shop, String address) {
    Uri? webUri(String raw) {
      final uri = Uri.tryParse(raw.trim());
      if (uri == null || uri.host.isEmpty) return null;
      if (uri.scheme != "https" && uri.scheme != "http") return null;
      return uri;
    }

    final configured = webUri(shop.mapUrl);
    if (configured != null) return configured;
    if (address.isEmpty) return null;
    return Uri.parse(
        "https://www.google.com/maps/search/?api=1&query=${Uri.encodeQueryComponent("${shop.name}, $address")}");
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Shop>(
      future: _shop,
      builder: (context, snapshot) {
        final shop = snapshot.data ?? Shop.fallback;
        final scheme = Theme.of(context).colorScheme;
        final onHero = readableTextOn(scheme.primary, preferred: scheme.onSurface);
        final phoneDigits = shopPhoneDialDigits(shop.phone);
        final hoursText = shop.hours.trim().isEmpty ? "Daily, 8:00 AM – 9:00 PM" : shop.hours.trim();
        final openStatus = shopOpenStatus(hoursText);
        final rawAddress = shop.address.trim();
        final hasAddress = rawAddress.isNotEmpty && !rawAddress.toLowerCase().contains("to be confirmed");
        final addressText = hasAddress ? rawAddress : "Ask the counter for the exact address.";
        final directions = _directionsUri(shop, hasAddress ? rawAddress : "");
        final upiId = shop.upiId.trim();
        final hasUpi = isValidUpiId(upiId);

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
                  systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
                    statusBarColor: Colors.transparent,
                    systemStatusBarContrastEnforced: false,
                  ),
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
                              label: "Hours",
                              value: hoursText,
                              accent: leaf,
                              badge: openStatus == null ? null : _OpenBadge(status: openStatus),
                            ),
                            const Divider(height: 26),
                            _InfoRow(
                              icon: Icons.place_outlined,
                              label: "Address",
                              value: addressText,
                              accent: scheme.primary,
                              trailing: hasAddress
                                  ? IconButton(
                                      key: const Key("copy-address"),
                                      tooltip: "Copy address",
                                      onPressed: () => _copy(rawAddress, "Address"),
                                      icon: const Icon(Icons.copy_rounded, size: 18),
                                      color: scheme.primary,
                                      visualDensity: VisualDensity.compact,
                                    )
                                  : null,
                            ),
                            const Divider(height: 26),
                            _InfoRow(
                              icon: Icons.call_outlined,
                              label: "Phone",
                              value: phoneDigits == null ? "Not published yet" : shop.phone.trim(),
                              valueColor: phoneDigits == null ? muted : ink,
                              // This info card is cream paper, so the phone icon
                              // uses the dark campaign primary, not the gold accent.
                              accent: scheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (phoneDigits != null || directions != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: Row(
                          children: [
                            if (phoneDigits != null)
                              Expanded(
                                child: FilledButton.icon(
                                  key: const Key("call-shop"),
                                  onPressed: () => _open(Uri.parse("tel:$phoneDigits")),
                                  style: surfaceFilledButtonStyle(context),
                                  icon: const Icon(Icons.call_rounded, size: 18),
                                  label: const Text("Call the shop"),
                                ),
                              ),
                            if (phoneDigits != null && directions != null) const SizedBox(width: 10),
                            if (directions != null)
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key("open-directions"),
                                  onPressed: () => _open(directions),
                                  style: surfaceOutlinedButtonStyle(context),
                                  icon: const Icon(Icons.directions_outlined, size: 18),
                                  label: const Text("Get directions"),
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
                      child: Text(
                        "At the counter",
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          const _Note(
                            icon: Icons.local_fire_department_outlined,
                            title: "Hot batches through the day",
                            body:
                                "Puffs, buns and halwa are refreshed morning and evening. Call ahead for a large order.",
                          ),
                          const SizedBox(height: 10),
                          const _Note(
                            icon: Icons.cake_outlined,
                            title: "Festival preorders",
                            body:
                                "Sweets and savouries are made to order during Deepavali, Pongal and family functions.",
                          ),
                          if (hasUpi) ...[
                            const SizedBox(height: 10),
                            _Note(
                              icon: Icons.qr_code_2_rounded,
                              title: "UPI payment accepted",
                              body: "Pay from any UPI app at the counter: $upiId",
                              action: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  key: const Key("copy-upi"),
                                  onPressed: () => _copy(upiId, "UPI ID"),
                                  icon: const Icon(Icons.copy_rounded, size: 15),
                                  label: const Text("Copy UPI ID"),
                                  style: TextButton.styleFrom(
                                    foregroundColor: scheme.primary,
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          ],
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

class _OpenBadge extends StatelessWidget {
  const _OpenBadge({required this.status});

  final ShopOpenStatus status;

  @override
  Widget build(BuildContext context) {
    final color = status.isOpen ? leaf : brand;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.isOpen ? Icons.check_circle_rounded : Icons.schedule_rounded, size: 13, color: color),
          const SizedBox(width: 4),
          Text(status.label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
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
              Text("MOTHER INDIA",
                  style:
                      TextStyle(color: scheme.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 3)),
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
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.badge,
    this.trailing,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final Widget? badge;
  final Widget? trailing;
  final Color? valueColor;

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
              Text(label, style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600, height: 1.2)),
              if (badge != null) ...[const SizedBox(height: 5), badge!],
              const SizedBox(height: 3),
              Text(value,
                  style: TextStyle(color: valueColor ?? ink, fontSize: 14, height: 1.4, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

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
                if (action != null) ...[const SizedBox(height: 6), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
