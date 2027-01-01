import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/auth_service.dart";
import "../../core/campaign_scope.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/models.dart";
import "../../core/notifications.dart";
import "../../core/preferences.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";
import "../../core/images.dart";
import "campaign_view.dart";
import "notifications_page.dart";

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onOpenMenu,
    required this.onOpenOrders,
    required this.onOpenBasket,
    required this.onOpenVisit,
    required this.onOpenOffers,
    required this.onOpenNotifications,
    this.active = true,
  });

  final VoidCallback onOpenMenu;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenBasket;
  final VoidCallback onOpenVisit;
  final VoidCallback onOpenOffers;
  final VoidCallback onOpenNotifications;

  /// Revalidates the menu cards, offers and prices when Home becomes visible
  /// again, since the tab bar keeps the page mounted.
  final bool active;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomeData {
  const _HomeData({required this.menu, required this.prices, required this.offers, required this.shop});

  final MenuContent menu;
  final Map<String, int> prices;
  final List<Offer> offers;
  final Shop shop;

  Offer? get bannerOffer => offers.isEmpty ? null : offers.first;
}

class _HomePageState extends State<HomePage> {
  late Future<_HomeData> _data = _load();

  @override
  void initState() {
    super.initState();
    publicContentRevision.addListener(_onPublicContentChanged);
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      setState(() {
        _data = _load(refresh: true);
      });
    }
  }

  void _onPublicContentChanged() {
    if (!mounted) return;
    // The repository has already refreshed campaign and prices; reload from
    // its fresh in-memory values so campaign prices update in place.
    setState(() {
      _data = _load();
    });
  }

  Future<_HomeData> _load({bool refresh = false}) async {
    final results = await Future.wait<Object?>([
      contentRepository.menu(refresh: refresh),
      contentRepository.prices(refresh: refresh),
      contentRepository.offers(refresh: refresh),
      contentRepository.shop(refresh: refresh),
    ]);
    return _HomeData(
      menu: results[0] as MenuContent,
      prices: results[1] as Map<String, int>,
      offers: results[2] as List<Offer>,
      shop: results[3] as Shop,
    );
  }

  Future<void> _refresh() async {
    final scope = CampaignScope.maybeOf(context);
    setState(() {
      _data = _load(refresh: true);
    });
    await Future.wait([
      _data,
      if (scope != null) scope.refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final scope = CampaignScope.maybeOf(context);
    final campaign = scope?.campaign;
    final palette = scope?.palette ?? CampaignPalette.base;
    return FutureBuilder<_HomeData>(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        // The hero is dark, so status icons stay light; once the list scrolls
        // its photography under the status bar, this scrim keeps them legible.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Stack(
            children: [
              RefreshIndicator(
                color: surfaceAccent(context),
                onRefresh: _refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _Hero(
                        user: authService.current.value,
                        data: data,
                        onOpenMenu: widget.onOpenMenu,
                        onOpenNotifications: widget.onOpenNotifications,
                        palette: palette,
                        campaignActive: campaign != null,
                      ),
                    ),
                    if (snapshot.connectionState == ConnectionState.waiting && data == null)
                      SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator(color: surfaceAccent(context))))
                    else if (data != null) ...[
                      if (campaign != null)
                        SliverToBoxAdapter(
                          child: CampaignHomeContent(
                            campaign: campaign,
                            palette: palette,
                            menu: data.menu,
                            prices: data.prices,
                            offers: data.offers,
                            onOpenMenu: widget.onOpenMenu,
                            onOpenOffers: widget.onOpenOffers,
                            onOpenVisit: widget.onOpenVisit,
                          ),
                        ),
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
                              _QuickAction(icon: Icons.store_mall_directory_rounded, label: "Visit", onTap: widget.onOpenVisit),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(child: _Picks(data: data, onOpenMenu: widget.onOpenMenu)),
                      SliverToBoxAdapter(child: _Counter(menu: data.menu, onOpenMenu: widget.onOpenMenu)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(20, 22, 20, floatingNavClearance(context)),
                          child: Row(
                            children: [
                              Icon(Icons.schedule_rounded, size: 16, color: surfaceMuted(context)),
                              const SizedBox(width: 8),
                              Expanded(child: Text(data.shop.hours, style: TextStyle(color: surfaceMuted(context), fontSize: 12))),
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
                                Icon(Icons.wifi_off_rounded, size: 40, color: surfaceMuted(context)),
                                const SizedBox(height: 12),
                                Text("The counter is out of reach right now.", style: TextStyle(color: surfaceMuted(context))),
                                const SizedBox(height: 16),
                                OutlinedButton(onPressed: _refresh, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Container(
                    height: MediaQuery.paddingOf(context).top + 10,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black.withValues(alpha: 0.38), Colors.black.withValues(alpha: 0)],
                      ),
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
  const _Hero({
    required this.user,
    required this.data,
    required this.onOpenMenu,
    required this.onOpenNotifications,
    required this.palette,
    required this.campaignActive,
  });

  final AuthUser? user;
  final _HomeData? data;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenNotifications;
  final CampaignPalette palette;
  final bool campaignActive;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour >= 5 && hour < 12
        ? "Good morning"
        : hour >= 12 && hour < 17
            ? "Good afternoon"
            : "Good evening";
    final name = user?.name.split(" ").first ?? "friend";
    final onHero = campaignActive ? readableTextOn(palette.primary, preferred: paper) : cream;
    final brandAccent = campaignActive ? readableTextOn(palette.primary, preferred: palette.accent) : marigold;
    final colors = campaignActive ? [palette.primary, Color.lerp(palette.primary, palette.accent, 0.55)!] : const [maroon, brand];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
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
                  BrandMark(
                    size: 38,
                    backgroundColor: paper,
                    ringColor: onHero.withValues(alpha: 0.24),
                    shadows: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "MOTHER INDIA",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: onHero,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "FOOD SHOP",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: brandAccent,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.2,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  NotificationBell(
                    controller: notificationsController,
                    onTap: onOpenNotifications,
                    color: onHero,
                  ),
                  const SizedBox(width: 4),
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: campaignActive ? palette.accent : marigold,
                    child: Text(
                      initialsOf(user?.name ?? "MI"),
                      style: TextStyle(
                        color: readableTextOn(campaignActive ? palette.accent : marigold, preferred: maroon),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Text("$greeting,", style: TextStyle(color: onHero.withValues(alpha: 0.80), fontSize: 14)),
              const SizedBox(height: 2),
              Text(name, style: Theme.of(context).textTheme.displayMedium?.copyWith(color: onHero)),
              const SizedBox(height: 8),
              Text(
                "The counter is warm, the sweets are fresh. What are we carrying home today?",
                style: TextStyle(color: onHero.withValues(alpha: 0.82), fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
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
                Icon(icon, color: Theme.of(context).colorScheme.secondary, size: 18),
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
    // The offer ribbon is the campaign accent card; Default reproduces the
    // marigold/maroon strip, a festival wears its own accent.
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final onAccent = readableTextOn(palette.accent, preferred: maroon);
    final light = Color.lerp(palette.accent, paper, 0.22)!;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [palette.accent, light]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: onAccent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.local_offer_rounded, color: onAccent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(offer!.valueLabel.toUpperCase(), style: TextStyle(color: onAccent, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
                  const SizedBox(height: 3),
                  Text(offer!.title, style: TextStyle(color: onAccent, fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(offer!.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: onAccent.withValues(alpha: 0.75), fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_rounded, color: onAccent),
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
    final scheme = Theme.of(context).colorScheme;
    // The batch card is a deep campaign panel with accent highlights: maroon
    // and marigold for Default, evergreen and gold for Christmas.
    final card = scheme.primary;
    final accent = scheme.secondary;
    final onCard = readableTextOn(card, preferred: cream);
    final onAccent = readableTextOn(accent, preferred: card);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [BoxShadow(color: card.withValues(alpha: 0.28), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule_rounded, color: accent, size: 16),
                const SizedBox(width: 8),
                Text(
                  "FRESH THROUGH THE DAY",
                  style: TextStyle(color: accent, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(batch.$2, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: onCard, fontSize: 17)),
            const SizedBox(height: 4),
            Text(
              batch.$3,
              style: TextStyle(color: onCard.withValues(alpha: 0.7), fontSize: 12, height: 1.4),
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
                            color: _active == i ? accent : Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _active == i ? accent : Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Text(
                            _batches[i].$1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _active == i ? onAccent : onCard.withValues(alpha: 0.78),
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
                // The tile itself is cream paper, so the icon uses the campaign
                // primary (maroon / evergreen), not the on-surface accent.
                child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 24),
              ),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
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
              Text("Today's picks", style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
              const Spacer(),
              TextButton(onPressed: onOpenMenu, style: surfaceTextButtonStyle(context), child: const Text("See all")),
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
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text(formatPaise(price), style: TextStyle(color: surfaceAccent(context), fontWeight: FontWeight.w700, fontSize: 13)),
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
          child: Text("The counter", style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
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
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.bakery_dining_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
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
