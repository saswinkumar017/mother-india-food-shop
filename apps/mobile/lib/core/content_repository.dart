import "dart:convert";

import "package:cloud_firestore/cloud_firestore.dart";
import "package:flutter/services.dart";

import "api_client.dart";
import "models.dart";

/// Public catalogue reads come from Firestore when it is provisioned, and from
/// the bundled seed otherwise. The seed is the same catalogue the shop's API
/// serves, so the app is useful before the database is seeded and while the
/// device is offline.
class ContentRepository {
  ContentRepository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  static const _timeout = Duration(seconds: 4);

  MenuContent? _menu;
  Map<String, int>? _prices;
  List<Offer>? _offers;
  Shop? _shop;

  Future<MenuContent> menu({bool refresh = false}) async {
    if (!refresh && _menu != null) return _menu!;
    final doc = await _doc("content/menu");
    final payload = (doc?["payload"] as Map?)?.cast<String, dynamic>();
    _menu = payload != null ? MenuContent.fromMap(payload) : MenuContent.fromMap(await _asset("menu.json"));
    return _menu!;
  }

  Future<Map<String, int>> prices({bool refresh = false}) async {
    if (!refresh && _prices != null) return _prices!;
    final doc = await _doc("content/prices_public");
    final raw = (doc?["prices"] as Map?) ?? (await _asset("prices.json"))["prices"];
    _prices = <String, int>{
      for (final entry in (raw as Map).entries)
        entry.key.toString(): ((entry.value as Map)["pricePaise"] as num?)?.toInt() ?? 0,
    };
    return _prices!;
  }

  /// Public offers live in Firestore. A signed-in regular customer also sees
  /// the member-only offers, which the API releases only for a real token.
  Future<List<Offer>> offers({bool refresh = false, bool includeMember = false}) async {
    if (!refresh && _offers != null && !includeMember) return _offers!;
    if (includeMember) {
      try {
        final response = await apiClient.get("/offers");
        final rows = (response["offers"] as List?) ?? const [];
        final memberOffers = rows
            .map((row) => Offer.fromMap((row as Map).cast<String, dynamic>()))
            .where((offer) => offer.isActive)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        if (memberOffers.isNotEmpty) {
          _offers = memberOffers;
          return memberOffers;
        }
      } catch (_) {
        // The bundled public offers still render while the API is unreachable.
      }
    }
    final doc = await _doc("content/offers");
    final payload = (doc?["payload"] as Map?)?.cast<String, dynamic>();
    final rows = (payload?["offers"] as List?) ?? (await _asset("offers.json"))["offers"] as List? ?? const [];
    _offers = rows
        .map((row) => Offer.fromMap((row as Map).cast<String, dynamic>()))
        .where((offer) => offer.isActive)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return _offers!;
  }

  Future<Shop> shop({bool refresh = false}) async {
    if (!refresh && _shop != null) return _shop!;
    final doc = await _doc("content/shop");
    final payload = (doc?["payload"] as Map?)?.cast<String, dynamic>();
    _shop = payload != null ? Shop.fromMap(payload) : Shop.fromMap(await _asset("shop.json"));
    return _shop!;
  }

  /// The signed-in customer's own record. Null when Firestore is unavailable or
  /// the API has not created the record yet.
  Future<Map<String, dynamic>?> user(String uid) async {
    if (uid.isEmpty) return null;
    return _doc("users/$uid");
  }

  Future<Map<String, dynamic>?> _doc(String path) async {
    try {
      final snapshot = await _db.doc(path).get().timeout(_timeout);
      return snapshot.data();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _asset(String name) async {
    final text = await rootBundle.loadString("assets/seed/$name");
    return (jsonDecode(text) as Map).cast<String, dynamic>();
  }
}

final contentRepository = ContentRepository();
