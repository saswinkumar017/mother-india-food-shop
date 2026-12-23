import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/notifications.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/customer/notifications_page.dart";

class _FakeBackend implements NotificationBackend {
  _FakeBackend({
    List<AppNotification> notifications = const [],
    this.unreadCount = 0,
    Map<String, NotificationPage>? pages,
  })  : items = List<AppNotification>.from(notifications),
        pages = pages ?? const {};

  List<AppNotification> items;
  int unreadCount;
  final Map<String, NotificationPage> pages;
  final List<String> markedIds = [];
  final List<String?> pageCursors = [];
  int markAllCalls = 0;
  int unreadFetches = 0;

  @override
  Future<NotificationPage> fetchPage({String? cursor, int limit = 20}) async {
    pageCursors.add(cursor);
    if (pages.isNotEmpty) {
      final page = pages[cursor ?? ""];
      return page ?? const NotificationPage(notifications: [], nextCursor: null);
    }
    return NotificationPage(notifications: List<AppNotification>.from(items), nextCursor: null);
  }

  @override
  Future<int> fetchUnreadCount() async {
    unreadFetches++;
    return unreadCount;
  }

  @override
  Future<MarkReadResult> markRead(String notificationId) async {
    markedIds.add(notificationId);
    final index = items.indexWhere((item) => item.id == notificationId);
    if (index >= 0 && !items[index].read) {
      items[index] = items[index].copyWith(read: true, readAt: DateTime.utc(2026, 12, 19, 10));
      if (unreadCount > 0) unreadCount--;
    }
    return MarkReadResult(unreadCount: unreadCount, readAt: DateTime.utc(2026, 12, 19, 10));
  }

  @override
  Future<int> markAllRead() async {
    markAllCalls++;
    items = [
      for (final item in items)
        if (item.read) item else item.copyWith(read: true, readAt: DateTime.utc(2026, 12, 19, 10)),
    ];
    unreadCount = 0;
    return 0;
  }

  @override
  Future<void> registerDevice({required String deviceId, required String token, required String platform}) async {}

  @override
  Future<void> unregisterDevice(String deviceId) async {}
}

class _GatedBackend extends _FakeBackend {
  _GatedBackend({required this.page, required this.unread});

  final Future<NotificationPage> page;
  final Future<int> unread;
  bool unreadStarted = false;

  @override
  Future<NotificationPage> fetchPage({String? cursor, int limit = 20}) => page;

  @override
  Future<int> fetchUnreadCount() {
    unreadStarted = true;
    return unread;
  }
}

class _FakePush implements PushChannel {
  _FakePush({
    bool available = true,
    bool permissionGranted = false,
    bool optedOut = false,
    this.grant = true,
  })  : available = ValueNotifier(available),
        permissionGranted = ValueNotifier(permissionGranted),
        optedOut = ValueNotifier(optedOut);

  @override
  final ValueNotifier<bool> available;

  @override
  final ValueNotifier<bool> permissionGranted;

  @override
  final ValueNotifier<bool> optedOut;

  int permissionRequests = 0;
  int registrations = 0;
  int unregistrations = 0;
  bool grant;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    if (grant) {
      permissionGranted.value = true;
    } else {
      permissionGranted.value = false;
      unregistrations++;
    }
    return grant;
  }

  @override
  Future<void> registerDevice() async {
    registrations++;
  }

  @override
  Future<void> unregisterDevice() async {
    unregistrations++;
  }

  @override
  Future<void> setOptedOut(bool value) async {
    optedOut.value = value;
    if (value) unregistrations++;
  }
}

AppNotification _notification({
  required String id,
  required String title,
  String body = "Body copy",
  String kind = "announcement",
  bool read = false,
  NotificationLink? link,
}) {
  return AppNotification(
    id: id,
    title: title,
    body: body,
    kind: kind,
    read: read,
    createdAt: DateTime.utc(2026, 12, 18, 9),
    link: link,
  );
}

Widget _app(Widget home) => MaterialApp(theme: appTheme, home: home);

void main() {
  test("the first page and unread count load in parallel", () async {
    final pageCompleter = Completer<NotificationPage>();
    final unreadCompleter = Completer<int>();
    final backend = _GatedBackend(page: pageCompleter.future, unread: unreadCompleter.future);
    final controller = NotificationsController(backend: backend);

    final loading = controller.loadFirst();
    await Future<void>.delayed(Duration.zero);
    expect(backend.unreadStarted, isTrue);
    expect(controller.loading, isTrue);

    pageCompleter.complete(
      NotificationPage(
        notifications: [_notification(id: "n1", title: "Ready")],
        nextCursor: "cursor-1",
      ),
    );
    unreadCompleter.complete(2);
    await loading;

    expect(controller.loading, isFalse);
    expect(controller.hasLoaded, isTrue);
    expect(controller.items.single.title, "Ready");
    expect(controller.nextCursor, "cursor-1");
    expect(controller.unreadCount, 2);
  });

  testWidgets("the bell badge shows the unread count and hides at zero", (tester) async {
    final backend = _FakeBackend(
      notifications: [
        _notification(id: "n1", title: "One"),
        _notification(id: "n2", title: "Two"),
      ],
      unreadCount: 3,
    );
    final controller = NotificationsController(backend: backend);
    await controller.refreshUnread();
    var taps = 0;

    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Center(
            child: NotificationBell(controller: controller, onTap: () => taps++),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key("notification-bell-badge")), findsOneWidget);
    expect(find.text("3"), findsOneWidget);

    await tester.tap(find.byTooltip("Notifications"));
    await tester.pump();
    expect(taps, 1);

    await controller.markAllRead();
    await tester.pump();
    expect(find.byKey(const Key("notification-bell-badge")), findsNothing);
    expect(find.text("3"), findsNothing);
  });

  testWidgets("large unread counts are capped on the badge", (tester) async {
    final backend = _FakeBackend(unreadCount: 130);
    final controller = NotificationsController(backend: backend);
    await controller.refreshUnread();

    await tester.pumpWidget(
      _app(Scaffold(body: NotificationBell(controller: controller, onTap: () {}))),
    );
    await tester.pump();

    expect(find.text("99+"), findsOneWidget);
  });

  testWidgets("the list marks one notification read on open and all on request", (tester) async {
    final backend = _FakeBackend(
      notifications: [
        _notification(
          id: "n1",
          title: "Festival sweets",
          body: "Laddu boxes are ready",
          kind: "festival",
          link: const NotificationLink(screen: "offer", offerId: "o-1"),
        ),
        _notification(id: "n2", title: "Counter closed", body: "Closing early today"),
        _notification(id: "n3", title: "Old offer", kind: "offer", read: true),
      ],
      unreadCount: 2,
    );
    final controller = NotificationsController(backend: backend);
    NotificationLink? opened;

    await tester.pumpWidget(
      _app(NotificationsPage(controller: controller, onOpenLink: (link) => opened = link)),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text("Festival sweets"), findsOneWidget);
    expect(find.text("Laddu boxes are ready"), findsOneWidget);
    expect(find.byKey(const ValueKey("notification-unread-n1")), findsOneWidget);
    expect(find.byKey(const ValueKey("notification-unread-n2")), findsOneWidget);
    expect(find.byKey(const ValueKey("notification-unread-n3")), findsNothing);
    expect(find.byKey(const Key("notifications-mark-all-read")), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("notification-tile-n1")));
    await tester.pump();
    await tester.pump();

    expect(backend.markedIds, ["n1"]);
    expect(opened?.screen, "offer");
    expect(opened?.offerId, "o-1");
    expect(controller.unreadCount, 1);
    expect(find.byKey(const ValueKey("notification-unread-n1")), findsNothing);
    expect(find.byKey(const ValueKey("notification-unread-n2")), findsOneWidget);

    // Tapping an already-read notification must not send a duplicate read call.
    await tester.tap(find.byKey(const ValueKey("notification-tile-n1")));
    await tester.pump();
    expect(backend.markedIds, ["n1"]);

    await tester.tap(find.byKey(const Key("notifications-mark-all-read")));
    await tester.pump();
    await tester.pump();

    expect(backend.markAllCalls, 1);
    expect(controller.unreadCount, 0);
    expect(find.byKey(const ValueKey("notification-unread-n2")), findsNothing);
    expect(find.byKey(const Key("notifications-mark-all-read")), findsNothing);
  });

  testWidgets("load more appends the next page without duplicates", (tester) async {
    final first = _notification(id: "n1", title: "First page");
    final duplicate = _notification(id: "n1", title: "First page");
    final second = _notification(id: "n2", title: "Second page");
    final backend = _FakeBackend(
      pages: {
        "": NotificationPage(notifications: [first], nextCursor: "cursor-1"),
        "cursor-1": NotificationPage(notifications: [duplicate, second], nextCursor: null),
      },
      unreadCount: 2,
    );
    final controller = NotificationsController(backend: backend);

    await tester.pumpWidget(_app(NotificationsPage(controller: controller)));
    await tester.pump();
    await tester.pump();

    expect(find.text("First page"), findsOneWidget);
    expect(find.text("Second page"), findsNothing);
    expect(find.byKey(const Key("notifications-load-more")), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key("notifications-load-more")));
    await tester.tap(find.byKey(const Key("notifications-load-more")));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(backend.pageCursors, [null, "cursor-1"]);
    expect(find.text("First page"), findsOneWidget);
    expect(find.text("Second page"), findsOneWidget);
    expect(find.byKey(const Key("notifications-load-more")), findsNothing);
  });

  testWidgets("phone alerts are requested only from the notification center", (tester) async {
    final backend = _FakeBackend(
      notifications: [_notification(id: "n1", title: "Festival sweets")],
      unreadCount: 1,
    );
    final push = _FakePush(available: true, permissionGranted: false);
    final controller = NotificationsController(backend: backend, push: push);

    await tester.pumpWidget(_app(NotificationsPage(controller: controller)));
    await tester.pump();
    await tester.pump();

    // Loading the list never triggers a permission prompt by itself.
    expect(push.permissionRequests, 0);
    expect(find.byKey(const Key("enable-push-alerts")), findsOneWidget);

    await tester.tap(find.byKey(const Key("enable-push-alerts")));
    await tester.pump();
    await tester.pump();

    expect(push.permissionRequests, 1);
    expect(push.registrations, 1);
    expect(find.byKey(const Key("enable-push-alerts")), findsNothing);
  });

  testWidgets("the alert prompt is available before the first notification arrives", (tester) async {
    final backend = _FakeBackend();
    final push = _FakePush(available: true, permissionGranted: false);
    final controller = NotificationsController(backend: backend, push: push);

    await tester.pumpWidget(_app(NotificationsPage(controller: controller)));
    await tester.pump();
    await tester.pump();

    expect(find.text("No notifications yet"), findsOneWidget);
    expect(find.byKey(const Key("enable-push-alerts")), findsOneWidget);
    expect(push.permissionRequests, 0);
  });

  testWidgets("the alert prompt stays hidden when push is unavailable", (tester) async {
    final backend = _FakeBackend(
      notifications: [_notification(id: "n1", title: "Festival sweets")],
      unreadCount: 1,
    );
    final push = _FakePush(available: false, permissionGranted: false);
    final controller = NotificationsController(backend: backend, push: push);

    await tester.pumpWidget(_app(NotificationsPage(controller: controller)));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key("enable-push-alerts")), findsNothing);
  });

  testWidgets("phone alerts can be turned off and back on from the notification center", (tester) async {
    final backend = _FakeBackend(
      notifications: [_notification(id: "n1", title: "Festival sweets")],
      unreadCount: 1,
    );
    final push = _FakePush(available: true, permissionGranted: true);
    final controller = NotificationsController(backend: backend, push: push);

    await tester.pumpWidget(_app(NotificationsPage(controller: controller)));
    await tester.pump();
    await tester.pump();

    expect(find.text("Phone alerts are on"), findsOneWidget);
    expect(find.byKey(const Key("disable-push-alerts")), findsOneWidget);
    expect(find.byKey(const Key("enable-push-alerts")), findsNothing);

    await tester.tap(find.byKey(const Key("disable-push-alerts")));
    await tester.pump();
    await tester.pump();

    expect(push.optedOut.value, isTrue);
    expect(push.unregistrations, 1);
    expect(find.byKey(const Key("disable-push-alerts")), findsNothing);
    expect(find.text("Phone alerts are off"), findsOneWidget);
    expect(find.byKey(const Key("enable-push-alerts")), findsOneWidget);

    await tester.tap(find.byKey(const Key("enable-push-alerts")));
    await tester.pump();
    await tester.pump();

    expect(push.optedOut.value, isFalse);
    expect(push.registrations, 1);
    expect(find.byKey(const Key("disable-push-alerts")), findsOneWidget);
    expect(find.text("Phone alerts are on"), findsOneWidget);
  });

  testWidgets("a refused permission removes the device and keeps the opt-in prompt", (tester) async {
    final backend = _FakeBackend(
      notifications: [_notification(id: "n1", title: "Festival sweets")],
      unreadCount: 1,
    );
    final push = _FakePush(available: true, permissionGranted: false, grant: false);
    final controller = NotificationsController(backend: backend, push: push);

    await tester.pumpWidget(_app(NotificationsPage(controller: controller)));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byKey(const Key("enable-push-alerts")));
    await tester.pump();
    await tester.pump();

    expect(push.permissionRequests, 1);
    expect(push.registrations, 0);
    expect(push.unregistrations, 1);
    expect(find.byKey(const Key("enable-push-alerts")), findsOneWidget);
    expect(find.text("Phone alerts are still off. You can enable them in system settings."), findsOneWidget);
  });

  testWidgets("campaign notifications link to the campaign screen", (tester) async {
    final backend = _FakeBackend(
      notifications: [
        _notification(
          id: "n-camp",
          title: "Christmas at the counter",
          kind: "festival",
          link: const NotificationLink(screen: "campaign", campaignId: "camp-christmas"),
        ),
      ],
      unreadCount: 1,
    );
    final controller = NotificationsController(backend: backend);
    NotificationLink? opened;

    await tester.pumpWidget(
      _app(NotificationsPage(controller: controller, onOpenLink: (link) => opened = link)),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text("Open campaign"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("notification-tile-n-camp")));
    await tester.pump();
    await tester.pump();

    expect(opened?.screen, "campaign");
    expect(opened?.campaignId, "camp-christmas");
  });

  test("NotificationLink keeps campaignId through map round trips", () {
    final link = NotificationLink.fromMap({"screen": "campaign", "campaignId": "camp-christmas"});
    expect(link.screen, "campaign");
    expect(link.campaignId, "camp-christmas");
    expect(link.toMap(), {"screen": "campaign", "campaignId": "camp-christmas"});
  });
}
