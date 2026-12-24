import "dart:async";

import "package:flutter/material.dart";

import "../features/chat/admin_chat_inbox_page.dart";
import "../features/chat/chat_page.dart";
import "../features/customer/campaign_page.dart";
import "../features/customer/notifications_page.dart";
import "../features/customer/offers_page.dart";
import "../features/customer/orders_page.dart";
import "auth_service.dart";
import "campaign_scope.dart";
import "content_repository.dart";
import "notifications.dart";
import "shop_chrome.dart";
import "theme.dart";

/// Root navigator of the app, also used when a push notification opens a
/// screen from outside the widget tree.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

bool _launchRouteHeld = false;
({NotificationLink link, String? notificationId})? _pendingLaunchRoute;

/// Keeps notification taps behind the cold-launch entry splash. The root gate
/// calls this before the first frame so a notification that opened the app
/// cannot cover the splash, then releases it after "Enter Shop".
void holdNotificationRoutesForLaunch() {
  _launchRouteHeld = true;
}

/// Lets routing proceed after the splash hands off to an authenticated screen.
/// The queued launch tap opens only if the restored account is an active
/// member; signed-out or inactive accounts simply drop it.
void releaseNotificationRoutesAfterLaunch() {
  _launchRouteHeld = false;
  final pending = _pendingLaunchRoute;
  _pendingLaunchRoute = null;
  if (pending != null) {
    openNotificationRoute(pending.link, notificationId: pending.notificationId);
  }
}

/// Clears a hold and any queued launch route when the root gate is disposed.
void cancelNotificationRouteHold() {
  _launchRouteHeld = false;
  _pendingLaunchRoute = null;
}

/// Routes a notification tap (from FCM, a local banner or the list) to the
/// matching screen. Order and offer payloads open those boards with the linked
/// row highlighted; everything else opens the notification center.
void openNotificationRoute(NotificationLink link, {String? notificationId}) {
  if (_launchRouteHeld) {
    _pendingLaunchRoute = (link: link, notificationId: notificationId);
    return;
  }
  final user = authService.current.value;
  if (user == null || !user.isMember) return;
  // Chat pushes are not rows in the notification center, so there is nothing
  // to mark read there; opening the thread drives chat read state.
  if (link.screen != "chat" && notificationId != null && notificationId.isNotEmpty) {
    unawaited(notificationsController.markRead(notificationId));
  }
  if (link.screen == "campaign") {
    // Refresh the latest campaign and server prices before (and while) the
    // campaign screen paints so a notification tap never shows stale content.
    unawaited(refreshPublicContentAfterPush());
  }
  final navigator = appNavigatorKey.currentState;
  if (navigator != null) {
    _pushRoute(navigator, link);
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final ready = appNavigatorKey.currentState;
    if (ready != null) _pushRoute(ready, link);
  });
}

void _pushRoute(NavigatorState navigator, NotificationLink link) {
  final Widget page = switch (link.screen) {
    "offers" => const OffersPage(),
    "offer" => OffersPage(focusOfferId: link.offerId),
    "orders" => OrdersPage(onOpenMenu: () => navigator.maybePop()),
    "order" => OrdersPage(onOpenMenu: () => navigator.maybePop(), focusOrderId: link.orderId),
    "campaign" => CampaignPage(campaignId: link.campaignId),
    "chat" => _chatPage(link),
    _ => NotificationsPage(onOpenLink: (next) => openNotificationRoute(next)),
  };
  unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => page)));
}

/// Customers always land on their own conversation; an admin opening a
/// customer-message push lands on that customer's thread. The uid is ignored
/// for non-admin accounts.
Widget _chatPage(NotificationLink link) {
  final user = authService.current.value;
  if (user != null && user.isAdmin) {
    final customerUid = link.customerUid?.trim() ?? "";
    if (customerUid.isNotEmpty) {
      return ChatPage(admin: true, customerUid: customerUid);
    }
    return const _AdminChatInboxRoute();
  }
  return const ChatPage();
}

class _AdminChatInboxRoute extends StatelessWidget {
  const _AdminChatInboxRoute();

  @override
  Widget build(BuildContext context) {
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    return Theme(
      data: adminChromeThemeFor(palette),
      child: Scaffold(
        appBar: const ShopTopBar(title: "Customer messages", subtitle: "ADMIN CONSOLE", accentSubtitle: true),
        body: const AdminChatInboxPage(),
      ),
    );
  }
}
