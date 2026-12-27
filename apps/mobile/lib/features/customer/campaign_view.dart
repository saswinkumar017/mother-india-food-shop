import "package:flutter/material.dart";

import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/preferences.dart";
import "../../core/new_year_campaign.dart";
import "../../core/theme.dart";

/// Renders the live campaign's hero and sections inside Home, using the same
/// menu and offer data the rest of the screen already loaded. Unknown section
/// types are skipped so a future web-only block cannot break the phone.
class CampaignHomeContent extends StatelessWidget {
  const CampaignHomeContent({
    super.key,
    required this.campaign,
    required this.palette,
    required this.menu,
    required this.prices,
    required this.offers,
    required this.onOpenMenu,
    required this.onOpenOffers,
    required this.onOpenVisit,
  });

  final Campaign campaign;
  final CampaignPalette palette;
  final MenuContent menu;
  final Map<String, int> prices;
  final List<Offer> offers;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenOffers;
  final VoidCallback onOpenVisit;

  VoidCallback? _actionFor(String href) => switch (href.trim()) {
        "/menu" => onOpenMenu,
        "/offers" => onOpenOffers,
        "/visit" => onOpenVisit,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget?>[
      if (campaign.hero.title.isNotEmpty || campaign.hero.imageUrl.isNotEmpty)
        _hero(context),
      for (final section in campaign.sections) _section(context, section),
    ];
    final visible = blocks.whereType<Widget>().toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: visible);
  }

  Widget _hero(BuildContext context) {
    final c = context.shop;
    final hero = campaign.hero;
    final onHero = readableTextOn(palette.primary, preferred: c.card);
    final cta = _actionFor(hero.ctaHref);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: palette.primary, borderRadius: BorderRadius.circular(24)),
        child: Stack(
          children: [
            if (hero.imageUrl.isNotEmpty)
              Positioned.fill(
                  child: CounterImage(
                      path: hero.imageUrl, radius: 0, scrim: false)),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      palette.primary.withValues(alpha: 0.94),
                      palette.primary.withValues(alpha: 0.72),
                      palette.primary.withValues(alpha: 0.28),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hero.title.isNotEmpty)
                    Text(
                      hero.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(color: onHero, height: 1.15),
                    ),
                  if (hero.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      hero.subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: onHero.withValues(alpha: 0.88),
                          fontSize: 13,
                          height: 1.45),
                    ),
                  ],
                  if (cta != null && hero.ctaLabel.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Material(
                      color: palette.accent,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: cta,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 11),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                hero.ctaLabel,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: readableTextOn(palette.accent,
                                      preferred: palette.primary),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: readableTextOn(palette.accent,
                                    preferred: palette.primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _section(BuildContext context, CampaignSection section) =>
      switch (section.type) {
        "productCarousel" => _productCarousel(context, section),
        "offerGrid" => _offerGrid(context, section),
        "textBlock" => _textBlock(context, section),
        "banner" => _banner(context, section),
        _ => null,
      };

  Widget? _productCarousel(BuildContext context, CampaignSection section) {
    final byId = {for (final product in menu.products) product.id: product};
    final products =
        section.productIds.map((id) => byId[id]).whereType<Product>().toList();
    if (products.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
            title: section.title.isEmpty ? "From the counter" : section.title,
            accent: palette.accent,
            onSeeAll: onOpenMenu),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final product = products[index];
              final price = prices[product.id] ?? product.pricePaise;
              return SizedBox(
                width: 148,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOpenMenu,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          height: 118,
                          child:
                              CounterImage(path: product.imageUrl, radius: 18)),
                      const SizedBox(height: 8),
                      Text(
                        product.label(tamilEnabled.value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatPaise(price),
                        style: TextStyle(
                            color: surfaceAccent(context),
                            fontWeight: FontWeight.w700,
                            fontSize: 13),
                      ),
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

  Widget? _offerGrid(BuildContext context, CampaignSection section) {
    final c = context.shop;
    final byId = {for (final offer in offers) offer.id: offer};
    final matched =
        section.offerIds.map((id) => byId[id]).whereType<Offer>().toList();
    if (matched.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
            title: section.title.isEmpty ? "Offers" : section.title,
            accent: palette.accent,
            onSeeAll: onOpenOffers),
        for (final offer in matched.take(4)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Material(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onOpenOffers,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 34,
                        decoration: BoxDecoration(
                            color: palette.accent,
                            borderRadius: BorderRadius.circular(4)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(offer.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: c.ink)),
                            if (offer.description.isNotEmpty)
                              Text(offer.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      TextStyle(fontSize: 12, color: c.muted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(offer.valueLabel,
                          style: TextStyle(
                              color: palette.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget? _textBlock(BuildContext context, CampaignSection section) {
    final c = context.shop;
    if (section.title.isEmpty && section.body.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (section.title.isNotEmpty) ...[
              Text(section.title,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
            ],
            if (section.body.isNotEmpty)
              Text(section.body,
                  style: TextStyle(fontSize: 13, height: 1.5, color: c.muted)),
          ],
        ),
      ),
    );
  }

  Widget? _banner(BuildContext context, CampaignSection section) {
    final c = context.shop;
    if (section.imageUrl.isEmpty && section.title.isEmpty) return null;
    final action = _actionFor(section.href);
    final onHero = readableTextOn(palette.primary, preferred: c.card);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: GestureDetector(
        onTap: action,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: palette.primary, borderRadius: BorderRadius.circular(20)),
          child: Stack(
            children: [
              if (section.imageUrl.isNotEmpty)
                Positioned.fill(
                    child: CounterImage(path: section.imageUrl, radius: 0)),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        palette.primary.withValues(alpha: 0.90),
                        palette.primary.withValues(alpha: 0.25)
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        section.title.isEmpty ? campaign.name : section.title,
                        style: TextStyle(
                            color: onHero,
                            fontFamily: context.shop.midnight
                                ? newYearDisplayFamily
                                : displayFamily,
                            fontSize: 20,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (action != null)
                      Icon(Icons.arrow_forward_rounded,
                          color: onHero, size: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(
      {required this.title, required this.accent, this.onSeeAll});

  final String title;
  final Color accent;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        children: [
          Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                  color: accent, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
              child: Text(title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface))),
          if (onSeeAll != null)
            TextButton(
                onPressed: onSeeAll,
                style: surfaceTextButtonStyle(context),
                child: const Text("See all")),
        ],
      ),
    );
  }
}
