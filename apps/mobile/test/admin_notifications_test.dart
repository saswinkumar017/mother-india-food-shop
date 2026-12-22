import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/notifications.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/admin_notifications_page.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _FakeBackend implements NotificationBackend {
  @override
  Future<NotificationPage> fetchPage({String? cursor, int limit = 20}) async =>
      const NotificationPage(notifications: [], nextCursor: null);

  @override
  Future<int> fetchUnreadCount() async => 0;

  @override
  Future<MarkReadResult> markRead(String notificationId) async =>
      MarkReadResult(unreadCount: 0, readAt: DateTime.utc(2026, 12, 22));

  @override
  Future<int> markAllRead() async => 0;

  @override
  Future<void> registerDevice({required String deviceId, required String token, required String platform}) async {}

  @override
  Future<void> unregisterDevice(String deviceId) async {}
}

class _FakePush implements PushChannel {
  @override
  final ValueNotifier<bool> available = ValueNotifier(true);

  @override
  final ValueNotifier<bool> permissionGranted = ValueNotifier(false);

  @override
  final ValueNotifier<bool> optedOut = ValueNotifier(false);

  int permissionRequests = 0;
  int registrations = 0;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    permissionGranted.value = true;
    return true;
  }

  @override
  Future<void> registerDevice() async {
    registrations++;
  }

  @override
  Future<void> unregisterDevice() async {}

  @override
  Future<void> setOptedOut(bool value) async {
    optedOut.value = value;
  }
}

void main() {
  group("admin notification composer", () {
    test("one-customer payload omits empty link and keeps the target", () {
      final payload = buildNotificationPayload(
        title: "  Fresh Mysore pak  ",
        body: "  Ready at the counter  ",
        kind: "offer",
        audience: "customer",
        targetUserId: "usr-regular",
        linkScreen: "",
      );
      expect(payload, {
        "title": "Fresh Mysore pak",
        "body": "Ready at the counter",
        "kind": "offer",
        "audience": "customer",
        "targetUserId": "usr-regular",
      });
      expect(payload.containsKey("link"), isFalse);
    });

    test("all-customer payload never sends a target id and keeps a valid link", () {
      final payload = buildNotificationPayload(
        title: "Festival hours",
        body: "Open late this weekend.",
        kind: "festival",
        audience: "all",
        targetUserId: "usr-ignored",
        linkScreen: "offers",
      );
      expect(payload["audience"], "all");
      expect(payload.containsKey("targetUserId"), isFalse);
      expect(payload["link"], {"screen": "offers"});
    });

    test("order and offer links include their required opaque id", () {
      final order = buildNotificationPayload(
        title: "Order ready",
        body: "Pick up at the counter.",
        kind: "announcement",
        audience: "customer",
        targetUserId: "usr-1",
        linkScreen: "order",
        orderId: " ord-123 ",
        offerId: "ignored-offer",
      );
      expect(order["link"], {"screen": "order", "orderId": "ord-123"});

      final offer = buildNotificationPayload(
        title: "Sweet offer",
        body: "10% off today.",
        kind: "offer",
        audience: "customer",
        targetUserId: "usr-1",
        linkScreen: "offer",
        offerId: " ofr-9 ",
      );
      expect(offer["link"], {"screen": "offer", "offerId": "ofr-9"});
    });

    test("validation mirrors required fields and limits", () {
      expect(
        validateNotificationDraft(title: " ", body: "Body", audience: "customer", targetUserId: "usr-1"),
        "Add a title.",
      );
      expect(
        validateNotificationDraft(title: "Title", body: " ", audience: "customer", targetUserId: "usr-1"),
        "Add a message.",
      );
      expect(
        validateNotificationDraft(title: "Title", body: "Body", audience: "customer"),
        "Choose the customer who should receive this.",
      );
      expect(
        validateNotificationDraft(title: "Title", body: "Body", audience: "customer", targetUserId: "usr-1", linkScreen: "order"),
        "Enter the order id for the order link.",
      );
      expect(
        validateNotificationDraft(title: "Title", body: "Body", audience: "customer", targetUserId: "usr-1", linkScreen: "offer"),
        "Enter the offer id for the offer link.",
      );
      expect(
        validateNotificationDraft(
          title: "Title",
          body: "Body",
          audience: "customer",
          targetUserId: "usr-1",
          linkScreen: "offers",
        ),
        isNull,
      );
    });
  });

  testWidgets("admins can turn on shop alerts for customer chat pushes", (tester) async {
    final originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/admin/customers") return _json({"customers": []});
      if (options.path == "/admin/notifications") return _json({"notifications": []});
      return _json({"error": "not_found"});
    });
    addTearDown(() => apiClient.dio.httpClientAdapter = originalAdapter);

    final push = _FakePush();
    final controller = NotificationsController(backend: _FakeBackend(), push: push);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(body: AdminNotificationsPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(push.permissionRequests, 0);
    expect(find.text("Turn on shop alerts"), findsOneWidget);
    expect(find.byKey(const Key("enable-push-alerts")), findsOneWidget);

    await tester.tap(find.byKey(const Key("enable-push-alerts")));
    await tester.pumpAndSettle();

    expect(push.permissionRequests, 1);
    expect(push.registrations, 1);
    expect(find.byKey(const Key("enable-push-alerts")), findsNothing);
    expect(find.text("Phone alerts are on"), findsOneWidget);
    expect(find.text("New customer chat messages can show a banner on this phone."), findsOneWidget);
  });
}
