import "dart:async";
import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:firebase_messaging/firebase_messaging.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/notifications.dart";
import "package:mother_india_mobile/core/push_service.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _FakeBackend implements NotificationBackend {
  final List<Map<String, String>> registered = [];
  final List<String> unregistered = [];

  @override
  Future<int> fetchUnreadCount() async => 0;

  @override
  Future<NotificationPage> fetchPage({String? cursor, int limit = 20}) async =>
      const NotificationPage(notifications: [], nextCursor: null);

  @override
  Future<MarkReadResult> markRead(String id) async => const MarkReadResult(unreadCount: 0);

  @override
  Future<int> markAllRead() async => 0;

  @override
  Future<void> registerDevice({required String deviceId, required String token, required String platform}) async {
    registered.add({"deviceId": deviceId, "token": token, "platform": platform});
  }

  @override
  Future<void> unregisterDevice(String deviceId) async {
    unregistered.add(deviceId);
  }
}

class _FakeGateway implements PushGateway {
  bool configured = true;
  AuthorizationStatus settings = AuthorizationStatus.authorized;
  AuthorizationStatus requestResult = AuthorizationStatus.authorized;
  String? token = "fcm-token-abcdefgh";
  PushIncoming? initial;
  bool permissionRequested = false;

  int initCalls = 0;
  int tokenReads = 0;
  int tokenDeletes = 0;
  int permissionRequests = 0;
  final List<PushIncoming> banners = [];
  void Function(Map<String, dynamic> data)? localTap;

  final StreamController<String> tokenRefresh = StreamController<String>.broadcast();
  final StreamController<PushIncoming> messages = StreamController<PushIncoming>.broadcast();
  final StreamController<PushIncoming> opened = StreamController<PushIncoming>.broadcast();

  @override
  Future<bool> init() async {
    initCalls++;
    return configured;
  }

  @override
  Future<AuthorizationStatus> notificationSettings() async => settings;

  @override
  Future<AuthorizationStatus> requestPermission() async {
    permissionRequested = true;
    permissionRequests++;
    return requestResult;
  }

  @override
  Future<String?> getToken() async {
    tokenReads++;
    return token;
  }

  @override
  Future<void> deleteToken() async {
    tokenDeletes++;
    token = null;
  }

  @override
  Stream<String> get onTokenRefresh => tokenRefresh.stream;

  @override
  Stream<PushIncoming> get onMessage => messages.stream;

  @override
  Stream<PushIncoming> get onMessageOpened => opened.stream;

  @override
  Future<PushIncoming?> getInitialMessage() async => initial;

  @override
  void setLocalTapHandler(void Function(Map<String, dynamic> data) handler) {
    localTap = handler;
  }

  @override
  Future<void> showLocalBanner(PushIncoming message) async {
    banners.add(message);
  }
}

Map<String, dynamic> _liveCampaign() => {
      "id": "camp-christmas",
      "name": "Christmas at the counter",
      "slug": "christmas-at-the-counter",
      "status": "published",
      "startsAt": DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      "endsAt": DateTime.now().add(const Duration(days: 10)).toUtc().toIso8601String(),
      "theme": {"primary": "#0B3D2E", "accent": "#D4AF37", "surface": "#14503C", "onSurface": "#FBF3E3"},
      "hero": {
        "title": "Christmas at the counter",
        "subtitle": "Cakes, cookies and gift boxes",
        "imageUrl": "",
        "ctaLabel": "See the menu",
        "ctaHref": "/menu",
      },
      "sections": const [],
      "discountPercent": 10,
      "discountProductIds": const [],
      "discountCategoryIds": const [],
      "version": 1,
      "updatedAt": DateTime.now().toUtc().toIso8601String(),
    };

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail("condition was not met in time");
}

void main() {
  late HttpClientAdapter originalAdapter;
  late _FakeBackend backend;
  late _FakeGateway gateway;
  var campaignRequests = 0;
  var priceRequests = 0;

  AuthUser member() => const AuthUser(
        uid: "user-1",
        email: "customer@example.com",
        name: "Customer",
        token: "token-1",
        role: "regular",
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    publicContentRevision.value = 0;
    authService.current.value = member();
    backend = _FakeBackend();
    gateway = _FakeGateway();
    campaignRequests = 0;
    priceRequests = 0;
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/content/campaign") {
        campaignRequests++;
        return _json({"payload": _liveCampaign()});
      }
      if (options.path == "/prices") {
        priceRequests++;
        return _json({
          "prices": {
            "p-1": {"pricePaise": 9000, "offerId": null, "campaignId": "camp-christmas"},
          },
        });
      }
      return _json({"error": "not_found"}, status: 404);
    });
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    authService.current.value = null;
    contentRepository.reset();
    gateway.tokenRefresh.close();
    gateway.messages.close();
    gateway.opened.close();
  });

  test("registerDevice refuses to register without permission", () async {
    gateway.settings = AuthorizationStatus.denied;
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();

    expect(service.available.value, isTrue);
    expect(service.permissionGranted.value, isFalse);

    await service.registerDevice();

    expect(gateway.tokenReads, 0);
    expect(backend.registered, isEmpty);
  });

  test("a permission refusal unregisters any existing device token", () async {
    SharedPreferences.setMockInitialValues({pushOptedOutPref: false, "push_device_id": "device-1"});
    gateway.settings = AuthorizationStatus.denied;
    gateway.requestResult = AuthorizationStatus.denied;
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();

    final granted = await service.requestPermission();

    expect(granted, isFalse);
    expect(gateway.permissionRequests, 1);
    expect(service.permissionGranted.value, isFalse);
    expect(backend.unregistered, ["device-1"]);
    expect(gateway.tokenDeletes, 1);
  });

  test("opted-out devices load the pref, ignore token refresh and stay unregistered after restart", () async {
    SharedPreferences.setMockInitialValues({pushOptedOutPref: true, "push_device_id": "device-1"});
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();

    expect(service.available.value, isTrue);
    expect(service.optedOut.value, isTrue);
    expect(service.permissionGranted.value, isTrue);

    gateway.tokenRefresh.add("fcm-token-rotated");
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await service.registerDevice();

    expect(gateway.tokenReads, 0);
    expect(backend.registered, isEmpty);

    await service.setOptedOut(false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(pushOptedOutPref), isFalse);
    expect(service.optedOut.value, isFalse);

    await service.registerDevice();
    expect(backend.registered, hasLength(1));
    expect(backend.registered.single["token"], "fcm-token-abcdefgh");
    expect(backend.registered.single["platform"], "android");
  });

  test("opt-out persists, unregisters the device and blocks registration after a restart", () async {
    SharedPreferences.setMockInitialValues({"push_device_id": "device-1"});
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();
    await service.registerDevice();
    expect(backend.registered, hasLength(1));

    await service.setOptedOut(true);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(pushOptedOutPref), isTrue);
    expect(service.optedOut.value, isTrue);
    expect(backend.unregistered, ["device-1"]);
    expect(gateway.tokenDeletes, 1);

    final backendAfterRestart = _FakeBackend();
    final gatewayAfterRestart = _FakeGateway();
    final restarted = PushService(backend: backendAfterRestart, gateway: gatewayAfterRestart);
    await restarted.init();
    await restarted.registerDevice();

    expect(restarted.optedOut.value, isTrue);
    expect(backendAfterRestart.registered, isEmpty);
    expect(gatewayAfterRestart.tokenReads, 0);
    await gatewayAfterRestart.tokenRefresh.close();
    await gatewayAfterRestart.messages.close();
    await gatewayAfterRestart.opened.close();
  });

  test("token refresh registers only when permission is granted and not opted out", () async {
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();
    expect(service.permissionGranted.value, isTrue);
    expect(service.optedOut.value, isFalse);

    gateway.tokenRefresh.add("fcm-token-rotated");
    await _waitFor(() => backend.registered.isNotEmpty);

    expect(backend.registered.single["token"], "fcm-token-rotated");

    // Revoking permission in system settings blocks the next rotation.
    gateway.settings = AuthorizationStatus.denied;
    gateway.tokenRefresh.add("fcm-token-rotated-2");
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(backend.registered, hasLength(1));
    expect(service.permissionGranted.value, isFalse);
  });

  test("a foreground push receipt refreshes campaign and prices and shows a banner", () async {
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();

    gateway.messages.add(
      const PushIncoming(
        data: {"screen": "campaign", "campaignId": "camp-christmas", "notificationId": "cmp-1"},
        title: "Christmas at the counter",
        body: "10% off today",
      ),
    );

    await _waitFor(() => campaignRequests == 1 && priceRequests == 1 && publicContentRevision.value == 1);
    await _waitFor(() => gateway.banners.length == 1);
    expect(gateway.banners.single.title, "Christmas at the counter");
    expect(gateway.banners.single.data["campaignId"], "camp-christmas");
    expect(publicContentRevision.value, 1);
  });

  test("a push tap parses the campaign link, refreshes content and routes it", () async {
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();
    NotificationLink? openedLink;
    String? openedNotification;
    service.setOpenLinkHandler((link, {notificationId}) {
      openedLink = link;
      openedNotification = notificationId;
    });

    gateway.opened.add(
      const PushIncoming(data: {
        "screen": "campaign",
        "campaignId": "camp-christmas",
        "notificationId": "cmp-1",
      }),
    );

    await _waitFor(() => openedLink != null);
    expect(openedLink?.screen, "campaign");
    expect(openedLink?.campaignId, "camp-christmas");
    expect(openedNotification, "cmp-1");

    await _waitFor(() => campaignRequests == 1 && priceRequests == 1 && publicContentRevision.value == 1);
    expect(publicContentRevision.value, 1);
  });

  test("local banner taps use the same refresh and link handling", () async {
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();
    NotificationLink? openedLink;
    service.setOpenLinkHandler((link, {notificationId}) => openedLink = link);

    gateway.localTap?.call({
      "screen": "campaign",
      "campaignId": "camp-christmas",
      "notificationId": "cmp-2",
    });

    await _waitFor(() => openedLink != null);
    expect(openedLink?.campaignId, "camp-christmas");
    await _waitFor(() => campaignRequests == 1 && priceRequests == 1 && publicContentRevision.value == 1);
    expect(publicContentRevision.value, 1);
  });

  test("a chat push tap parses the customer uid and message id", () async {
    final service = PushService(backend: backend, gateway: gateway);
    await service.init();
    NotificationLink? openedLink;
    String? openedNotification;
    service.setOpenLinkHandler((link, {notificationId}) {
      openedLink = link;
      openedNotification = notificationId;
    });

    gateway.opened.add(
      const PushIncoming(data: {
        "screen": "chat",
        "customerUid": "dev-regular-a",
        "notificationId": "msg-1",
        "kind": "chat",
      }),
    );

    await _waitFor(() => openedLink != null);
    expect(openedLink?.screen, "chat");
    expect(openedLink?.customerUid, "dev-regular-a");
    expect(openedNotification, "msg-1");
  });
}
