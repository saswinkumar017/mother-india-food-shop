import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/content_repository.dart";
import "../../core/models.dart";
import "../../core/preferences.dart";
import "../../core/theme.dart";
import "../../core/images.dart";

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onOpenMenu,
    required this.onOpenCard,
    required this.onOpenOrders,
    required this.onOpenBasket,
    required this.onOpenVisit,
    required this.onOpenOffers,
    this.active = true,
  });

  final VoidCallback onOpenMenu;
  final VoidCallback onOpenCard;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenBasket;
  final VoidCallback onOpenVisit;
  final VoidCallback onOpenOffers;

  /// The tab bar keeps Home mounted; refreshing the account when the customer
  /// returns keeps the balance honest after a counter charge.
  final bool active;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomeData {
  const _HomeData({required this.menu, required this.prices, required this.offers, required this.shop, required this.user});

  final MenuContent menu;
  final Map<String, int> prices;
  final List<Offer> offers;
  final Shop shop;
  final Map<String, dynamic>? user;

  Offer? get bannerOffer => offers.isEmpty ? null : offers.first;
}

class _HomePageState extends State<HomePage> {
  late Future<_HomeData> _data = _load();

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      // Only the account is re-read on tab return; the catalogue is already in
      // memory and does not change between tabs.
      setState(() => _data = _load(accountOnly: true));
    }
  }

  Future<_HomeData> _load({bool refresh = false, bool accountOnly = false}) async {
    final contentRefresh = refresh && !accountOnly;
    final results = await Future.wait<Object?>([
      contentRepository.menu(refresh: contentRefresh),
      contentRepository.prices(refresh: contentRefresh, uid: authService.current.value?.uid ?? ""),
      contentRepository.offers(
        refresh: contentRefresh,
        includeMember: authService.current.value != null,
        uid: authService.current.value?.uid ?? "",
      ),
      contentRepository.shop(refresh: contentRefresh),
      contentRepository.user(authService.current.value?.uid ?? "", refresh: refresh || accountOnly),
    ]);
    return _HomeData(
      menu: results[0] as MenuContent,
      prices: results[1] as Map<String, int>,
      offers: results[2] as List<Offer>,
      shop: results[3] as Shop,
      user: results[4] as Map<String, dynamic>?,
    );
  }

  Future<void> _refresh() async {
    setState(() => _data = _load(refresh: true));
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeData>(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return RefreshIndicator(
          color: brand,
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _Hero(user: authService.current.value, data: data, onOpenCard: widget.onOpenCard, onOpenMenu: widget.onOpenMenu)),
              if (snapshot.connectionState == ConnectionState.waiting && data == null)
                const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator(color: brand)))
              else if (data != null) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: _OfferBanner(offer: data.bannerOffer, onTap: widget.onOpenOffers),
                  ),
                ),
                const SliverToBoxAdapter(child: _BatchClock()),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Row(
                      children: [
                        _QuickAction(icon: Icons.grid_view_rounded, label: "Menu", onTap: widget.onOpenMenu),
                        _QuickAction(icon: Icons.shopping_basket_rounded, label: "Basket", onTap: widget.onOpenBasket),
                        _QuickAction(icon: Icons.credit_card_rounded, label: "Card", onTap: widget.onOpenCard),
                        _QuickAction(icon: Icons.store_mall_directory_rounded, label: "Visit", onTap: widget.onOpenVisit),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _Picks(data: data, onOpenMenu: widget.onOpenMenu)),
                SliverToBoxAdapter(child: _Counter(menu: data.menu, onOpenMenu: widget.onOpenMenu)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                    child: Row(
                      children: [
                        const Icon(Icons.schedule_rounded, size: 16, color: muted),
                        const SizedBox(width: 8),
                        Expanded(child: Text(data.shop.hours, style: const TextStyle(color: muted, fontSize: 12))),
                      ],
                    ),
                  ),
                ),
              ] else
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.wifi_off_rounded, size: 40, color: muted),
                          const SizedBox(height: 12),
                          const Text("The counter is out of reach right now.", style: TextStyle(color: muted)),
                          const SizedBox(height: 16),
                          OutlinedButton(onPressed: _refresh, child: const Text("Try again")),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.user, required this.data, required this.onOpenCard, required this.onOpenMenu});

  final AuthUser? user;
  final _HomeData? data;
  final VoidCallback onOpenCard;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening";
    final name = user?.name.split(" ").first ?? "friend";
    final balance = data?.user?["balancePaise"] as int?;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [maroon, brand], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: cream, shape: BoxShape.circle),
                    child: Image.asset("assets/logo.png", fit: BoxFit.contain),
                  ),
                  const SizedBox(width: 10),
                  const Text("MOTHER INDIA", style: TextStyle(color: marigold, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 3)),
                  const Spacer(),
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: marigold,
                    child: Text(
                      initialsOf(user?.name ?? "MI"),
                      style: const TextStyle(color: maroon, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Text("$greeting,", style: const TextStyle(color: Color(0xFFEBD9C6), fontSize: 14)),
              const SizedBox(height: 2),
              Text(name, style: Theme.of(context).textTheme.displayMedium?.copyWith(color: cream)),
              const SizedBox(height: 8),
              const Text(
                "The counter is warm, the sweets are fresh. What are we carrying home today?",
                style: TextStyle(color: Color(0xFFE0C9B6), fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _Pill(
                    icon: Icons.account_balance_wallet_outlined,
                    label: balance == null ? "Privilege card" : formatPaise(balance),
                    caption: balance == null ? "Open" : "Balance",
                    onTap: onOpenCard,
                  ),
                  const SizedBox(width: 10),
                  _Pill(
                    icon: Icons.local_fire_department_outlined,
                    label: data == null ? "—" : "${data!.menu.products.length}",
                    caption: "On the counter",
                    onTap: onOpenMenu,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.caption, this.onTap});

  final IconData icon;
  final String label;
  final String caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: onTap != null,
        label: "$caption: $label",
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Row(
            children: [
              Icon(icon, color: marigold, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: cream, fontSize: 14, fontWeight: FontWeight.w600)),
                    Text(caption, style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 10)),
                  ],
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

class _OfferBanner extends StatelessWidget {
  const _OfferBanner({required this.offer, required this.onTap});

  final Offer? offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (offer == null) return const SizedBox.shrink();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [marigold, Color(0xFFF0C15A)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: maroon.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.local_offer_rounded, color: maroon),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(offer!.valueLabel.toUpperCase(), style: const TextStyle(color: maroon, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                  const SizedBox(height: 3),
                  Text(offer!.title, style: const TextStyle(color: maroon, fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(offer!.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: maroon.withValues(alpha: 0.75), fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: maroon),
          ],
        ),
      ),
    );
  }
}

/// A small, tappable "fresh through the day" dial. Mirrors the web hero's
/// batch clock so the two surfaces tell the same story in their own idiom.
class _BatchClock extends StatefulWidget {
  const _BatchClock();

  @override
  State<_BatchClock> createState() => _BatchClockState();
}

class _BatchClockState extends State<_BatchClock> {
  static const _batches = [
    ("6 AM", "Halwa on the stove", "The first pot is stirred before the shutters open."),
    ("9 AM", "First bread batch", "Sweet bread and buns come out warm."),
    ("4 PM", "Murukku & mixture", "Crisp batches are packed for the evening rush."),
    ("7 PM", "Festive sweets", "Laddu and mysore pak are finished by hand."),
  ];
  static const _batchMinutes = [6 * 60, 9 * 60, 16 * 60, 19 * 60];

  /// Highlights the batch the shop is actually on, not a fixed 6 AM.
  static int _currentBatch() {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    var index = 0;
    for (var i = 0; i < _batchMinutes.length; i++) {
      if (minutes >= _batchMinutes[i]) index = i;
    }
    return index;
  }

  int _active = _currentBatch();

  @override
  Widget build(BuildContext context) {
    final batch = _batches[_active];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: maroon,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [BoxShadow(color: maroon.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule_rounded, color: marigold, size: 16),
                const SizedBox(width: 8),
                const Text(
                  "FRESH THROUGH THE DAY",
                  style: TextStyle(color: marigold, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(batch.$2, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: cream, fontSize: 17)),
            const SizedBox(height: 4),
            Text(
              batch.$3,
              style: TextStyle(color: cream.withValues(alpha: 0.68), fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 0; i < _batches.length; i++) ...[
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _active == i,
                      label: "${_batches[i].$1}, ${_batches[i].$2}",
                      child: GestureDetector(
                        onTap: () => setState(() => _active = i),
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _active == i ? marigold : Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _active == i ? marigold : Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Text(
                            _batches[i].$1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _active == i ? maroon : cream.withValues(alpha: 0.78),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (i < _batches.length - 1) const SizedBox(width: 7),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: paper,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: line),
                ),
                child: Icon(icon, color: brand, size: 24),
              ),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Picks extends StatelessWidget {
  const _Picks({required this.data, required this.onOpenMenu});

  final _HomeData data;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final products = (data.menu.products.where((product) => product.isFeatured).toList()..addAll(data.menu.products)).take(8).toList();
    if (products.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
          child: Row(
            children: [
              Text("Today's picks", style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              TextButton(onPressed: onOpenMenu, child: const Text("See all")),
            ],
          ),
        ),
        SizedBox(
          height: 208,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final product = products[index];
              final price = data.prices[product.id] ?? product.pricePaise;
              return SizedBox(
                width: 156,
                child: GestureDetector(
                  onTap: onOpenMenu,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 132, child: CounterImage(path: product.imageUrl, radius: 18)),
                      const SizedBox(height: 8),
                      Text(
                        product.label(tamilEnabled.value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(formatPaise(price), style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 13)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.menu, required this.onOpenMenu});

  final MenuContent menu;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
          child: Text("The counter", style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final category in menu.categories)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Material(
              color: paper,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onOpenMenu,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: marigold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.bakery_dining_rounded, color: brand, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(category.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                            Text("${menu.inCategory(category.id).length} items", style: const TextStyle(color: muted, fontSize: 11)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
