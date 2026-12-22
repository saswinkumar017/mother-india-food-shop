import "dart:io" show Directory, File, Platform;

import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:url_launcher/url_launcher.dart";

import "api_client.dart";

const _updateChannelName = "com.motherindia.foodshop/app_update";

/// The installed app version reported by the Android package manager.
class AppVersionInfo {
  const AppVersionInfo({required this.versionName, required this.versionCode});

  final String versionName;
  final int versionCode;

  static AppVersionInfo fromMap(Map<Object?, Object?>? map) {
    final name = map?["versionName"];
    final code = map?["versionCode"];
    if (name is! String || name.trim().isEmpty || code is! int || code < 1) {
      throw const FormatException("Invalid installed app version");
    }
    return AppVersionInfo(versionName: name.trim(), versionCode: code);
  }
}

/// Latest release metadata served by `GET /api/v1/app/version`.
class LatestAppVersion {
  const LatestAppVersion({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    this.releaseUrl,
  });

  final String versionName;
  final int versionCode;
  final Uri apkUrl;
  final Uri? releaseUrl;

  factory LatestAppVersion.fromJson(Map<String, dynamic> json) {
    final name = json["versionName"];
    final code = json["versionCode"];
    final apkRaw = json["apkUrl"];
    final releaseRaw = json["releaseUrl"];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException("Missing versionName");
    }
    if (code is! int || code < 1) {
      throw const FormatException("Invalid versionCode");
    }
    final apk = apkRaw is String ? Uri.tryParse(apkRaw) : null;
    if (apk == null || apk.scheme != "https" || apk.host.isEmpty) {
      throw const FormatException("Invalid apkUrl");
    }
    final release = releaseRaw is String ? Uri.tryParse(releaseRaw) : null;
    return LatestAppVersion(
      versionName: name.trim(),
      versionCode: code,
      apkUrl: apk,
      releaseUrl: release != null && release.scheme == "https" && release.host.isNotEmpty ? release : null,
    );
  }
}

enum AppUpdatePhase { idle, checking, upToDate, updateAvailable, error }

/// Platform actions needed to replace a sideloaded Android APK.
abstract class AppUpdateInstaller {
  Future<AppVersionInfo> installedVersion();
  Future<bool> canInstallPackages();
  Future<void> openInstallPermissionSettings();
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress);
}

/// Talks to [MainActivity]'s method channel for version info, install
/// permission and launching the system package installer for a downloaded APK.
class AndroidAppUpdateInstaller implements AppUpdateInstaller {
  AndroidAppUpdateInstaller({MethodChannel? channel, Dio? dio})
      : _channel = channel ?? const MethodChannel(_updateChannelName),
        _dio = dio;

  final MethodChannel _channel;
  final Dio? _dio;

  @override
  Future<AppVersionInfo> installedVersion() async {
    final map = await _channel.invokeMapMethod<Object?, Object?>("getVersion");
    return AppVersionInfo.fromMap(map);
  }

  @override
  Future<bool> canInstallPackages() async =>
      await _channel.invokeMethod<bool>("canInstallPackages") ?? false;

  @override
  Future<void> openInstallPermissionSettings() async {
    await _channel.invokeMethod<void>("openInstallPermissionSettings");
  }

  @override
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress) async {
    final dir = await _channel.invokeMethod<String>("getUpdateDirectory");
    if (dir == null || dir.isEmpty) {
      throw StateError("Update directory unavailable");
    }
    final directory = Directory(dir);
    if (!directory.existsSync()) directory.createSync(recursive: true);
    // Keep cache usage bounded: the updates folder only ever holds the APK
    // currently being downloaded and installed.
    for (final entity in directory.listSync()) {
      if (entity is File) {
        try {
          entity.deleteSync();
        } catch (_) {
          // A stale file held open by another process can be retried next time.
        }
      }
    }
    final path = "$dir/mother-india-${latest.versionCode}.apk";
    final partPath = "$path.part";
    final dio = _dio ?? Dio();
    await dio.download(
      latest.apkUrl.toString(),
      partPath,
      deleteOnError: true,
      options: Options(
        followRedirects: true,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(minutes: 10),
        headers: const {"User-Agent": "MotherIndiaFoodShop-Android"},
      ),
      onReceiveProgress: (received, total) {
        onProgress(total > 0 ? (received / total).clamp(0.0, 1.0) : null);
      },
    );
    final part = File(partPath);
    if (!part.existsSync() || part.lengthSync() < 1024) {
      throw StateError("Downloaded update file is empty");
    }
    // Quick sanity check that GitHub answered with an APK (ZIP) and not an
    // error page, before handing it to the package installer.
    final handle = part.openSync();
    try {
      final header = handle.readSync(4);
      if (header.length < 4 || header[0] != 0x50 || header[1] != 0x4B) {
        throw StateError("Downloaded file is not an APK");
      }
    } finally {
      handle.closeSync();
    }
    final target = File(path);
    if (target.existsSync()) target.deleteSync();
    part.renameSync(path);
    final opened = await _channel.invokeMethod<bool>("installApk", {"path": path});
    if (opened != true) {
      throw StateError("Install prompt unavailable");
    }
  }
}

class UnsupportedAppUpdateInstaller implements AppUpdateInstaller {
  const UnsupportedAppUpdateInstaller();

  @override
  Future<AppVersionInfo> installedVersion() async =>
      throw UnsupportedError("App updates are only available on Android");

  @override
  Future<bool> canInstallPackages() async => false;

  @override
  Future<void> openInstallPermissionSettings() async {}

  @override
  Future<void> downloadAndInstall(LatestAppVersion latest, void Function(double? progress) onProgress) async =>
      throw UnsupportedError("App updates are only available on Android");
}

typedef LatestAppFetcher = Future<LatestAppVersion> Function();

/// Owns the update check and sideload-update flow shown in Settings.
class AppUpdateController extends ChangeNotifier {
  AppUpdateController({
    LatestAppFetcher? fetchLatest,
    AppUpdateInstaller? installer,
    Future<bool> Function(Uri uri)? openExternal,
  })  : _fetchLatest = fetchLatest ?? _defaultFetchLatest,
        _installer = installer ?? _defaultInstaller(),
        _openExternal = openExternal ?? _defaultOpenExternal;

  final LatestAppFetcher _fetchLatest;
  final AppUpdateInstaller _installer;
  final Future<bool> Function(Uri uri) _openExternal;

  static Future<LatestAppVersion> _defaultFetchLatest() async {
    final data = await apiClient.get("/app/version");
    return LatestAppVersion.fromJson(data);
  }

  static AppUpdateInstaller _defaultInstaller() =>
      Platform.isAndroid ? AndroidAppUpdateInstaller() : const UnsupportedAppUpdateInstaller();

  static Future<bool> _defaultOpenExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  AppUpdatePhase phase = AppUpdatePhase.idle;
  AppVersionInfo? installed;
  LatestAppVersion? latest;
  bool updating = false;
  double? progress;
  String? notice;
  bool canOpenDownloadPage = false;
  String? errorMessage;

  bool _disposed = false;
  bool _waitingForPermission = false;
  int _generation = 0;

  bool get waitingForPermission => _waitingForPermission;
  bool get isChecking => phase == AppUpdatePhase.checking;
  bool get upToDate => phase == AppUpdatePhase.upToDate;
  bool get updateAvailable => phase == AppUpdatePhase.updateAvailable;
  bool get hasError => phase == AppUpdatePhase.error;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Reads the installed version and compares it with the latest published
  /// release. Installed builds ahead of the published release are up to date.
  Future<void> check() async {
    if (updating) return;
    final generation = ++_generation;
    phase = AppUpdatePhase.checking;
    errorMessage = null;
    notice = null;
    canOpenDownloadPage = false;
    _waitingForPermission = false;
    _notify();
    try {
      final installedVersion = await _installer.installedVersion();
      if (_disposed || generation != _generation) return;
      // Publish the installed version as soon as it is known so pages such as
      // Profile can show it even when the release lookup fails.
      installed = installedVersion;
      _notify();
      final latestVersion = await _fetchLatest();
      if (_disposed || generation != _generation) return;
      latest = latestVersion;
      phase = installedVersion.versionCode >= latestVersion.versionCode
          ? AppUpdatePhase.upToDate
          : AppUpdatePhase.updateAvailable;
    } catch (_) {
      if (_disposed || generation != _generation) return;
      phase = AppUpdatePhase.error;
      errorMessage = "Couldn't check for updates. Check your connection and try again.";
    }
    _notify();
  }

  /// Downloads the latest APK and opens the Android install prompt. When the
  /// phone has not allowed installs from this app yet, the system setting is
  /// opened first and the user can tap Update now again when they return.
  Future<void> update() async {
    final target = latest;
    if (updating || target == null || phase != AppUpdatePhase.updateAvailable) return;
    updating = true;
    progress = null;
    notice = null;
    canOpenDownloadPage = false;
    _notify();
    try {
      final allowed = await _installer.canInstallPackages();
      if (!allowed) {
        _waitingForPermission = true;
        try {
          await _installer.openInstallPermissionSettings();
          notice = "Allow installs from Mother India in the phone settings, then come back to continue.";
        } catch (_) {
          _waitingForPermission = false;
          notice = "Open phone Settings > Apps > Mother India > Install unknown apps, allow it, then tap Update now again.";
        }
        return;
      }
      _waitingForPermission = false;
      await _installer.downloadAndInstall(target, (value) {
        progress = value;
        _notify();
      });
      notice = "Install prompt opened. The update happens in place, so your sign-in and data stay on this phone.";
    } catch (error) {
      debugPrint("App update failed: $error");
      _waitingForPermission = false;
      notice = "Couldn't start the update automatically. Download it in your browser instead.";
      canOpenDownloadPage = true;
    } finally {
      updating = false;
      progress = null;
      _notify();
    }
  }

  /// Continues an update that paused at the system "Install unknown apps"
  /// screen, as soon as the owner returns with permission granted.
  Future<void> onAppResumed() async {
    if (!_waitingForPermission || updating || _disposed || phase != AppUpdatePhase.updateAvailable) return;
    bool allowed;
    try {
      allowed = await _installer.canInstallPackages();
    } catch (_) {
      return;
    }
    if (_disposed || !allowed) return;
    _waitingForPermission = false;
    await update();
  }

  /// Browser fallback for the APK download when the in-app install path fails.
  Future<bool> openDownloadPage() async {
    final target = latest;
    if (target == null) return false;
    var opened = false;
    try {
      opened = await _openExternal(target.apkUrl);
      if (!opened && target.releaseUrl != null) {
        opened = await _openExternal(target.releaseUrl!);
      }
    } catch (_) {
      opened = false;
    }
    notice = opened
        ? "Download the latest APK in your browser, then open it to install the update."
        : "Couldn't open the download page. Try again.";
    _notify();
    return opened;
  }
}
