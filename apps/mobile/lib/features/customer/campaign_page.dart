import "dart:async";

import "package:flutter/material.dart";

import "../../core/campaign_scope.dart";
import "../../core/content_repository.dart";
import "../../core/models.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";
import "campaign_view.dart";
import "menu_page.dart";
import "offers_page.dart";
import "preorder_page.dart";
import "visit_page.dart";

class _CampaignPageData {
  const _CampaignPageData({required this.menu, required this.prices, required this.offers});

  final MenuContent menu;
  final Map<String, int> prices;
  final List<Offer> offers;
}

/// Destination for a campaign notification tap. Shows the currently live
/// campaign with the same hero and sections as Home, backed by fresh server
/// prices; when the campaign has already ended it explains that instead of
/// opening stale content.
class CampaignPage extends StatefulWidget {
  const CampaignPage({super.key, this.campaignId});

  /// Campaign the notification was about, used only to note when a newer
  /// campaign has replaced it. Never used for authorization.
  final String? campaignId;

  @override
  State<CampaignPage> createState() => _CampaignPageState();
}

class _CampaignPageState extends State<CampaignPage> {
  late Future<_CampaignPageData> _data = _load();
  bool _refreshingCampaign = true;

  @override
  void initState() {
    super.initState();
    publicContentRevision.addListener(_onPublicContentChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revalidate());
    unawaited(_refreshCampaign());
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentChanged);
    super.dispose();
  }

  Future<_CampaignPageData> _load({bool refresh = false}) async {
    final results = await Future.wait<Object?>([
      contentRepository.menu(refresh: refresh),
      contentRepository.prices(refresh: refresh),
      contentRepository.offers(refresh: refresh),
    ]);
    return _CampaignPageData(
      menu: results[0] as MenuContent,
      prices: results[1] as Map<String, int>,
      offers: results[2] as List<Offer>,
    );
  }

  Future<void> _revalidate() async {
    try {
      final fresh = await _load(refresh: true);
      if (!mounted) return;
      setState(() {
        _data = Future.value(fresh);
      });
    } catch (_) {
      // Keep the cached content; pull-to-refresh retries.
    }
  }

  Future<void> _refreshCampaign() async {
    await refreshPublicContentAfterPush();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _refreshingCampaign = false);
    });
  }

  void _onPublicContentChanged() {
    if (!mounted) return;
    unawaited(_reloadFromRepository());
  }

  Future<void> _reloadFromRepository() async {
    try {
      final fresh = await _load();
      if (!mounted) return;
      setState(() {
        _data = Future.value(fresh);
      });
    } catch (_) {
      // Keep the current content; refresh can retry.
    }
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

  void _openMenu(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => MenuPage(
          onOpenBasket: () => navigator.push(
            MaterialPageRoute<void>(builder: (_) => const PreorderPage()),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = CampaignScope.maybeOf(context);
    final campaign = scope?.campaign;
    final palette = scope?.palette ?? CampaignPalette.base;
    return Scaffold(
      appBar: const ShopTopBar(title: "Campaign", subtitle: "MOTHER INDIA"),
      body: campaign == null
          ? (_refreshingCampaign || scope == null || !scope.ready
              ? Center(child: CircularProgressIndicator(color: surfaceAccent(context)))
              : _EndedState(onBrowse: () => _openMenu(context)))
          : FutureBuilder<_CampaignPageData>(
              future: _data,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
                }
                final data = snapshot.data;
                if (data == null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.wifi_off_rounded, size: 40, color: surfaceMuted(context)),
                          const SizedBox(height: 12),
                          Text("This campaign could not be loaded.", style: TextStyle(color: surfaceMuted(context))),
                          const SizedBox(height: 16),
                          OutlinedButton(
                            onPressed: _refresh,
                            style: surfaceOutlinedButtonStyle(context),
                            child: const Text("Try again"),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final replaced = widget.campaignId != null && widget.campaignId != campaign.id;
                return RefreshIndicator(
                  color: surfaceAccent(context),
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 28),
                    children: [
                      if (replaced)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                          child: Text(
                            "A newer campaign is live now.",
                            style: TextStyle(color: surfaceMuted(context), fontSize: 12.5),
                          ),
                        ),
                      CampaignHomeContent(
                        campaign: campaign,
                        palette: palette,
                        menu: data.menu,
                        prices: data.prices,
                        offers: data.offers,
                        onOpenMenu: () => _openMenu(context),
                        onOpenOffers: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const OffersPage()),
                        ),
                        onOpenVisit: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const VisitPage()),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _EndedState extends StatelessWidget {
  const _EndedState({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_offer_outlined, size: 46, color: surfaceMuted(context)),
            const SizedBox(height: 14),
            Text(
              "This offer has ended",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              "The shop's regular menu and prices are back.",
              textAlign: TextAlign.center,
              style: TextStyle(color: surfaceMuted(context), fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onBrowse,
              style: surfaceFilledButtonStyle(context),
              child: const Text("Browse the menu"),
            ),
          ],
        ),
      ),
    );
  }
}
