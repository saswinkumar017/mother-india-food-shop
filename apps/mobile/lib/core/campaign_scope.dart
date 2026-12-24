import "dart:async";

import "package:flutter/material.dart";

import "content_repository.dart";
import "models.dart";
import "splash_artwork_cache.dart";
import "theme.dart";

/// The live campaign shared with the customer surfaces, plus the palette the
/// shell is wearing. When nothing is live this exposes null and the shop's own
/// default theme, so expiry falls back without rebuilding a separate app.
class CampaignScope extends InheritedWidget {
  const CampaignScope({
    super.key,
    required this.campaign,
    required this.palette,
    required this.refresh,
    this.ready = true,
    required super.child,
  });

  final Campaign? campaign;
  final CampaignPalette palette;
  final Future<void> Function() refresh;

  /// False until the cached campaign has been read once. Consumers must not
  /// decide between the campaign splash and the default before it is true.
  final bool ready;

  static CampaignScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CampaignScope>();

  @override
  bool updateShouldNotify(CampaignScope oldWidget) =>
      oldWidget.ready != ready ||
      oldWidget.campaign?.id != campaign?.id ||
      oldWidget.campaign?.version != campaign?.version ||
      oldWidget.campaign?.updatedAt != campaign?.updatedAt ||
      oldWidget.palette != palette;
}

/// Keeps the customer shell in step with the published campaign.
///
/// Refresh policy, chosen because campaigns live in Cloudflare D1 and no push
/// channel reaches the app:
/// - immediately on start, after serving the cached campaign without a blank
///   screen;
/// - every 8 seconds while the app is in the foreground (well inside the 10 s
///   acceptance budget, including request time);
/// - immediately on resume, so a phone in a pocket catches up in one request;
/// - on pull-to-refresh from Home.
///
/// A failed or slow read keeps the last good campaign; only a successful
/// answer replaces it. Scheduling is enforced here because the API returns a
/// published campaign even outside its window.
class CampaignHost extends StatefulWidget {
  const CampaignHost({super.key, required this.child});

  final Widget child;

  static const pollInterval = Duration(seconds: 8);

  @override
  State<CampaignHost> createState() => _CampaignHostState();
}

class _CampaignHostState extends State<CampaignHost> with WidgetsBindingObserver {
  Campaign? _raw;
  Campaign? _live;
  CampaignTheme? _defaultTheme;
  CampaignPalette _palette = CampaignPalette.base;
  Timer? _timer;
  bool _fetching = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    publicContentRevision.addListener(_onPublicContentRevision);
    _startPolling();
    _boot();
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentRevision);
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onPublicContentRevision() {
    unawaited(_applyRepositoryCampaign());
  }

  Future<void> _applyRepositoryCampaign() async {
    final campaign = await contentRepository.campaign();
    if (!mounted) return;
    _apply(campaign);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      unawaited(_refresh());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
    // Transient `inactive` states (notification shade, system dialogs, split
    // screen focus) must keep the foreground poll alive; cancelling there used
    // to freeze the theme until the app was force-stopped.
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(CampaignHost.pollInterval, (_) {
      _recompute();
      unawaited(_refresh());
    });
  }

  Future<void> _boot() async {
    // The campaign theme and the shop's default palette are independent reads;
    // loading them together removes one cache/network round-trip from startup.
    final results = await Future.wait<Object?>([
      contentRepository.campaign(),
      contentRepository.shop(),
    ]);
    final cached = results[0] as Campaign?;
    final shop = results[1] as Shop;
    if (!mounted) return;
    _defaultTheme = shop.defaultTheme;
    _apply(cached);
    if (mounted) setState(() => _ready = true);
    // The cached copy paints first; revalidate at once instead of waiting for
    // the first polling tick so a fresh publish is visible immediately.
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final previous = _raw;
      final previousLiveId = _live?.id;
      final campaign = await contentRepository.campaign(refresh: true);
      if (!mounted) return;
      _apply(campaign);
      // Campaign edits, scheduled start/expiry and discount changes alter the
      // server's authoritative prices. Refresh them and let open screens
      // (Home, Menu) reload instead of waiting for a manual pull-to-refresh.
      final priceChanged = _priceSignature(previous) != _priceSignature(campaign) ||
          previousLiveId != _live?.id;
      if (priceChanged) unawaited(_refreshPrices());
    } catch (_) {
      // Keep the last good campaign on a failed poll; the next tick retries.
    } finally {
      _fetching = false;
    }
  }

  Future<void> _refreshPrices() async {
    await contentRepository.prices(refresh: true);
    if (!mounted) return;
    bumpPublicContentRevision();
  }

  String _priceSignature(Campaign? campaign) {
    if (campaign == null) return "none";
    return [
      campaign.id,
      campaign.version,
      campaign.updatedAt,
      campaign.startsAt,
      campaign.endsAt,
      campaign.discountPercent,
      campaign.discountProductIds.join(","),
      campaign.discountCategoryIds.join(","),
    ].join("|");
  }

  void _apply(Campaign? raw) {
    _raw = raw;
    // Keep uploaded festival artwork on disk while online so the entry screen
    // can still show it on an offline cold launch. Includes campaigns whose
    // window has not opened yet because the raw published payload arrives.
    final artwork = raw?.splashImageUrl ?? "";
    if (artwork.isNotEmpty) unawaited(splashArtworkCache.ensure(artwork));
    _recompute();
  }

  void _recompute() {
    if (!mounted) return;
    final now = DateTime.now();
    final live = _raw != null && _raw!.isLiveAt(now) ? _raw : null;
    final palette = CampaignPalette.fromTheme(live?.theme ?? _defaultTheme);
    final changed = live?.id != _live?.id ||
        live?.version != _live?.version ||
        live?.updatedAt != _live?.updatedAt ||
        palette != _palette;
    if (!changed) return;
    setState(() {
      _live = live;
      _palette = palette;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = _live == null && _defaultTheme == null ? appTheme : campaignThemeFor(_palette);
    return AnimatedTheme(
      data: theme,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      child: CampaignScope(
        campaign: _live,
        palette: _palette,
        refresh: _refresh,
        ready: _ready,
        child: widget.child,
      ),
    );
  }
}
