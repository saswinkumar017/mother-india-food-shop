import "dart:convert";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

import "api_client.dart";
import "local_cache.dart";
import "models.dart";

/// One signed-in account's own records. There is deliberately no "empty"
/// constructor: a failed read is null, never a fabricated order list.
class PrivateSnapshot {
  const PrivateSnapshot(this.uid, this.data, this.savedAt);

  final String uid;
  final Map<String, dynamic> data;
  final DateTime savedAt;

  Map<String, dynamic>? get customer => (data["customer"] as Map?)?.cast<String, dynamic>();
  Map<String, dynamic>? get session => (data["session"] as Map?)?.cast<String, dynamic>();

  String? get role {
    final value = session?["role"];
    return value is String && value.isNotEmpty ? value : null;
  }

  bool get isAdmin => session?["isAdmin"] == true || role == "admin" || role == "developer";

  List<Map<String, dynamic>> _rows(String key) => ((data[key] as List?) ?? const [])
      .whereType<Map>()
      .map((row) => row.cast<String, dynamic>())
      .toList();

  List<Map<String, dynamic>> get orders => _rows("orders");
}

/// Public catalogue and private reads come from the shared API. The versioned
/// local cache serves the last successful read while offline and bundled seed
/// content covers the very first launch of a guest with no cache yet.
class ContentRepository {
  static const _timeout = Duration(seconds: 6);

  MenuContent? _menu;
  Map<String, int>? _prices;
  List<Offer>? _offers;
  Shop? _shop;
  Campaign? _campaign;
  bool _campaignKnown = false;
  PrivateSnapshot? _me;
  final Map<String, Future<Object?>> _inflight = {};

  /// Shares one in-flight read between callers asking for the same data and
  /// freshness mode. A refresh never joins a cache-first read, and a
  /// [requireLive] read never joins one that may fall back to cache/seed.
  Future<T> _singleFlight<T>(String key, Future<T> Function() load) {
    final pending = _inflight[key];
    if (pending != null) return pending.then((value) => value as T);
    late final Future<T> future;
    future = load().whenComplete(() {
      if (identical(_inflight[key], future)) _inflight.remove(key);
    });
    _inflight[key] = future;
    return future;
  }

  /// [requireLive] skips the cached/seed fallback so callers that must prove
  /// live availability (the basket) can show an offline message instead of
  /// treating yesterday's cache as current.
  Future<MenuContent> menu({bool refresh = false, bool requireLive = false}) {
    if (!refresh && _menu != null) return Future.value(_menu!);
    return _singleFlight(
      "menu:$refresh:$requireLive",
      () => _loadMenu(refresh: refresh, requireLive: requireLive),
    );
  }

  Future<MenuContent> _loadMenu({required bool refresh, required bool requireLive}) async {
    if (!refresh && _menu != null) return _menu!;
    final previous = _menu;
    var cacheChecked = false;
    CacheEntry? cached;
    if (!refresh) {
      cached = await localCache.read(LocalCache.publicScope, "menu");
      cacheChecked = true;
      if (cached != null) {
        _menu = MenuContent.fromMap(cached.data);
        return _menu!;
      }
    }
    try {
      final response = await apiClient.get("/catalog", authenticated: false).timeout(_timeout);
      _menu = MenuContent.fromMap(response);
      await localCache.write(LocalCache.publicScope, "menu", response);
      return _menu!;
    } catch (_) {
      if (requireLive) rethrow;
      // A failed refresh keeps the last good menu instead of downgrading it
      // to an older disk copy or the bundled seed.
      if (previous != null) {
        _menu = previous;
        return previous;
      }
      if (!cacheChecked) cached = await localCache.read(LocalCache.publicScope, "menu");
      if (cached != null) {
        _menu = MenuContent.fromMap(cached.data);
        return _menu!;
      }
      _menu = MenuContent.fromMap(await _asset("menu.json"));
      return _menu!;
    }
  }

  /// Prices are always the server's answer and are the same for every
  /// customer. The cache is public because no account-specific pricing exists.
  Future<Map<String, int>> prices({bool refresh = false}) {
    if (!refresh && _prices != null) return Future.value(_prices!);
    return _singleFlight("prices:$refresh", () => _loadPrices(refresh: refresh));
  }

  Future<Map<String, int>> _loadPrices({required bool refresh}) async {
    final previous = _prices;
    var cacheChecked = false;
    CacheEntry? cached;
    if (!refresh) {
      cached = await localCache.read(LocalCache.publicScope, "prices");
      cacheChecked = true;
      if (cached != null) {
        _prices = _parsePrices(cached.data);
        return _prices!;
      }
    }
    try {
      final response = await apiClient.get("/prices", authenticated: false).timeout(_timeout);
      final parsed = _parsePrices(response);
      await localCache.write(LocalCache.publicScope, "prices", {"prices": parsed});
      _prices = parsed;
      return parsed;
    } catch (_) {
      if (previous != null) {
        _prices = previous;
        return previous;
      }
      if (!cacheChecked) cached = await localCache.read(LocalCache.publicScope, "prices");
      if (cached != null) {
        _prices = _parsePrices(cached.data);
        return _prices!;
      }
      _prices = _parsePrices(await _asset("prices.json"));
      return _prices!;
    }
  }

  /// Active offers are public and identical for guests and signed-in
  /// customers.
  Future<List<Offer>> offers({bool refresh = false}) {
    if (!refresh && _offers != null) return Future.value(_offers!);
    return _singleFlight("offers:$refresh", () => _loadOffers(refresh: refresh));
  }

  Future<List<Offer>> _loadOffers({required bool refresh}) async {
    final previous = _offers;
    var cacheChecked = false;
    CacheEntry? cached;
    if (!refresh) {
      cached = await localCache.read(LocalCache.publicScope, "offers");
      cacheChecked = true;
      if (cached != null) {
        _offers = _parseOffers(cached.data["offers"]);
        return _offers!;
      }
    }
    try {
      final response = await apiClient.get("/offers", authenticated: false).timeout(_timeout);
      final rows = (response["offers"] as List?) ?? const [];
      final parsed = _parseOffers(rows);
      await localCache.write(LocalCache.publicScope, "offers", {"offers": rows});
      _offers = parsed;
      return parsed;
    } catch (_) {
      if (previous != null) {
        _offers = previous;
        return previous;
      }
      if (!cacheChecked) cached = await localCache.read(LocalCache.publicScope, "offers");
      if (cached != null) {
        _offers = _parseOffers(cached.data["offers"]);
        return _offers!;
      }
      _offers = _parseOffers((await _asset("offers.json"))["offers"]);
      return _offers!;
    }
  }

  Future<Shop> shop({bool refresh = false}) {
    if (!refresh && _shop != null) return Future.value(_shop!);
    return _singleFlight("shop:$refresh", () => _loadShop(refresh: refresh));
  }

  Future<Shop> _loadShop({required bool refresh}) async {
    final previous = _shop;
    var cacheChecked = false;
    CacheEntry? cached;
    if (!refresh) {
      cached = await localCache.read(LocalCache.publicScope, "shop");
      cacheChecked = true;
      if (cached != null) {
        _shop = Shop.fromMap(cached.data);
        return _shop!;
      }
    }
    try {
      final response = await apiClient.get("/content/shop", authenticated: false).timeout(_timeout);
      final payload = (response["payload"] as Map?)?.cast<String, dynamic>() ?? response;
      _shop = Shop.fromMap(payload);
      await localCache.write(LocalCache.publicScope, "shop", payload);
      return _shop!;
    } catch (_) {
      if (previous != null) {
        _shop = previous;
        return previous;
      }
      if (!cacheChecked) cached = await localCache.read(LocalCache.publicScope, "shop");
      if (cached != null) {
        _shop = Shop.fromMap(cached.data);
        return _shop!;
      }
      _shop = Shop.fromMap(await _asset("shop.json"));
      return _shop!;
    }
  }

  /// Applies a shop payload the owner just saved so every screen reads the
  /// updated details (name, contacts, WhatsApp, UPI) without waiting for a
  /// refresh, and persists it for the next cold launch.
  Future<void> applyShop(Map<String, dynamic> payload) async {
    _shop = Shop.fromMap(payload);
    try {
      await localCache.write(LocalCache.publicScope, "shop", payload);
    } catch (_) {
      // Memory stays current even if the disk cache cannot be written.
    }
  }

  /// The signed-in customer's own details and orders. A failed read returns
  /// null when nothing was successfully saved before — callers show an
  /// unavailable state rather than fabricating empty records.
  Future<PrivateSnapshot?> me({bool refresh = false, required String uid}) {
    if (uid.isEmpty) return Future.value(null);
    if (!refresh && _me?.uid == uid) return Future.value(_me);
    return _singleFlight("me:$uid:$refresh", () => _loadMe(refresh: refresh, uid: uid));
  }

  Future<PrivateSnapshot?> _loadMe({required bool refresh, required String uid}) async {
    final previous = _me?.uid == uid ? _me : null;
    final scope = LocalCache.privateScope(uid);
    var cacheChecked = false;
    CacheEntry? cached;
    if (!refresh) {
      cached = await localCache.read(scope, "me");
      cacheChecked = true;
      if (cached != null) {
        _me = PrivateSnapshot(uid, cached.data, cached.savedAt);
        return _me;
      }
    }
    try {
      final response = await apiClient.get("/me").timeout(_timeout);
      await localCache.write(scope, "me", response);
      _me = PrivateSnapshot(uid, response, DateTime.now().toUtc());
      return _me;
    } catch (_) {
      if (previous != null) {
        _me = previous;
        return previous;
      }
      if (!cacheChecked) cached = await localCache.read(scope, "me");
      if (cached != null) {
        _me = PrivateSnapshot(uid, cached.data, cached.savedAt);
        return _me;
      }
      return null;
    }
  }

  /// The single published campaign, or null when the shop is running without
  /// one. The API returns the payload regardless of its schedule, so callers
  /// must check [Campaign.isLiveAt] before showing it. A failed refresh keeps
  /// the last good campaign instead of flickering the customer back to base.
  ///
  /// The last authoritative payload stays cached until a later successful
  /// online read replaces it (including a null answer after unpublishing), so
  /// an offline relaunch still has the festival splash while its schedule is
  /// live. Schedule expiry is enforced by CampaignHost, not cache age.
  Future<Campaign?> campaign({bool refresh = false}) {
    if (!refresh && _campaignKnown) return Future.value(_campaign);
    return _singleFlight("campaign:$refresh", () => _loadCampaign(refresh: refresh));
  }

  Future<Campaign?> _loadCampaign({required bool refresh}) async {
    var cacheChecked = false;
    CacheEntry? cached;
    if (!refresh) {
      cached = await localCache.read(LocalCache.publicScope, "campaign");
      cacheChecked = true;
      if (cached != null) {
        _campaign = _campaignFromCache(cached);
        _campaignKnown = true;
        return _campaign;
      }
    }
    try {
      final response = await apiClient.get("/content/campaign", authenticated: false).timeout(_timeout);
      final payload = response["payload"];
      final parsed = payload is Map ? Campaign.fromMap(payload.cast<String, dynamic>()) : null;
      // Cache the null answer too: unpublishing every campaign must roll the
      // customer back after a relaunch, not resurrect the last cached theme.
      await localCache.write(LocalCache.publicScope, "campaign", {"payload": payload});
      _campaign = parsed;
      _campaignKnown = true;
      return parsed;
    } catch (_) {
      if (_campaignKnown) return _campaign;
      if (!cacheChecked) cached = await localCache.read(LocalCache.publicScope, "campaign");
      if (cached != null) {
        _campaign = _campaignFromCache(cached);
        _campaignKnown = true;
        return _campaign;
      }
      return null;
    }
  }

  Campaign? _campaignFromCache(CacheEntry cached) {
    final payload = cached.data["payload"];
    return payload is Map ? Campaign.fromMap(payload.cast<String, dynamic>()) : null;
  }

  /// Convenience for callers that only need the account map.
  Future<Map<String, dynamic>?> user(String uid, {bool refresh = false}) async {
    final snapshot = await me(uid: uid, refresh: refresh);
    if (snapshot == null) return null;
    return snapshot.customer;
  }

  /// Drop in-memory copies on sign-out, account switch and role change.
  void reset() {
    _inflight.clear();
    _menu = null;
    _prices = null;
    _offers = null;
    _shop = null;
    _campaign = null;
    _campaignKnown = false;
    _me = null;
  }

  Map<String, int> _parsePrices(Map data) {
    final source = data["prices"] is Map ? data["prices"] as Map : data;
    return <String, int>{
      for (final entry in source.entries)
        entry.key.toString(): _priceOf(entry.value),
    };
  }

  int _priceOf(Object? value) {
    if (value is num) return value.toInt();
    if (value is Map) {
      final raw = value["pricePaise"];
      if (raw is num) return raw.toInt();
    }
    return 0;
  }

  List<Offer> _parseOffers(Object? rows) => ((rows as List?) ?? const [])
      .whereType<Map>()
      .map((row) => Offer.fromMap(row.cast<String, dynamic>()))
      .where((offer) => offer.isActive)
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  Future<Map<String, dynamic>> _asset(String name) async {
    final text = await rootBundle.loadString("assets/seed/$name");
    return (jsonDecode(text) as Map).cast<String, dynamic>();
  }
}

final contentRepository = ContentRepository();

/// Bumped after the published campaign or server prices are refreshed so open
/// customer screens reload from the repository (campaign changes, scheduled
/// transitions and campaign push receipts/taps).
final ValueNotifier<int> publicContentRevision = ValueNotifier<int>(0);

void bumpPublicContentRevision() {
  publicContentRevision.value += 1;
}

Future<void>? _publicContentRefresh;

/// Pulls the latest campaign, prices (including any live campaign discount)
/// and shop details after a push arrives or is tapped, then asks open screens
/// to reload. Concurrent callers (receipt + tap, or notification list +
/// campaign page) share one request trio. Failures keep the last good content;
/// the normal poll retries.
Future<void> refreshPublicContentAfterPush() {
  return _publicContentRefresh ??= _runPublicContentRefresh();
}

Future<void> _runPublicContentRefresh() async {
  try {
    try {
      await Future.wait([
        contentRepository.campaign(refresh: true),
        contentRepository.prices(refresh: true),
        contentRepository.shop(refresh: true),
      ]);
    } catch (_) {
      // Keep cached content; callers still reload so nothing stays stale.
    }
    bumpPublicContentRevision();
  } finally {
    _publicContentRefresh = null;
  }
}
