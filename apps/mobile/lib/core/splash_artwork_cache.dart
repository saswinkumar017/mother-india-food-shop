import "dart:async";
import "dart:io";

import "package:flutter/foundation.dart";
import "package:path_provider/path_provider.dart";
import "package:shared_preferences/shared_preferences.dart";

import "api_client.dart";

/// Keeps the campaign-uploaded entry artwork on disk so the festival splash
/// can open on a cold launch without a network connection. Only one published
/// artwork is active at a time; a successful metadata refresh replaces it.
class SplashArtworkCache extends ChangeNotifier {
  SplashArtworkCache({Future<Directory> Function()? directoryProvider})
      : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const _urlPref = "splash_artwork_url";
  static const _pathPref = "splash_artwork_path";

  final Future<Directory> Function() _directoryProvider;
  final Set<String> _inflight = {};

  Future<void>? _initFuture;
  String? _url;
  String? _path;
  String? _failedUrl;
  DateTime? _failedAt;
  bool _disposed = false;

  /// Local file path for [rawUrl], or null until that artwork is on disk.
  /// Safe to call from build; listeners rebuild once the file is ready.
  String? pathFor(String rawUrl) {
    if (rawUrl.isEmpty) return null;
    final url = mediaUrl(rawUrl);
    return _url == url ? _path : null;
  }

  Future<void> init() {
    final existing = _initFuture;
    if (existing != null) return existing;
    final future = _load();
    _initFuture = future;
    return future;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final url = prefs.getString(_urlPref) ?? "";
      final path = prefs.getString(_pathPref) ?? "";
      if (url.isEmpty || path.isEmpty) return;
      final file = File(path);
      if (await file.exists() && await file.length() > 0) {
        _url = url;
        _path = path;
        _notify();
      }
    } catch (error) {
      debugPrint("Splash artwork cache unavailable: $error");
    }
  }

  /// Downloads and persists the artwork for [rawUrl] when it is not already
  /// cached. Failures are best-effort: the entry screen keeps its bundled or
  /// network artwork and the next campaign refresh may retry.
  Future<void> ensure(String rawUrl) async {
    if (rawUrl.trim().isEmpty) return;
    final url = mediaUrl(rawUrl.trim());
    if (url.isEmpty || _inflight.contains(url)) return;
    _inflight.add(url);
    try {
      await init();
      final cachedPath = _path;
      if (_url == url && cachedPath != null) {
        final cached = File(cachedPath);
        if (await cached.exists() && await cached.length() > 0) return;
      }
      final failedAt = _failedAt;
      if (failedAt != null &&
          _failedUrl == url &&
          DateTime.now().difference(failedAt) < const Duration(minutes: 1)) {
        return;
      }
      final bytes = await apiClient.getBytes(url).timeout(const Duration(seconds: 10));
      if (bytes.isEmpty) throw StateError("Empty splash artwork");
      final dir = await _directoryProvider();
      await dir.create(recursive: true);
      final target = File("${dir.path}/splash-${_fingerprint(url)}.img");
      final temp = File("${target.path}.tmp");
      await temp.writeAsBytes(bytes, flush: true);
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString(_urlPref, url),
        prefs.setString(_pathPref, target.path),
      ]);
      final previous = _path;
      _url = url;
      _path = target.path;
      _failedUrl = null;
      _failedAt = null;
      _notify();
      if (previous != null && previous != target.path) {
        try {
          final old = File(previous);
          if (await old.exists()) await old.delete();
        } catch (_) {
          // A stale cache file is harmless; prefs only reference the new one.
        }
      }
    } catch (error) {
      _failedUrl = url;
      _failedAt = DateTime.now();
      debugPrint("Splash artwork download skipped: $error");
    } finally {
      _inflight.remove(url);
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String _fingerprint(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, "0");
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final splashArtworkCache = SplashArtworkCache();
