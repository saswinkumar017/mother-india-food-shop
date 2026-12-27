import "dart:async";

import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/notifications.dart";
import "../../core/push_alerts_card.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

/// Bell button with a live unread count badge.
class NotificationBell extends StatelessWidget {
  const NotificationBell({
    super.key,
    required this.controller,
    required this.onTap,
    this.color = ink,
  });

  final NotificationsController controller;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final accent = Theme.of(context).colorScheme.secondary;
    final inkOnAccent = readableTextOn(accent, preferred: c.deep);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final count = controller.unreadCount;
        return Semantics(
          button: true,
          label: count > 0 ? "Notifications, $count unread" : "Notifications",
          child: IconButton(
            onPressed: onTap,
            tooltip: "Notifications",
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.notifications_none_rounded, color: color, size: 26),
                if (count > 0)
                  Positioned(
                    right: -7,
                    top: -5,
                    child: Container(
                      key: const Key("notification-bell-badge"),
                      constraints:
                          const BoxConstraints(minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: inkOnAccent, width: 1.2),
                      ),
                      child: Text(
                        count > 99 ? "99+" : "$count",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: inkOnAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            height: 1.15),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The customer notification center: paged list, unread badge, mark-read
/// actions, an opt-in phone-alert prompt, and link routing.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.controller, this.onOpenLink});

  final NotificationsController? controller;
  final void Function(NotificationLink link)? onOpenLink;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationsController _controller;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? notificationsController;
    _scroll.addListener(_maybeLoadMore);
    // Loading notifies listeners synchronously; defer it out of the route build
    // phase so the bell badge on the previous page does not rebuild mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.loadFirst());
    });
  }

  @override
  void dispose() {
    _scroll.removeListener(_maybeLoadMore);
    _scroll.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 240) {
      unawaited(_controller.loadMore());
    }
  }

  Future<void> _refresh() async {
    await _controller.loadFirst();
    if (!mounted) return;
    final message = _controller.error;
    if (message != null && _controller.items.isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _openNotification(AppNotification item) {
    unawaited(_controller.markNotificationRead(item));
    final link = item.link;
    if (link != null && link.screen != "notifications") {
      widget.onOpenLink?.call(link);
    }
  }

  Future<void> _markAllRead() async {
    final ok = await _controller.markAllRead();
    if (!ok && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
            content: Text(
                "Could not mark notifications read. Check your connection and try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ShopTopBar(
        title: "Notifications",
        subtitle: "MOTHER INDIA",
        actions: [
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => _controller.unreadCount > 0
                ? TextButton(
                    key: const Key("notifications-mark-all-read"),
                    onPressed: () => unawaited(_markAllRead()),
                    style: surfaceTextButtonStyle(context),
                    child: const Text("Mark all read"),
                  )
                : const SizedBox.shrink(),
          ),
          IconButton(
            tooltip: "Refresh",
            onPressed: () => unawaited(_refresh()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => RefreshIndicator(
          color: surfaceAccent(context),
          onRefresh: _refresh,
          child: _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final items = _controller.items;
    if (_controller.loading && items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 180),
          Center(
              child: CircularProgressIndicator(color: surfaceAccent(context))),
        ],
      );
    }
    if (_controller.error != null && items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(28),
        children: [
          const SizedBox(height: 64),
          Icon(Icons.cloud_off_rounded, size: 46, color: surfaceMuted(context)),
          const SizedBox(height: 14),
          Text(
            "Notifications unavailable",
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            _controller.error!,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: surfaceMuted(context), fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 20),
          Center(
            child: OutlinedButton(
              onPressed: () => unawaited(_controller.loadFirst()),
              style: surfaceOutlinedButtonStyle(context),
              child: const Text("Try again"),
            ),
          ),
        ],
      );
    }
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          PushAlertsCard(
              controller: _controller,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 10)),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 56, 28, 0),
            child: Column(
              children: [
                Icon(Icons.notifications_none_rounded,
                    size: 46, color: surfaceMuted(context)),
                const SizedBox(height: 14),
                Text(
                  "No notifications yet",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  "Offers, festival notices and order updates from the shop will appear here.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: surfaceMuted(context), fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8),
      children: [
        PushAlertsCard(
            controller: _controller,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10)),
        if (_controller.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Text(_controller.error!,
                style: TextStyle(color: surfaceError(context), fontSize: 12)),
          ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: _NotificationCard(
                notification: item, onTap: () => _openNotification(item)),
          ),
        if (_controller.hasMore)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
            child: OutlinedButton(
              key: const Key("notifications-load-more"),
              onPressed: _controller.loadingMore
                  ? null
                  : () => unawaited(_controller.loadMore()),
              style: surfaceOutlinedButtonStyle(context),
              child: _controller.loadingMore
                  ? SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: surfaceAccent(context)))
                  : const Text("Load more"),
            ),
          )
        else
          const SizedBox(height: 28),
      ],
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final unread = !notification.read;
    final created = notification.createdAt;
    final scheme = Theme.of(context).colorScheme;
    final accent = notification.kind == "festival" && c.midnight
        ? c.accent
        : _kindColor(notification.kind, scheme);
    final link = notification.link;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: unread ? scheme.primary.withValues(alpha: 0.34) : c.line,
            width: unread ? 1.3 : 1,
          ),
        ),
        child: InkWell(
          key: ValueKey("notification-tile-${notification.id}"),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(_kindIcon(notification.kind),
                      color: accent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _kindLabel(notification.kind).toUpperCase(),
                              style: TextStyle(
                                  color: accent,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1),
                            ),
                          ),
                          if (unread)
                            Container(
                              key: ValueKey(
                                  "notification-unread-${notification.id}"),
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight:
                              unread ? FontWeight.w700 : FontWeight.w600,
                          color: c.ink,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(notification.body,
                          style: TextStyle(
                              color: c.muted, fontSize: 12.5, height: 1.4)),
                      if (created != null || link != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (created != null)
                              Text(
                                DateFormat("dd MMM · hh:mm a")
                                    .format(created.toLocal()),
                                style:
                                    TextStyle(color: c.muted, fontSize: 10.5),
                              ),
                            if (link != null) ...[
                              if (created != null) const SizedBox(width: 8),
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(Icons.chevron_right_rounded,
                                        size: 15, color: scheme.primary),
                                    Flexible(
                                      child: Text(
                                        _linkLabel(link),
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: scheme.primary,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _kindLabel(String kind) => switch (kind) {
      "offer" => "Offer",
      "festival" => "Festival",
      _ => "Announcement",
    };

IconData _kindIcon(String kind) => switch (kind) {
      "offer" => Icons.local_offer_rounded,
      "festival" => Icons.celebration_rounded,
      _ => Icons.campaign_rounded,
    };

Color _kindColor(String kind, ColorScheme scheme) => switch (kind) {
      "offer" => scheme.primary,
      "festival" => const Color(0xFF9A6500),
      _ => scheme.primary,
    };

String _linkLabel(NotificationLink link) => switch (link.screen) {
      "offers" || "offer" => "Open offers",
      "orders" || "order" => "Open orders",
      "campaign" => "Open campaign",
      _ => "Open",
    };
