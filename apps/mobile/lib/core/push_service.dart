import "dart:async";
import "dart:convert";
import "dart:io" show Platform;

import "package:dio/dio.dart" show DioException;
import "package:firebase_messaging/firebase_messaging.dart";
import "package:flutter/foundation.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";
import "package:shared_preferences/shared_preferences.dart";

import "api_client.dart" show newIdempotencyKey;
import "auth_service.dart";
import "content_repository.dart";
import "firebase_config.dart";
import "notifications.dart";

const pushChannelId = "mother_india_notifications";
const pushChannelName = "Shop notifications";
const pushChannelDescription = "Offers, festival notices and order updates from Mother India.";

/// Persisted when the customer turns phone alerts off in the app.
const pushOptedOutPref = "push_opted_out";

/// Runs in a background isolate when a data-only message arrives. Our pushes
/// include an FCM notification block, so Android displays the tray notification
/// itself; this handler only guarantees Firebase is ready for the data payload.
@pragma("vm:entry-point")
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await initFirebase();
  } catch (_) {
    // Nothing else is required for a notification-payload message.
  }
}

typedef NotificationOpenHandler = void Function(NotificationLink link, {String? notificationId});

/// One incoming push as seen by the service: the title/body for the foreground
/// banner plus the opaque routing data map.
class PushIncoming {
  const PushIncoming({required this.data, this.title = "", this.body = ""});

  final Map<String, dynamic> data;
  final String title;
  final String body;
}

/// Thin seam over Firebase Messaging and local notifications so registration
/// guards, opt-out and link handling can be tested without a Firebase project.
abstract class PushGateway {
  /// Initializes the messaging SDK. Returns false when Firebase is not
  /// configured for this build.
  Future<bool> init();
  Future<AuthorizationStatus> notificationSettings();
  Future<AuthorizationStatus> requestPermission();
  Future<String?> getToken();
  Future<void> deleteToken();
  Stream<String> get onTokenRefresh;
  Stream<PushIncoming> get onMessage;
  Stream<PushIncoming> get onMessageOpened;
  Future<PushIncoming?> getInitialMessage();
  void setLocalTapHandler(void Function(Map<String, dynamic> data) handler);
  Future<void> showLocalBanner(PushIncoming message);
}

/// Default gateway backed by Firebase Cloud Messaging and local notifications.
class FirebasePushGateway implements PushGateway {
  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _localReady = false;
  void Function(Map<String, dynamic> data)? _onLocalTap;

  @override
  Future<bool> init() async {
    await initFirebase();
    if (!hasFirebaseConfig) return false;
    final messaging = FirebaseMessaging.instance;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await _initLocalNotifications();
    try {
      await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
    } catch (_) {
      // iOS presentation options are unverified; Android uses local banners.
    }
    return true;
  }

  Future<void> _initLocalNotifications() async {
    const android = AndroidInitializationSettings("ic_stat_notification");
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: darwin);
    try {
      await _local.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload == null || payload.isEmpty) return;
          try {
            final data = (jsonDecode(payload) as Map).cast<String, dynamic>();
            _onLocalTap?.call(data);
          } catch (_) {
            // Ignore malformed local payloads.
          }
        },
      );
      final androidPlugin = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            pushChannelId,
            pushChannelName,
            description: pushChannelDescription,
            importance: Importance.high,
          ),
        );
      }
      _localReady = true;
    } catch (_) {
      // A missing notification icon or platform must not break the app.
    }
  }

  @override
  Future<AuthorizationStatus> notificationSettings() async =>
      (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;

  @override
  Future<AuthorizationStatus> requestPermission() async =>
      (await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true)).authorizationStatus;

  @override
  Future<String?> getToken() => FirebaseMessaging.instance.getToken();

  @override
  Future<void> deleteToken() async {
    await FirebaseMessaging.instance.deleteToken();
  }

  @override
  Stream<String> get onTokenRefresh => FirebaseMessaging.instance.onTokenRefresh;

  PushIncoming _incoming(RemoteMessage message) => PushIncoming(
        data: Map<String, dynamic>.from(message.data),
        title: message.notification?.title ?? "",
        body: message.notification?.body ?? "",
      );

  @override
  Stream<PushIncoming> get onMessage => FirebaseMessaging.onMessage.map(_incoming);

  @override
  Stream<PushIncoming> get onMessageOpened => FirebaseMessaging.onMessageOpenedApp.map(_incoming);

  @override
  Future<PushIncoming?> getInitialMessage() async {
    final message = await FirebaseMessaging.instance.getInitialMessage();
    return message == null ? null : _incoming(message);
  }

  @override
  void setLocalTapHandler(void Function(Map<String, dynamic> data) handler) {
    _onLocalTap = handler;
  }

  @override
  Future<void> showLocalBanner(PushIncoming message) async {
    if (!_localReady || !Platform.isAndroid) return;
    final title = message.title;
    final body = message.body;
    if (title.isEmpty && body.isEmpty) return;
    final payload = jsonEncode({
      ...message.data,
      if (title.isNotEmpty) "title": title,
      if (body.isNotEmpty) "body": body,
    });
    try {
      await _local.show(
        id: DateTime.now().millisecondsSinceEpoch.remainder(0x7fffffff),
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            pushChannelId,
            pushChannelName,
            channelDescription: pushChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: payload,
      );
    } catch (_) {
      // Foreground display is best effort; the notification is also in-app.
    }
  }
}

/// Firebase Cloud Messaging transport for the notification center.
///
/// Tokens are treated as secrets: they are sent only to our `/devices`
/// endpoint, never logged and never stored in plain preferences.
class PushService implements PushChannel {
  PushService({NotificationBackend? backend, PushGateway? gateway})
      : _backend = backend ?? notificationsBackend,
        _gateway = gateway ?? FirebasePushGateway();

  final NotificationBackend _backend;
  final PushGateway _gateway;

  @override
  final ValueNotifier<bool> available = ValueNotifier(false);

  @override
  final ValueNotifier<bool> permissionGranted = ValueNotifier(false);

  @override
  final ValueNotifier<bool> optedOut = ValueNotifier(false);

  bool _started = false;
  String? _deviceId;
  NotificationOpenHandler? _openHandler;
  NotificationLink? _pendingLink;
  String? _pendingNotificationId;
  bool _hasPending = false;

  /// Called once at startup after auth is restored. Missing Firebase config is
  /// not fatal: in-app notifications keep working without push.
  Future<void> init() async {
    if (_started) return;
    _started = true;
    await _loadOptOutPref();
    final configured = await _gateway.init();
    if (!configured) {
      debugPrint("Push disabled: Firebase is not configured for this build.");
      return;
    }
    _gateway.setLocalTapHandler(_handleData);
    _gateway.onTokenRefresh.listen((token) {
      // A rotated token replaces the old row for this device.
      unawaited(_registerToken(token));
    });
    _gateway.onMessage.listen((message) {
      unawaited(_showForegroundBanner(message));
      unawaited(notificationsController.refreshUnread());
      // A campaign push can be the first signal that the campaign or its
      // prices changed, even while the app is open.
      unawaited(refreshPublicContentAfterPush());
    });
    _gateway.onMessageOpened.listen(_handleOpenedMessage);
    try {
      final settings = await _gateway.notificationSettings();
      permissionGranted.value = _isGranted(settings);
    } catch (_) {
      // Keep the conservative false default.
    }
    try {
      final initial = await _gateway.getInitialMessage();
      if (initial != null) _handleOpenedMessage(initial);
    } catch (_) {
      // No launch notification.
    }
    available.value = true;
  }

  void setOpenLinkHandler(NotificationOpenHandler handler) {
    _openHandler = handler;
    if (_hasPending) {
      final link = _pendingLink;
      final id = _pendingNotificationId;
      _hasPending = false;
      _pendingLink = null;
      _pendingNotificationId = null;
      if (link != null) handler(link, notificationId: id);
    }
  }

  bool _isGranted(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized || status == AuthorizationStatus.provisional;

  @override
  Future<bool> requestPermission() async {
    if (!available.value) return false;
    bool granted;
    try {
      granted = _isGranted(await _gateway.requestPermission());
    } catch (_) {
      granted = await _refreshPermissionState();
    }
    permissionGranted.value = granted;
    if (!granted) {
      // A refusal (or a revoked system permission) must not leave an old
      // registration behind.
      await unregisterDevice();
    }
    return granted;
  }

  Future<void> _loadOptOutPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      optedOut.value = prefs.getBool(pushOptedOutPref) ?? false;
    } catch (_) {
      // Keep the in-memory default when preferences are unavailable.
    }
  }

  Future<bool> _readOptOutPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getBool(pushOptedOutPref) ?? false;
      if (optedOut.value != value) optedOut.value = value;
      return value;
    } catch (_) {
      return optedOut.value;
    }
  }

  Future<bool> _refreshPermissionState() async {
    try {
      final granted = _isGranted(await _gateway.notificationSettings());
      permissionGranted.value = granted;
      return granted;
    } catch (_) {
      return permissionGranted.value;
    }
  }

  Future<String> _ensureDeviceId() async {
    if (_deviceId != null) return _deviceId!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString("push_device_id");
    if (id == null || id.isEmpty) {
      id = newIdempotencyKey();
      await prefs.setString("push_device_id", id);
    }
    _deviceId = id;
    return id;
  }

  String get _platform => Platform.isIOS ? "ios" : "android";

  /// Reads the FCM token for the signed-in customer and stores it against this
  /// install's stable device id. No permission prompt happens here; permission
  /// is requested later from the notification center when the customer chooses.
  /// Refused permission and the in-app opt-out never register a device.
  @override
  Future<void> registerDevice() async {
    if (!available.value) return;
    final user = authService.current.value;
    if (user == null || !user.isMember) return;
    if (await _readOptOutPref()) return;
    if (!await _refreshPermissionState()) return;
    String? token;
    try {
      token = await _gateway.getToken();
    } catch (_) {
      debugPrint("Push registration skipped: device token unavailable.");
      return;
    }
    if (token == null || token.isEmpty) return;
    await _registerToken(token);
  }

  Future<void> _registerToken(String token) async {
    final user = authService.current.value;
    if (user == null || !user.isMember) return;
    if (await _readOptOutPref()) return;
    if (!await _refreshPermissionState()) return;
    try {
      final deviceId = await _ensureDeviceId();
      await _backend.registerDevice(deviceId: deviceId, token: token, platform: _platform);
    } catch (error) {
      final status = error is DioException ? error.response?.statusCode : null;
      debugPrint("Push registration failed${status == null ? "" : " ($status)"}.");
    }
  }

  /// Removes this device from the signed-in account. Called before the session
  /// token is cleared so the API can authorize the removal.
  @override
  Future<void> unregisterDevice() async {
    try {
      final deviceId = await _ensureDeviceId();
      await _backend.unregisterDevice(deviceId);
    } catch (error) {
      final status = error is DioException ? error.response?.statusCode : null;
      debugPrint("Push unregister failed${status == null ? "" : " ($status)"}.");
    }
    if (available.value) {
      try {
        await _gateway.deleteToken();
      } catch (_) {
        // The server row is already gone; token cleanup is best effort.
      }
    }
  }

  @override
  Future<void> setOptedOut(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(pushOptedOutPref, value);
    } catch (_) {
      // Keep the in-memory choice even when preferences are unavailable.
    }
    optedOut.value = value;
    if (value) {
      await unregisterDevice();
    }
  }

  Future<void> _showForegroundBanner(PushIncoming message) async {
    try {
      await _gateway.showLocalBanner(message);
    } catch (_) {
      // Foreground display is best effort; the notification is also in-app.
    }
  }

  void _handleOpenedMessage(PushIncoming message) {
    _handleData(message.data);
  }

  void _handleData(Map<String, dynamic> data) {
    // A tap is a fresh hint that the campaign or its prices may have changed
    // since the last poll; refresh latest campaign + prices in the background.
    unawaited(refreshPublicContentAfterPush());
    final rawScreen = data["screen"];
    final rawOrder = data["orderId"];
    final rawOffer = data["offerId"];
    final rawCampaign = data["campaignId"];
    final rawCustomer = data["customerUid"];
    final rawId = data["notificationId"];
    final link = NotificationLink(
      screen: rawScreen is String && rawScreen.isNotEmpty ? rawScreen : "notifications",
      orderId: rawOrder is String && rawOrder.isNotEmpty ? rawOrder : null,
      offerId: rawOffer is String && rawOffer.isNotEmpty ? rawOffer : null,
      campaignId: rawCampaign is String && rawCampaign.isNotEmpty ? rawCampaign : null,
      customerUid: rawCustomer is String && rawCustomer.isNotEmpty ? rawCustomer : null,
    );
    final notificationId = rawId is String && rawId.isNotEmpty ? rawId : null;
    final handler = _openHandler;
    if (handler == null) {
      _pendingLink = link;
      _pendingNotificationId = notificationId;
      _hasPending = true;
      return;
    }
    handler(link, notificationId: notificationId);
  }
}

final PushService pushService = PushService();
