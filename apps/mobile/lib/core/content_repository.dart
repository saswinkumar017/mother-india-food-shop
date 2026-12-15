import "dart:convert";

import "package:flutter/services.dart";

import "api_client.dart";
import "local_cache.dart";
import "models.dart";

/// One signed-in account's own records. There is deliberately no "empty"
/// constructor: a failed read is null, never a zero balance or an empty ledger.
class PrivateSnapshot {
  const PrivateSnapshot(this.uid, this.data, this.savedAt);

  final String uid;
  final Map<String, dynamic> data;
  final DateTime savedAt;

  Map<String, dynamic>? get customer => (data["customer"] as Map?)?.cast<String, dynamic>();
  Map<String, dynamic>? get session => (data["session"] as Map?)?.cast<String, dynamic>();

  int? get balancePaise => (data["balancePaise"] as num?)?.toInt();

  String? get role {
    final value = session?["role"];
    return value is String && value.isNotEmpty ? value : null;
  }

  bool get isAdmin => session?["isAdmin"] == true || role == "admin";

  List<Map<String, dynamic>> _rows(String key) => ((data[key] as List?) ?? const [])
      .whereType<Map>()
      .map((row) => row.cast<String, dynamic>())
      .toList();

  List<Map<String, dynamic>> get ledger => _rows("ledger");
  List<Map<String, dynamic>> get orders => _rows("orders");
}

/// Public catalogue and private reads come from the shared API. The versioned
/// local cache serves the last successful read while offline and bundled seed
/// content covers the very first launch of a guest with no cache yet.
class ContentRepository {
  static const _timeout = Duration(seconds: 6);

  MenuContent? _menu;
  Map<String, int>? _prices;
  String? _pricesScope;
  List<Offer>? _publicOffers;
  List<Offer>? _memberOffers;
  String? _memberOffersUid;
  Shop? _shop;
  PrivateSnapshot? _me;

  Future<MenuContent> menu({bool refresh = false}) async {
    if (!refresh && _menu != null) return _menu!;
    final cached = await localCache.read(LocalCache.publicScope, "menu");
    if (!refresh && cached != null) {
      _menu = MenuContent.fromMap(cached.data);
      return _menu!;
    }
    try {
      final response = await apiClient.get("/catalog").timeout(_timeout);
      _menu = MenuContent.fromMap(response);
      await localCache.write(LocalCache.publicScope, "menu", response);
      return _menu!;
    } catch (_) {
      if (cached != null) {
        _menu = MenuContent.fromMap(cached.data);
        return _menu!;
      }
      _menu = MenuContent.fromMap(await _asset("menu.json"));
      return _menu!;
    }
  }

  /// Prices are always the server's answer. The public endpoint applies public
  /// offers; a signed-in regular gets member prices through the same URL with
  /// the current bearer token. Member prices are cached per account so a guest
  /// never reads a member's private pricing.
  Future<Map<String, int>> prices({bool refresh = false, String uid = ""}) async {
    final scope = uid.isEmpty ? LocalCache.publicScope : LocalCache.privateScope(uid);
    if (!refresh && _prices != null && _pricesScope == scope) return _prices!;
    final cached = await localCache.read(scope, "prices");
    if (!refresh && cached != null) {
      _prices = _parsePrices(cached.data);
      _pricesScope = scope;
      return _prices!;
    }
    try {
      final response = await apiClient.get("/prices").timeout(_timeout);
      final parsed = _parsePrices(response);
      await localCache.write(scope, "prices", {"prices": parsed});
      _prices = parsed;
      _pricesScope = scope;
      return parsed;
    } catch (_) {
      if (cached != null) {
        _prices = _parsePrices(cached.data);
        _pricesScope = scope;
        return _prices!;
      }
      _prices = _parsePrices(await _asset("prices.json"));
      _pricesScope = scope;
      return _prices!;
    }
  }

  /// Public offers are available to guests. Member offers come from the same
  /// API with a bearer token and are cached only for that account.
  Future<List<Offer>> offers({bool refresh = false, bool includeMember = false, String uid = ""}) async {
    final private = includeMember && uid.isNotEmpty;
    final scope = private ? LocalCache.privateScope(uid) : LocalCache.publicScope;
    if (!refresh && _publicOffers != null && !private) return _publicOffers!;
    if (!refresh && _memberOffers != null && private && _memberOffersUid == uid) return _memberOffers!;

    final cached = await localCache.read(scope, "offers");
    if (!refresh && cached != null) {
      final parsed = _parseOffers(cached.data["offers"]);
      if (private) {
        _memberOffers = parsed;
        _memberOffersUid = uid;
      } else {
        _publicOffers = parsed;
      }
      return parsed;
    }
    try {
      final response = await apiClient.get("/offers").timeout(_timeout);
      final rows = (response["offers"] as List?) ?? const [];
      final parsed = _parseOffers(rows);
      await localCache.write(scope, "offers", {"offers": rows});
      if (private) {
        _memberOffers = parsed;
        _memberOffersUid = uid;
      } else {
        _publicOffers = parsed;
      }
      return parsed;
    } catch (_) {
      if (cached != null) {
        final parsed = _parseOffers(cached.data["offers"]);
        if (private) {
          _memberOffers = parsed;
          _memberOffersUid = uid;
        } else {
          _publicOffers = parsed;
        }
        return parsed;
      }
      final parsed = _parseOffers((await _asset("offers.json"))["offers"]);
      if (private) {
        // Never invent member-only content from the public bundle.
        _memberOffers = _publicOffers ?? parsed;
        _memberOffersUid = uid;
        return _memberOffers!;
      }
      _publicOffers = parsed;
      return parsed;
    }
  }

  Future<Shop> shop({bool refresh = false}) async {
    if (!refresh && _shop != null) return _shop!;
    final cached = await localCache.read(LocalCache.publicScope, "shop");
    if (!refresh && cached != null) {
      _shop = Shop.fromMap(cached.data);
      return _shop!;
    }
    try {
      final response = await apiClient.get("/content/shop").timeout(_timeout);
      final payload = (response["payload"] as Map?)?.cast<String, dynamic>() ?? response;
      _shop = Shop.fromMap(payload);
      await localCache.write(LocalCache.publicScope, "shop", payload);
      return _shop!;
    } catch (_) {
      if (cached != null) {
        _shop = Shop.fromMap(cached.data);
        return _shop!;
      }
      _shop = Shop.fromMap(await _asset("shop.json"));
      return _shop!;
    }
  }

  /// The signed-in customer's own card, statement and orders. A failed read
  /// returns null when nothing was successfully saved before — callers show an
  /// unavailable state rather than fabricating ₹0.
  Future<PrivateSnapshot?> me({bool refresh = false, required String uid}) async {
    if (uid.isEmpty) return null;
    if (!refresh && _me?.uid == uid) return _me;
    final scope = LocalCache.privateScope(uid);
    final cached = await localCache.read(scope, "me");
    if (!refresh && cached != null) {
      _me = PrivateSnapshot(uid, cached.data, cached.savedAt);
      return _me;
    }
    try {
      final response = await apiClient.get("/me").timeout(_timeout);
      await localCache.write(scope, "me", response);
      _me = PrivateSnapshot(uid, response, DateTime.now().toUtc());
      return _me;
    } catch (_) {
      if (cached != null) {
        _me = PrivateSnapshot(uid, cached.data, cached.savedAt);
        return _me;
      }
      return null;
    }
  }

  /// Convenience for callers that only need the account map.
  Future<Map<String, dynamic>?> user(String uid, {bool refresh = false}) async {
    final snapshot = await me(uid: uid, refresh: refresh);
    if (snapshot == null) return null;
    return <String, dynamic>{
      ...?snapshot.customer,
      if (snapshot.balancePaise != null) "balancePaise": snapshot.balancePaise,
    };
  }

  /// Drop in-memory copies on sign-out, account switch and role change.
  void reset() {
    _menu = null;
    _prices = null;
    _pricesScope = null;
    _publicOffers = null;
    _memberOffers = null;
    _memberOffersUid = null;
    _shop = null;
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
