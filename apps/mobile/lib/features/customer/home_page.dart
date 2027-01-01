import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/auth_service.dart";
import "../../core/campaign_scope.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/models.dart";
import "../../core/new_year_campaign.dart";
import "../../core/notifications.dart";
import "../../core/preferences.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";
import "../../core/images.dart";
import "campaign_view.dart";
import "midnight_home.dart";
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

  /// Isolated New Year 2027 Midnight Home. Only rendered while the built-in
  /// campaign is live; the default Home below stays untouched otherwise.
  Widget _buildMidnight(BuildContext context, AsyncSnapshot<_HomeData> snapshot) {
    final data = snapshot.data;
    return MidnightHome(
      user: authService.current.value,
      loading: snapshot.connectionState == ConnectionState.waiting && data == null,
      failed: data == null && snapshot.connectionState != ConnectionState.waiting,
      menu: data?.menu,
      prices: data?.prices ?? const {},
      onRefresh: _refresh,
      onOpenMenu: widget.onOpenMenu,
      onOpenBasket: widget.onOpenBasket,
      onOpenVisit: widget.onOpenVisit,
      onOpenNotifications: widget.onOpenNotifications,
    );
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
        if (isNewYearCampaign(campaign)) return _buildMidnight(context, snapshot);
        // The hero is dark, so status icons stay light; once the list scrolls
        // its photography under the status bar, this scrim keeps them legible.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: heroSystemOverlayStyle,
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
                        onOpenNotifications: widget.onOpenNotifications,
                        palette: palette,
                        campaignActive: campaign != null,
                      ),
                    ),
                    if (snapshot.connectionState == ConnectionState.waiting && data == null)
                      SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: CircularProgressIndicator(color: surfaceAccent(context))))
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
                      if (data.bannerOffer != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                            child: _OfferBanner(offer: data.bannerOffer, onTap: widget.onOpenOffers),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                          child: Row(
                            children: [
                              _QuickAction(icon: Icons.grid_view_rounded, label: "Menu", onTap: widget.onOpenMenu),
                              const SizedBox(width: 10),
                              _QuickAction(
                                  icon: Icons.shopping_basket_rounded, label: "Basket", onTap: widget.onOpenBasket),
                              const SizedBox(width: 10),
                              _QuickAction(
                                  icon: Icons.store_mall_directory_rounded, label: "Visit", onTap: widget.onOpenVisit),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(child: _Picks(data: data, onOpenMenu: widget.onOpenMenu)),
                      SliverToBoxAdapter(child: _Counter(menu: data.menu, onOpenMenu: widget.onOpenMenu)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(20, 20, 20, floatingNavClearance(context) + 4),
                          child: Row(
                            children: [
                              Icon(Icons.schedule_rounded, size: 16, color: surfaceMuted(context)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(data.shop.hours,
                                      style: TextStyle(color: surfaceMuted(context), fontSize: 12.5))),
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
                                Text("The counter is out of reach right now.",
                                    style: TextStyle(color: surfaceMuted(context))),
                                const SizedBox(height: 16),
                                OutlinedButton(
                                    onPressed: _refresh,
                                    style: surfaceOutlinedButtonStyle(context),
                                    child: const Text("Try again")),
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
    required this.onOpenNotifications,
    required this.palette,
    required this.campaignActive,
  });

  final AuthUser? user;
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
    final colors =
        campaignActive ? [palette.primary, Color.lerp(palette.primary, palette.accent, 0.55)!] : const [maroon, brand];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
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
                          "Mother India",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: displayFamily,
                            color: onHero,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          "Food Shop",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: brandAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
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
              const SizedBox(height: 28),
              Text(
                "$greeting,",
                style: TextStyle(color: onHero.withValues(alpha: 0.82), fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                style: Theme.of(context).textTheme.displayMedium?.copyWith(color: onHero, fontSize: 36, height: 1.04),
              ),
              const SizedBox(height: 10),
              Text(
                "The counter is warm, the sweets are fresh. What are we carrying home today?",
                style: TextStyle(color: onHero.withValues(alpha: 0.84), fontSize: 14, height: 1.45),
              ),
            ],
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
    final current = offer;
    if (current == null) return const SizedBox.shrink();
    // The offer ribbon is the campaign accent card; Default reproduces the
    // marigold/maroon strip, a festival wears its own accent.
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final onAccent = readableTextOn(palette.accent, preferred: maroon);
    final light = Color.lerp(palette.accent, paper, 0.24)!;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [palette.accent, light]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration:
                      BoxDecoration(color: onAccent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.local_offer_rounded, color: onAccent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: onAccent, fontSize: 16, fontWeight: FontWeight.w700, height: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        current.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: onAccent.withValues(alpha: 0.80), fontSize: 12.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      current.valueLabel,
                      style: TextStyle(color: onAccent, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Icon(Icons.chevron_right_rounded, color: onAccent, size: 20),
                  ],
                ),
              ],
            ),
          ),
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
    final primary = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: line),
          boxShadow: [
            BoxShadow(
              color: ink.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: primary, size: 21),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink),
                    ),
                  ),
                ],
              ),
            ),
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
    final products = (data.menu.products.where((product) => product.isFeatured).toList()..addAll(data.menu.products))
        .take(8)
        .toList();
    if (products.isEmpty) return const SizedBox.shrink();
    final accent = surfaceAccent(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
          child: Row(
            children: [
              Text("Today's picks",
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
              const Spacer(),
              TextButton(onPressed: onOpenMenu, style: surfaceTextButtonStyle(context), child: const Text("See all")),
            ],
          ),
        ),
        SizedBox(
          height: 218,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final product = products[index];
              final price = data.prices[product.id] ?? product.pricePaise;
              return SizedBox(
                width: 168,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: onOpenMenu,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 146,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: ink.withValues(alpha: 0.06),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CounterImage(path: product.imageUrl, radius: 18),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          product.label(tamilEnabled.value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: ink),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          formatPaise(price),
                          style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                      ],
                    ),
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
    if (menu.categories.isEmpty) return const SizedBox.shrink();
    final primary = Theme.of(context).colorScheme.primary;
    final accent = Theme.of(context).colorScheme.secondary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
          child: Text("The counter",
              style:
                  Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: line),
              boxShadow: [
                BoxShadow(
                  color: ink.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  for (final (i, category) in menu.categories.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 66),
                    InkWell(
                      onTap: onOpenMenu,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.bakery_dining_rounded, color: primary, size: 19),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    category.name,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: ink),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    () {
                                      final count = menu.inCategory(category.id).length;
                                      return "$count ${count == 1 ? "item" : "items"}";
                                    }(),
                                    style: const TextStyle(color: muted, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: muted, size: 21),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
