import "dart:convert";

import "package:shared_preferences/shared_preferences.dart";

/// A last-good read, with the moment it was fetched. Private snapshots are
/// stored under the account they belong to and are never merged across sign-ins.
class CacheEntry {
  const CacheEntry(this.data, this.savedAt, this.version);

  final Map<String, dynamic> data;
  final DateTime savedAt;
  final int version;
}

/// A deliberately small, versioned JSON cache. Bump [schemaVersion] when the
/// payload shape changes; old entries stop matching the key prefix and are
/// purged on the next clear.
///
/// Public content is stored under the `public` scope so guests can browse
/// offline. `/me` and the customer's own orders are stored under `me.<uid>`
/// and removed on sign-out, account switch and role change.
class LocalCache {
  static const schemaVersion = 3;
  static const publicScope = "public";

  static String privateScope(String uid) => "me.$uid";

  static const _rootPrefix = "mi.cache.";
  static String get _prefix => "${_rootPrefix}v$schemaVersion.";

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  String _key(String scope, String name) => "$_prefix$scope.$name";

  Future<CacheEntry?> read(String scope, String name) async {
    await init();
    final raw = _prefs?.getString(_key(scope, name));
    if (raw == null) return null;
    try {
      final decoded = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final data = decoded["data"];
      final savedAt = DateTime.tryParse(decoded["savedAt"] as String? ?? "");
      final version = (decoded["v"] as num?)?.toInt() ?? 0;
      if (data is! Map || savedAt == null || version != schemaVersion) return null;
      return CacheEntry(data.cast<String, dynamic>(), savedAt, version);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(
    String scope,
    String name,
    Map<String, dynamic> data, {
    DateTime? savedAt,
  }) async {
    await init();
    final envelope = <String, dynamic>{
      "v": schemaVersion,
      "savedAt": (savedAt ?? DateTime.now().toUtc()).toIso8601String(),
      "data": data,
    };
    await _prefs?.setString(_key(scope, name), jsonEncode(envelope));
  }

  Future<void> _removeWhere(bool Function(String key) matches) async {
    await init();
    final keys = _prefs?.getKeys().where(matches).toList() ?? const <String>[];
    for (final key in keys) {
      await _prefs?.remove(key);
    }
  }

  /// Removes one account's private snapshots (account switch, role change).
  Future<void> clearPrivate([String? uid]) async {
    if (uid == null || uid.isEmpty) {
      await _removeWhere((key) => key.startsWith(_prefix) && key.contains(".me."));
      return;
    }
    final marker = "${privateScope(uid)}.";
    await _removeWhere((key) => key.startsWith(_prefix) && key.contains(marker));
  }

  /// Full clear: guest public content and every private snapshot. Called on
  /// sign-out so nothing from the previous account survives on a shared device.
  Future<void> clearAll() async {
    await _removeWhere((key) => key.startsWith(_rootPrefix));
  }
}

final localCache = LocalCache();
