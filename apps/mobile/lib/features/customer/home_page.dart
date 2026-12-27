import "dart:math" as math;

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
  const _HomeData(
      {required this.menu,
      required this.prices,
      required this.offers,
      required this.shop});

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

  /// New Year Midnight Home follows the reference composition exactly:
  /// greeting hero, overlapping batch card, illustrated shortcuts, then the
  /// three-column picks grid. Other campaign/home layouts stay untouched.
  Widget _buildMidnight(
      BuildContext context, AsyncSnapshot<_HomeData> snapshot) {
    final data = snapshot.data;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 460.0);
        final u = width / 390.0;
        Widget centered(Widget child) => Center(
              child: SizedBox(width: 390 * u, child: child),
            );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: RefreshIndicator(
            color: newYearGold,
            backgroundColor: newYearCard,
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: centered(
                    MidnightGreeting(
                      u: u,
                      user: authService.current.value,
                      onOpenNotifications: widget.onOpenNotifications,
                    ),
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.waiting &&
                    data == null)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                        child: CircularProgressIndicator(color: newYearGold)),
                  )
                else if (data != null) ...[
                  SliverToBoxAdapter(
                    child: centered(
                      Transform.translate(
                        offset: Offset(0, -10 * u),
                        child: MidnightBatch(u: u),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: centered(
                      MidnightQuickActions(
                        u: u,
                        onOpenMenu: widget.onOpenMenu,
                        onOpenBasket: widget.onOpenBasket,
                        onOpenVisit: widget.onOpenVisit,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: centered(
                      MidnightPicks(
                        u: u,
                        menu: data.menu,
                        prices: data.prices,
                        onOpenMenu: widget.onOpenMenu,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                        height: floatingNavClearance(context, gap: 18 * u)),
                  ),
                ] else
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(28 * u),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.wifi_off_rounded,
                                size: 40 * u, color: newYearMuted),
                            SizedBox(height: 12 * u),
                            Text("The counter is out of reach right now.",
                                style: const TextStyle(color: newYearMuted)),
                            SizedBox(height: 16 * u),
                            OutlinedButton(
                              onPressed: _refresh,
                              style: surfaceOutlinedButtonStyle(context),
                              child: const Text("Try again"),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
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
        if (context.shop.midnight) return _buildMidnight(context, snapshot);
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
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        data == null)
                      SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                              child: CircularProgressIndicator(
                                  color: surfaceAccent(context))))
                    else if (data != null) ...[
                      if (campaign != null && !context.shop.midnight)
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
                          child: _OfferBanner(
                              offer: data.bannerOffer,
                              onTap: widget.onOpenOffers),
                        ),
                      ),
                      const SliverToBoxAdapter(child: _BatchClock()),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: Row(
                            children: [
                              _QuickAction(
                                  icon: Icons.grid_view_rounded,
                                  label: "Menu",
                                  onTap: widget.onOpenMenu),
                              _QuickAction(
                                  icon: Icons.shopping_basket_rounded,
                                  label: "Basket",
                                  onTap: widget.onOpenBasket),
                              _QuickAction(
                                  icon: Icons.store_mall_directory_rounded,
                                  label: "Visit",
                                  onTap: widget.onOpenVisit),
                            ],
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                          child: _Picks(
                              data: data, onOpenMenu: widget.onOpenMenu)),
                      SliverToBoxAdapter(
                          child: _Counter(
                              menu: data.menu, onOpenMenu: widget.onOpenMenu)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                              20, 22, 20, floatingNavClearance(context)),
                          child: Row(
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 16, color: surfaceMuted(context)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(data.shop.hours,
                                      style: TextStyle(
                                          color: surfaceMuted(context),
                                          fontSize: 12))),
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
                                Icon(Icons.wifi_off_rounded,
                                    size: 40, color: surfaceMuted(context)),
                                const SizedBox(height: 12),
                                Text("The counter is out of reach right now.",
                                    style: TextStyle(
                                        color: surfaceMuted(context))),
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
                        colors: [
                          Colors.black.withValues(alpha: 0.38),
                          Colors.black.withValues(alpha: 0)
                        ],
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
    final c = context.shop;
    if (c.midnight) {
      return _MidnightHero(
        user: user,
        data: data,
        onOpenMenu: onOpenMenu,
        onOpenNotifications: onOpenNotifications,
      );
    }
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? "Good morning"
        : hour < 17
            ? "Good afternoon"
            : "Good evening";
    final name = user?.name.split(" ").first ?? "friend";
    final onHero = campaignActive
        ? readableTextOn(palette.primary, preferred: paper)
        : cream;
    final brandAccent = campaignActive
        ? readableTextOn(palette.primary, preferred: palette.accent)
        : marigold;
    final colors = campaignActive
        ? [palette.primary, Color.lerp(palette.primary, palette.accent, 0.55)!]
        : const [maroon, brand];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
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
                        color: readableTextOn(
                            campaignActive ? palette.accent : marigold,
                            preferred: maroon),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Text("$greeting,",
                  style: TextStyle(
                      color: onHero.withValues(alpha: 0.80), fontSize: 14)),
              const SizedBox(height: 2),
              Text(name,
                  style: Theme.of(context)
                      .textTheme
                      .displayMedium
                      ?.copyWith(color: onHero)),
              const SizedBox(height: 8),
              Text(
                "The counter is warm, the sweets are fresh. What are we carrying home today?",
                style: TextStyle(
                    color: onHero.withValues(alpha: 0.82),
                    fontSize: 13,
                    height: 1.45),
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
  const _Pill(
      {required this.icon,
      required this.label,
      required this.caption,
      this.onTap});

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
                Icon(icon,
                    color: Theme.of(context).colorScheme.secondary, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: cream,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                      Text(caption,
                          style: const TextStyle(
                              color: Color(0xFFD8BFA9), fontSize: 10)),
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
    final c = context.shop;
    if (offer == null) return const SizedBox.shrink();
    // The offer ribbon is the campaign accent card; Default reproduces the
    // marigold/maroon strip, a festival wears its own accent.
    final palette =
        CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final onAccent =
        c.midnight ? c.deep : readableTextOn(palette.accent, preferred: maroon);
    final colors = c.midnight
        ? const [newYearGoldBright, newYearGold, newYearGoldDeep]
        : [palette.accent, Color.lerp(palette.accent, paper, 0.22)!];
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  color: onAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.local_offer_rounded, color: onAccent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(offer!.valueLabel.toUpperCase(),
                      style: TextStyle(
                          color: onAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4)),
                  const SizedBox(height: 3),
                  Text(offer!.title,
                      style: TextStyle(
                          color: onAccent,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(offer!.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: onAccent.withValues(alpha: 0.75),
                          fontSize: 12)),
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
    (
      "6 AM",
      "Halwa on the stove",
      "The first pot is stirred before the shutters open."
    ),
    ("9 AM", "First bread batch", "Sweet bread and buns come out warm."),
    (
      "4 PM",
      "Murukku & mixture",
      "Crisp batches are packed for the evening rush."
    ),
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
    final c = context.shop;
    final batch = _batches[_active];
    final scheme = Theme.of(context).colorScheme;
    // The batch card is a deep campaign panel with accent highlights: maroon
    // and marigold for Default, evergreen and gold for Christmas.
    final midnight = c.midnight;
    final card = midnight ? c.wine : scheme.primary;
    final accent = midnight ? c.gold : scheme.secondary;
    final onCard = midnight ? c.ink : readableTextOn(card, preferred: cream);
    final onAccent =
        midnight ? c.deep : readableTextOn(accent, preferred: card);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: midnight ? null : card,
          gradient: midnight
              ? LinearGradient(
                  colors: [c.wine, c.deep],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          border: midnight
              ? Border.all(color: c.gold.withValues(alpha: 0.28))
              : null,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: (midnight ? Colors.black : card)
                  .withValues(alpha: midnight ? 0.32 : 0.28),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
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
                  style: TextStyle(
                      color: accent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              batch.$2,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: onCard,
                    fontSize: midnight ? 19 : 17,
                    fontFamily: midnight ? displayFamily : null,
                    fontWeight: midnight ? FontWeight.w700 : null,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              batch.$3,
              style: TextStyle(
                  color: onCard.withValues(alpha: 0.7),
                  fontSize: 12,
                  height: 1.4),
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
                            color: _active == i
                                ? (midnight ? null : accent)
                                : Colors.white.withValues(alpha: 0.08),
                            gradient: midnight && _active == i
                                ? newYearGoldGradient
                                : null,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _active == i
                                  ? accent
                                  : (midnight
                                      ? c.gold.withValues(alpha: 0.24)
                                      : Colors.white.withValues(alpha: 0.16)),
                            ),
                          ),
                          child: Text(
                            _batches[i].$1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _active == i
                                  ? onAccent
                                  : onCard.withValues(alpha: 0.78),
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
  const _QuickAction(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final midnight = c.midnight;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: midnight ? c.raised : c.card,
                  shape: midnight ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: midnight ? null : BorderRadius.circular(17),
                  border: Border.all(
                    color: midnight ? c.gold.withValues(alpha: 0.36) : c.line,
                  ),
                  boxShadow: midnight
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ]
                      : null,
                ),
                // Light mode keeps cream paper tiles with the campaign primary.
                // Midnight frames the counter shortcuts as gold-rimmed charms.
                child: Icon(
                  icon,
                  color:
                      midnight ? c.gold : Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: midnight
                      ? c.ink
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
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
    final c = context.shop;
    final midnight = c.midnight;
    final products =
        (data.menu.products.where((product) => product.isFeatured).toList()
              ..addAll(data.menu.products))
            .take(8)
            .toList();
    if (products.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: midnight
                    ? Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: "Today's "),
                            TextSpan(
                              text: "picks",
                              style: TextStyle(
                                  color: c.gold, fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontFamily: displayFamily,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                              height: 1.1,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : Text("Today's picks",
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface)),
              ),
              if (midnight)
                Container(
                  margin: const EdgeInsets.only(right: 2),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.raised,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.gold.withValues(alpha: 0.22)),
                  ),
                  child: Text(
                    "${data.menu.products.length} on the counter",
                    style: TextStyle(
                        color: c.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              TextButton(
                onPressed: onOpenMenu,
                style: midnight
                    ? TextButton.styleFrom(
                        foregroundColor: c.gold,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 44),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      )
                    : surfaceTextButtonStyle(context),
                child: const Text("See all"),
              ),
            ],
          ),
        ),
        SizedBox(
          height: midnight ? 202 : 208,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final product = products[index];
              final price = data.prices[product.id] ?? product.pricePaise;
              final label = product.label(tamilEnabled.value);
              if (!midnight) {
                return SizedBox(
                  width: 156,
                  child: GestureDetector(
                    onTap: onOpenMenu,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                            height: 132,
                            child: CounterImage(
                                path: product.imageUrl, radius: 18)),
                        const SizedBox(height: 8),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurface),
                        ),
                        const SizedBox(height: 2),
                        Text(formatPaise(price),
                            style: TextStyle(
                                color: surfaceAccent(context),
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                      ],
                    ),
                  ),
                );
              }
              return SizedBox(
                width: 156,
                child: Semantics(
                  button: true,
                  label: "$label, ${formatPaise(price)}. Open the menu.",
                  child: GestureDetector(
                    onTap: onOpenMenu,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(18),
                        border:
                            Border.all(color: c.gold.withValues(alpha: 0.18)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 14,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 124,
                            width: double.infinity,
                            child: CounterImage(
                                path: product.imageUrl,
                                radius: 0,
                                scrim: false),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(11, 9, 9, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: c.ink),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        formatPaise(price),
                                        style: TextStyle(
                                            color: c.gold,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5),
                                      ),
                                    ),
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: newYearGoldGradient,
                                      ),
                                      child: Icon(Icons.add_rounded,
                                          size: 18, color: c.deep),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
    final c = context.shop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
          child: Text("The counter",
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
        ),
        for (final category in menu.categories)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Material(
              color: c.card,
              shape: c.midnight
                  ? RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: c.gold.withValues(alpha: 0.16)),
                    )
                  : null,
              borderRadius: c.midnight ? null : BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onOpenMenu,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .secondary
                                .withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.bakery_dining_rounded,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            Text("${menu.inCategory(category.id).length} items",
                                style: TextStyle(color: c.muted, fontSize: 11)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.muted),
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

class _MidnightHero extends StatelessWidget {
  const _MidnightHero({
    required this.user,
    required this.data,
    required this.onOpenMenu,
    required this.onOpenNotifications,
  });

  final AuthUser? user;
  final _HomeData? data;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final rawName = user?.name.trim() ?? "";
    final firstName =
        rawName.isEmpty ? "Friend" : rawName.split(RegExp(r"\s+")).first;
    final count = data?.menu.products.length;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomCenter,
                  colors: [c.wine, c.deep, c.wineDeep],
                  stops: const [0, 0.5, 1],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
                child: CustomPaint(painter: _NewYearFireworksPainter())),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      BrandMark(
                        size: 40,
                        backgroundColor: c.deep,
                        ringColor: c.gold.withValues(alpha: 0.55),
                        ringWidth: 1.4,
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      const SizedBox(width: 11),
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
                                color: c.ink,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "FOOD SHOP",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.gold,
                                fontSize: 9.5,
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
                        color: c.ink,
                      ),
                      const SizedBox(width: 2),
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: newYearGoldGradient,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          initialsOf(user?.name ?? "MI"),
                          style: TextStyle(
                            color: c.deep,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: "Happy "),
                        TextSpan(
                          text: "New",
                          style: TextStyle(
                              color: c.gold, fontStyle: FontStyle.italic),
                        ),
                        const TextSpan(text: " Year"),
                      ],
                    ),
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontFamily: displayFamily,
                          color: c.ink,
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          height: 1.04,
                          letterSpacing: -0.3,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) =>
                            newYearGoldGradient.createShader(bounds),
                        blendMode: BlendMode.srcIn,
                        child: const Text(
                          "2027",
                          style: TextStyle(
                            fontFamily: displayFamily,
                            fontSize: 68,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 0.98,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                                height: 1,
                                width: 34,
                                color: c.gold.withValues(alpha: 0.58)),
                            const SizedBox(height: 7),
                            Text(
                              "MIDNIGHT\nAT THE COUNTER",
                              style: TextStyle(
                                color: c.gold,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.7,
                                height: 1.55,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Container(
                                height: 1,
                                width: 34,
                                color: c.gold.withValues(alpha: 0.58)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text.rich(
                    TextSpan(
                      style:
                          TextStyle(color: c.muted, fontSize: 13, height: 1.55),
                      children: [
                        TextSpan(
                          text: "$firstName, ",
                          style: TextStyle(
                              color: c.ink, fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(
                          text:
                              "wishing you and your family good health and many sweet moments.",
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        SizedBox(
                          height: 185,
                          width: double.infinity,
                          child: Image.asset(
                            "assets/images/hero-festive-sweets.jpg",
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -0.15),
                            semanticLabel:
                                "Festive sweets spread on brass plates",
                          ),
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  c.wineDeep.withValues(alpha: 0.8),
                                ],
                                stops: const [0.45, 1],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 12,
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: c.wineDeep.withValues(alpha: 0.64),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                      color: c.gold.withValues(alpha: 0.38)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded,
                                        size: 14, color: c.gold),
                                    const SizedBox(width: 6),
                                    Text(
                                      count == null
                                          ? "Fresh from the counter"
                                          : "$count on the counter",
                                      style: TextStyle(
                                        color: c.goldBright,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Semantics(
                                button: true,
                                label: "Open the menu",
                                child: GestureDetector(
                                  onTap: onOpenMenu,
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: newYearGoldGradient,
                                    ),
                                    child: Icon(Icons.arrow_forward_rounded,
                                        color: c.deep, size: 21),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

class _NewYearFireworksPainter extends CustomPainter {
  const _NewYearFireworksPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const gold = Color(0xFFF3CF92);

    void burst(
        Offset center, double radius, int rays, double opacity, int seed) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.1
        ..color = gold.withValues(alpha: opacity);
      for (var i = 0; i < rays; i++) {
        final angle = (math.pi * 2 * i / rays) + seed * 0.37;
        final inner = Offset(
          center.dx + math.cos(angle) * radius * 0.28,
          center.dy + math.sin(angle) * radius * 0.28,
        );
        final outerRadius = radius * (i.isEven ? 1 : 0.68);
        final outer = Offset(
          center.dx + math.cos(angle) * outerRadius,
          center.dy + math.sin(angle) * outerRadius,
        );
        canvas.drawLine(inner, outer, stroke);
        canvas.drawCircle(
          outer,
          i.isEven ? 1.4 : 1.0,
          Paint()
            ..color =
                gold.withValues(alpha: opacity * (i.isEven ? 0.95 : 0.65)),
        );
      }
    }

    burst(Offset(w * 0.85, h * 0.11), 42, 16, 0.4, 1);
    burst(Offset(w * 0.12, h * 0.25), 28, 12, 0.22, 2);
    burst(Offset(w * 0.74, h * 0.32), 20, 10, 0.16, 3);
    burst(Offset(w * 0.96, h * 0.42), 16, 8, 0.16, 4);

    for (var i = 0; i < 20; i++) {
      final x = w * ((i * 37 % 97) / 97);
      final y = h * ((i * 53 % 71) / 71);
      canvas.drawCircle(
        Offset(x, y),
        i % 3 == 0 ? 1.3 : 0.8,
        Paint()..color = gold.withValues(alpha: 0.16 + (i % 4) * 0.04),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NewYearFireworksPainter oldDelegate) => false;
}
