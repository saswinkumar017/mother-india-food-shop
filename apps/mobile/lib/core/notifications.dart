import "dart:async";

import "package:flutter/foundation.dart";

import "api_client.dart";
import "auth_service.dart";

/// A deep-link target carried by a notification. Values are opaque ids only;
/// customer-visible copy comes from the notification itself.
class NotificationLink {
  const NotificationLink({
    required this.screen,
    this.orderId,
    this.offerId,
    this.campaignId,
    this.customerUid,
  });

  final String screen;
  final String? orderId;
  final String? offerId;
  final String? campaignId;
  final String? customerUid;

  static String? _string(Object? value) => value is String && value.isNotEmpty ? value : null;

  factory NotificationLink.fromMap(Map<String, dynamic> map) => NotificationLink(
        screen: _string(map["screen"]) ?? "notifications",
        orderId: _string(map["orderId"]),
        offerId: _string(map["offerId"]),
        campaignId: _string(map["campaignId"]),
        customerUid: _string(map["customerUid"]),
      );

  Map<String, dynamic> toMap() => {
        "screen": screen,
        if (orderId != null) "orderId": orderId,
        if (offerId != null) "offerId": offerId,
        if (campaignId != null) "campaignId": campaignId,
        if (customerUid != null) "customerUid": customerUid,
      };
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.kind,
    this.link,
    this.createdAt,
    this.read = false,
    this.readAt,
  });

  final String id;
  final String title;
  final String body;
  final String kind;
  final NotificationLink? link;
  final DateTime? createdAt;
  final bool read;
  final DateTime? readAt;

  static String? _string(Object? value) => value is String && value.isNotEmpty ? value : null;
  static DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value) : null;

  factory AppNotification.fromJson(Map<String, dynamic> map) {
    final rawLink = map["link"];
    return AppNotification(
      id: _string(map["id"]) ?? "",
      title: _string(map["title"]) ?? "",
      body: _string(map["body"]) ?? "",
      kind: _string(map["kind"]) ?? "announcement",
      link: rawLink is Map ? NotificationLink.fromMap(rawLink.cast<String, dynamic>()) : null,
      createdAt: _date(map["createdAt"]),
      read: map["read"] == true,
      readAt: _date(map["readAt"]),
    );
  }

  AppNotification copyWith({bool? read, DateTime? readAt}) => AppNotification(
        id: id,
        title: title,
        body: body,
        kind: kind,
        link: link,
        createdAt: createdAt,
        read: read ?? this.read,
        readAt: readAt ?? this.readAt,
      );
}

class NotificationPage {
  const NotificationPage({required this.notifications, required this.nextCursor});

  final List<AppNotification> notifications;
  final String? nextCursor;
}

class MarkReadResult {
  const MarkReadResult({required this.unreadCount, this.readAt});

  final int unreadCount;
  final DateTime? readAt;
}

/// Data boundary for notification center and device registration calls.
/// Widget and controller tests substitute an in-memory implementation.
abstract class NotificationBackend {
  Future<NotificationPage> fetchPage({String? cursor, int limit = 20});
  Future<int> fetchUnreadCount();
  Future<MarkReadResult> markRead(String notificationId);
  Future<int> markAllRead();
  Future<void> registerDevice({required String deviceId, required String token, required String platform});
  Future<void> unregisterDevice(String deviceId);
}

class ApiNotificationBackend implements NotificationBackend {
  @override
  Future<NotificationPage> fetchPage({String? cursor, int limit = 20}) async {
    final query = StringBuffer("/notifications?limit=$limit");
    if (cursor != null && cursor.isNotEmpty) {
      query.write("&cursor=${Uri.encodeQueryComponent(cursor)}");
    }
    final response = await apiClient.get(query.toString());
    final rows = ((response["notifications"] as List?) ?? const [])
        .whereType<Map>()
        .map((row) => AppNotification.fromJson(row.cast<String, dynamic>()))
        .toList();
    final next = response["nextCursor"];
    return NotificationPage(notifications: rows, nextCursor: next is String && next.isNotEmpty ? next : null);
  }

  @override
  Future<int> fetchUnreadCount() async {
    final response = await apiClient.get("/notifications/unread-count");
    return (response["unreadCount"] as num?)?.toInt() ?? 0;
  }

  @override
  Future<MarkReadResult> markRead(String notificationId) async {
    final response = await apiClient.post("/notifications/${Uri.encodeComponent(notificationId)}/read", const {});
    final rawReadAt = response["readAt"];
    return MarkReadResult(
      unreadCount: (response["unreadCount"] as num?)?.toInt() ?? 0,
      readAt: rawReadAt is String ? DateTime.tryParse(rawReadAt) : null,
    );
  }

  @override
  Future<int> markAllRead() async {
    final response = await apiClient.post("/notifications/read-all", const {});
    return (response["unreadCount"] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> registerDevice({required String deviceId, required String token, required String platform}) async {
    await apiClient.post("/devices", {"deviceId": deviceId, "token": token, "platform": platform});
  }

  @override
  Future<void> unregisterDevice(String deviceId) async {
    await apiClient.delete("/devices/${Uri.encodeComponent(deviceId)}");
  }
}

/// Push transport seen by the notification controller. Implemented by the
/// Firebase-backed service and replaceable in tests.
abstract class PushChannel {
  ValueListenable<bool> get available;
  ValueListenable<bool> get permissionGranted;

  /// Persisted in-app choice to stop phone alerts on this device.
  ValueListenable<bool> get optedOut;

  /// Asks the operating system for permission. A refusal must remove any
  /// existing registration for this device.
  Future<bool> requestPermission();

  /// Registers only when push is available, a member is signed in, the OS
  /// permission is granted and the customer has not opted out.
  Future<void> registerDevice();

  /// Removes this device's token (sign-out and opt-out).
  Future<void> unregisterDevice();

  /// Persists the opt-out choice. Opting out also unregisters this device so a
  /// token refresh cannot re-enable alerts behind the customer's back.
  Future<void> setOptedOut(bool value);
}

/// State for the customer notification center: the paged list, unread badge
/// count, read actions and the live push permission banner.
class NotificationsController extends ChangeNotifier {
  NotificationsController({NotificationBackend? backend, PushChannel? push})
      : _backend = backend ?? notificationsBackend,
        _push = push {
    _attachPush();
  }

  final NotificationBackend _backend;
  PushChannel? _push;

  List<AppNotification> items = [];
  int unreadCount = 0;
  String? nextCursor;
  bool loading = false;
  bool loadingMore = false;
  bool hasLoaded = false;
  bool requestingPermission = false;
  bool disablingPush = false;
  String? error;

  int _loadGeneration = 0;
  String? _activeUid;

  bool get hasMore => nextCursor != null;
  bool get pushAvailable => _push?.available.value ?? false;
  bool get permissionGranted => _push?.permissionGranted.value ?? false;
  bool get pushOptedOut => _push?.optedOut.value ?? false;

  /// True only when this device can actually show phone alerts: push works,
  /// the OS permission is granted and the customer has not opted out.
  bool get alertsEnabled => pushAvailable && permissionGranted && !pushOptedOut;

  void _onPushChanged() => notifyListeners();

  void _attachPush() {
    final push = _push;
    if (push == null) return;
    push.available.addListener(_onPushChanged);
    push.permissionGranted.addListener(_onPushChanged);
    push.optedOut.addListener(_onPushChanged);
  }

  void _detachPush() {
    final push = _push;
    if (push == null) return;
    push.available.removeListener(_onPushChanged);
    push.permissionGranted.removeListener(_onPushChanged);
    push.optedOut.removeListener(_onPushChanged);
  }

  /// Connect the push service once it has finished starting up.
  void attachPush(PushChannel? push) {
    _detachPush();
    _push = push;
    _attachPush();
    notifyListeners();
    final user = authService.current.value;
    if (push != null && user != null && user.isMember) {
      unawaited(_registerPushDevice());
    }
  }

  Future<void> _registerPushDevice() async {
    final push = _push;
    if (push == null || push.optedOut.value) return;
    try {
      await push.registerDevice();
    } catch (_) {
      // Registration is retried on the next token refresh or app start.
    }
  }

  /// Called when the app returns to the foreground: refresh the badge and make
  /// sure a rotated FCM token is registered.
  void onAppResumed() {
    final user = authService.current.value;
    if (user == null || !user.isMember) return;
    unawaited(refreshUnread());
    if ((_push?.available.value ?? false) && !(_push?.optedOut.value ?? true)) {
      unawaited(_registerPushDevice());
    }
  }

  /// Follow auth changes in the running app: signing in loads the badge and
  /// registers this device; signing out clears the badge. Widget tests create
  /// their own controller and never call this.
  void bindAuth() {
    authService.current.removeListener(_onAuthChanged);
    authService.current.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  void _onAuthChanged() {
    final user = authService.current.value;
    if (user == null || !user.isMember) {
      if (_activeUid != null) {
        _activeUid = null;
        reset();
      }
      return;
    }
    if (_activeUid == user.uid) return;
    _activeUid = user.uid;
    reset();
    unawaited(_afterSignIn());
  }

  Future<void> _afterSignIn() async {
    await refreshUnread();
    await _registerPushDevice();
  }

  void reset() {
    _loadGeneration += 1;
    items = [];
    unreadCount = 0;
    nextCursor = null;
    loading = false;
    loadingMore = false;
    hasLoaded = false;
    requestingPermission = false;
    disablingPush = false;
    error = null;
    notifyListeners();
  }

  Future<void> refreshUnread() async {
    final generation = _loadGeneration;
    try {
      final count = await _backend.fetchUnreadCount();
      if (generation != _loadGeneration) return;
      if (count != unreadCount) {
        unreadCount = count < 0 ? 0 : count;
        notifyListeners();
      }
    } catch (_) {
      // Keep the last known badge when the counter is unreachable.
    }
  }

  Future<void> loadFirst() async {
    final generation = ++_loadGeneration;
    loading = true;
    error = null;
    notifyListeners();
    try {
      // The page and unread badge come from separate endpoints; fetch both
      // together so opening the notification center waits for one round trip.
      final results = await Future.wait<Object>(
        [
          _backend.fetchPage(limit: 20),
          _backend.fetchUnreadCount(),
        ],
        eagerError: true,
      );
      if (generation != _loadGeneration) return;
      final page = results[0] as NotificationPage;
      final unread = results[1] as int;
      items = List<AppNotification>.from(page.notifications);
      nextCursor = page.nextCursor;
      unreadCount = unread < 0 ? 0 : unread;
      hasLoaded = true;
    } catch (failure) {
      if (generation != _loadGeneration) return;
      error = apiErrorMessage(failure);
    } finally {
      if (generation == _loadGeneration) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final cursor = nextCursor;
    if (cursor == null || loading || loadingMore) return;
    final generation = _loadGeneration;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _backend.fetchPage(cursor: cursor, limit: 20);
      if (generation != _loadGeneration) return;
      final known = items.map((item) => item.id).toSet();
      items = [
        ...items,
        ...page.notifications.where((item) => known.add(item.id)),
      ];
      nextCursor = page.nextCursor;
    } catch (_) {
      // Keep the cursor so the footer button can retry.
    } finally {
      if (generation == _loadGeneration) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Marks one notification read. Safe to call repeatedly; the server returns
  /// the authoritative unread count and preserves the original read time.
  Future<bool> markRead(String notificationId) async {
    if (notificationId.isEmpty) return false;
    try {
      final result = await _backend.markRead(notificationId);
      unreadCount = result.unreadCount < 0 ? 0 : result.unreadCount;
      final index = items.indexWhere((item) => item.id == notificationId);
      if (index >= 0 && !items[index].read) {
        final copy = List<AppNotification>.from(items);
        copy[index] = items[index].copyWith(read: true, readAt: result.readAt ?? DateTime.now());
        items = copy;
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> markNotificationRead(AppNotification notification) {
    if (notification.read) return Future.value(true);
    return markRead(notification.id);
  }

  Future<bool> markAllRead() async {
    try {
      final count = await _backend.markAllRead();
      unreadCount = count < 0 ? 0 : count;
      final now = DateTime.now();
      items = [
        for (final item in items)
          if (item.read) item else item.copyWith(read: true, readAt: item.readAt ?? now),
      ];
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPushPermission() async {
    final push = _push;
    if (push == null) return false;
    requestingPermission = true;
    notifyListeners();
    try {
      final granted = await push.requestPermission();
      if (granted) {
        try {
          await push.setOptedOut(false);
        } catch (_) {
          // Continue: the push transport still checks persisted state.
        }
        try {
          await push.registerDevice();
        } catch (_) {
          // The token will be retried on the next refresh or app start.
        }
      }
      return granted;
    } catch (_) {
      return false;
    } finally {
      requestingPermission = false;
      notifyListeners();
    }
  }

  /// Explicit in-app opt-out: persists the choice and removes this device so
  /// token refreshes and app resumes do not register it again.
  Future<bool> disablePushAlerts() async {
    final push = _push;
    if (push == null) return false;
    disablingPush = true;
    notifyListeners();
    try {
      await push.setOptedOut(true);
      return true;
    } catch (_) {
      return false;
    } finally {
      disablingPush = false;
      notifyListeners();
    }
  }
}

final NotificationBackend notificationsBackend = ApiNotificationBackend();
final notificationsController = NotificationsController();
