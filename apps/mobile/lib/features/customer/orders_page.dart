import "dart:async";

import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/auth_service.dart";
import "../../core/contact.dart";
import "../../core/contact_actions.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/models.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

final _savedAtFormat = DateFormat("dd MMM · hh:mm a");
final _pickupAtFormat = DateFormat("d MMM yyyy · hh:mm a");
final _pickupRowFormat = DateFormat("EEE, d MMM · h:mm a");
final _placedAtFormat = DateFormat("d MMM yyyy · h:mm a");
final _progressTimeFormat = DateFormat("h:mm a");

TextStyle _sheetSectionStyle(BuildContext context) => TextStyle(
    color: context.shop.muted,
    fontSize: 9.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.2);

String _orderCode(String id) {
  final trimmed = id.trim();
  if (trimmed.isEmpty) return "Preorder";
  final tail = trimmed.split("-").last;
  return "#${(tail.isEmpty ? trimmed : tail).toUpperCase()}";
}

DateTime? _orderDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? "")?.toLocal();

List<Map<String, dynamic>> _orderItems(Map<String, dynamic> order) {
  final raw = (order["items"] as List?) ?? const [];
  return [
    for (final item in raw)
      if (item is Map)
        item.map((key, value) => MapEntry(key.toString(), value)),
  ];
}

List<Map<String, dynamic>> _orderHistory(Map<String, dynamic> order) {
  final raw = (order["statusHistory"] as List?) ?? const [];
  return [
    for (final event in raw)
      if (event is Map)
        event.map((key, value) => MapEntry(key.toString(), value)),
  ];
}

int _orderItemCount(List<Map<String, dynamic>> items) => items.fold<int>(
    0, (sum, item) => sum + ((item["qty"] as num?)?.toInt() ?? 1));

int _orderLineTotal(Map<String, dynamic> item) {
  final total = (item["lineTotalPaise"] as num?)?.toInt();
  if (total != null) return total;
  final price = (item["pricePaise"] as num?)?.toInt() ?? 0;
  final qty = (item["qty"] as num?)?.toInt() ?? 1;
  return price * qty;
}

String _orderItemsSummary(List<Map<String, dynamic>> items) {
  if (items.isEmpty) return "Items unavailable";
  final parts = <String>[];
  for (final item in items.take(2)) {
    final name = (item["name"] as String? ?? "Item").trim();
    final qty = (item["qty"] as num?)?.toInt() ?? 1;
    parts.add("$name ×$qty");
  }
  final more = items.length - parts.length;
  return more > 0 ? "${parts.join(" · ")} · +$more more" : parts.join(" · ");
}

String _orderStatusLabel(String status) => switch (status) {
      "placed" => "Placed",
      "confirmed" => "Confirmed",
      "ready" => "Ready",
      "completed" => "Completed",
      "cancelled" => "Cancelled",
      "rejected" => "Rejected",
      _ => "Order",
    };

String _orderStatusHint(String status) => switch (status) {
      "placed" =>
        "The shop has received your preorder and will confirm it shortly.",
      "confirmed" =>
        "Confirmed. The counter will prepare it for your pickup slot.",
      "ready" => "Ready for pickup. Show your order number at the counter.",
      "completed" => "Collected from the counter. Thank you for stopping by.",
      "cancelled" =>
        "This preorder was cancelled. Talk to the shop if you have a question.",
      "rejected" =>
        "This preorder could not be accepted. Talk to the shop if you need help.",
      _ => "Show your order number at the counter.",
    };

bool _isOpenOrder(String status) =>
    status == "placed" || status == "confirmed" || status == "ready";

IconData _orderStatusIcon(String status) => switch (status) {
      "placed" => Icons.receipt_long_rounded,
      "confirmed" => Icons.verified_rounded,
      "ready" => Icons.shopping_bag_rounded,
      "completed" => Icons.done_all_rounded,
      "cancelled" => Icons.cancel_outlined,
      "rejected" => Icons.block_rounded,
      _ => Icons.receipt_long_rounded,
    };

class OrdersPage extends StatefulWidget {
  const OrdersPage(
      {super.key,
      required this.onOpenMenu,
      this.active = true,
      this.focusOrderId});

  final VoidCallback onOpenMenu;

  /// The tab bar keeps every page mounted, so a newly placed preorder would
  /// otherwise stay invisible until a manual refresh. Reload on activation.
  final bool active;

  /// When opened from a notification, the linked order is brought to the top
  /// and highlighted.
  final String? focusOrderId;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late Future<PrivateSnapshot?> _data = _load();
  Future<Shop>? _shopFuture;

  /// Shared by the list and every open order sheet. The shop details are public
  /// and identical across orders, so each card must not start its own read.
  Future<Shop> _shop() => _shopFuture ??= contentRepository.shop();

  @override
  void initState() {
    super.initState();
    publicContentRevision.addListener(_onPublicContentChanged);
    if (widget.active) unawaited(_refreshShop());
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentChanged);
    super.dispose();
  }

  void _onPublicContentChanged() {
    if (!mounted) return;
    setState(() {
      _shopFuture = contentRepository.shop();
    });
  }

  Future<void> _refreshShop() async {
    final fresh = await contentRepository.shop(refresh: true);
    if (!mounted) return;
    setState(() {
      _shopFuture = Future.value(fresh);
    });
  }

  @override
  void didUpdateWidget(covariant OrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      setState(() {
        _data = _load(refresh: true);
      });
      unawaited(_refreshShop());
    }
  }

  Future<PrivateSnapshot?> _load({bool refresh = false}) async {
    final uid = authService.current.value?.uid ?? "";
    if (uid.isEmpty) return null;
    return contentRepository.me(uid: uid, refresh: refresh);
  }

  Future<void> _reload() async {
    setState(() {
      _data = _load(refresh: true);
    });
    await Future.wait<Object?>([_data, _refreshShop()]);
  }

  Future<void> _openOrder(Map<String, dynamic> order) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) =>
          _OrderDetailsSheet(order: order, shopFuture: _shop()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ShopTopBar(
        title: "My orders",
        subtitle: "MOTHER INDIA",
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<PrivateSnapshot?>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return Center(
                child:
                    CircularProgressIndicator(color: surfaceAccent(context)));
          }
          final account = snapshot.data;
          if (account == null) {
            return RefreshIndicator(
              color: surfaceAccent(context),
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(28),
                children: [
                  const SizedBox(height: 60),
                  Icon(Icons.cloud_off_rounded,
                      size: 46, color: surfaceMuted(context)),
                  const SizedBox(height: 14),
                  Text(
                    "Orders unavailable",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Your orders could not be read, so this is not the same as having none.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: surfaceMuted(context),
                        fontSize: 13,
                        height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  Center(
                      child: OutlinedButton(
                          onPressed: _reload,
                          style: surfaceOutlinedButtonStyle(context),
                          child: const Text("Try again"))),
                ],
              ),
            );
          }
          final orders = [...account.orders];
          final focusIndex = widget.focusOrderId == null
              ? -1
              : orders
                  .indexWhere((order) => order["id"] == widget.focusOrderId);
          if (focusIndex > 0) orders.insert(0, orders.removeAt(focusIndex));
          return RefreshIndicator(
            color: surfaceAccent(context),
            onRefresh: _reload,
            child: orders.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(28),
                    children: [
                      const SizedBox(height: 60),
                      Icon(Icons.receipt_long_outlined,
                          size: 46, color: surfaceMuted(context)),
                      const SizedBox(height: 14),
                      Text("No preorders yet",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface)),
                      const SizedBox(height: 6),
                      Text(
                        "Pick something from the counter and it will appear here, with its pickup slot.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: surfaceMuted(context),
                            fontSize: 13,
                            height: 1.5),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                          onPressed: widget.onOpenMenu,
                          style: surfaceFilledButtonStyle(context),
                          child: const Text("Browse the menu")),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                        20, 8, 20, floatingNavClearance(context)),
                    itemCount: orders.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => index == 0
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withValues(alpha: 0.16)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.receipt_long_rounded,
                                        size: 22,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "${orders.length} ${orders.length == 1 ? "preorder" : "preorders"} in your account",
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13.5),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            "Tap an order for its items, pickup time and payment options. Show your order number at the counter.",
                                            style: TextStyle(
                                                color: surfaceMuted(context),
                                                fontSize: 11.5,
                                                height: 1.4),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                "Saved ${_savedAtFormat.format(account.savedAt.toLocal())}",
                                style: TextStyle(
                                    color: surfaceMuted(context, alpha: 0.7),
                                    fontSize: 11),
                              ),
                            ],
                          )
                        : _OrderCard(
                            order: orders[index - 1],
                            highlighted:
                                orders[index - 1]["id"] == widget.focusOrderId,
                            onTap: () => _openOrder(orders[index - 1]),
                          ),
                  ),
          );
        },
      ),
    );
  }
}

class _OrderStatusPill extends StatelessWidget {
  const _OrderStatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final fill = c.midnight
        ? c.statusFill(status)
        : statusColor(status).withValues(alpha: 0.12);
    final ink = c.midnight ? c.statusInk(status) : statusTextColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border:
            c.midnight ? Border.all(color: ink.withValues(alpha: 0.28)) : null,
      ),
      child: Text(
        _orderStatusLabel(status).toUpperCase(),
        style: TextStyle(
            color: ink,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard(
      {required this.order, required this.onTap, this.highlighted = false});

  final Map<String, dynamic> order;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final status = order["status"] as String? ?? "placed";
    final id = order["id"] as String? ?? "";
    final items = _orderItems(order);
    final total = (order["totalPaise"] as num?)?.toInt() ?? 0;
    final pickup = _orderDate(order["pickupAt"]);
    final code = _orderCode(id);
    final count = _orderItemCount(items);
    final pickupText = pickup == null
        ? "Pickup time not set"
        : _pickupRowFormat.format(pickup);
    final primary = Theme.of(context).colorScheme.primary;
    final itemLabel = "$count ${count == 1 ? "item" : "items"}";
    return Semantics(
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      label:
          "Preorder $code, ${_orderStatusLabel(status)}, pickup $pickupText, total ${formatPaise(total)}, $itemLabel. View order details.",
      child: Material(
        color: c.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
              color: highlighted ? primary : c.line,
              width: highlighted ? 2 : 1),
        ),
        child: InkWell(
          key: ValueKey("customer-order-$id"),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.shopping_bag_outlined,
                          color: primary, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  "PREORDER",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: c.muted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.1),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _OrderStatusPill(status: status),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  code,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 17),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right_rounded,
                                  size: 22, color: primary),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Container(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  decoration: BoxDecoration(
                    color: c.raised,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 17, color: c.muted),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "PICKUP",
                              style: TextStyle(
                                  color: c.muted,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              pickupText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPaise(total),
                            style: TextStyle(
                                color: primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 16),
                          ),
                          Text(itemLabel,
                              style: TextStyle(color: c.muted, fontSize: 10.5)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 15, color: c.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _orderItemsSummary(items),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderDetailsSheet extends StatelessWidget {
  const _OrderDetailsSheet({required this.order, required this.shopFuture});

  final Map<String, dynamic> order;
  final Future<Shop> shopFuture;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final id = order["id"] as String? ?? "";
    final status = order["status"] as String? ?? "placed";
    final code = _orderCode(id);
    final items = _orderItems(order);
    final itemCount = _orderItemCount(items);
    final total = (order["totalPaise"] as num?)?.toInt() ?? 0;
    final pickup = _orderDate(order["pickupAt"]);
    final created = _orderDate(order["createdAt"]);
    final note = (order["note"] as String? ?? "").trim();
    final history = _orderHistory(order);
    final primary = Theme.of(context).colorScheme.primary;
    final hintFill = c.midnight
        ? c.statusFill(status)
        : statusColor(status).withValues(alpha: 0.09);
    final hintLine = c.midnight
        ? c.statusInk(status).withValues(alpha: 0.32)
        : statusColor(status).withValues(alpha: 0.24);
    final hintInk = c.midnight ? c.statusInk(status) : statusTextColor(status);

    return SafeArea(
      key: ValueKey("customer-order-sheet-$id"),
      top: false,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "ORDER DETAILS",
                            style: TextStyle(
                                color: c.muted,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.3),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Text(
                                code,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                        fontSize: 22,
                                        fontWeight: c.midnight
                                            ? FontWeight.w400
                                            : FontWeight.w700),
                              ),
                              _OrderStatusPill(status: status),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey("customer-order-sheet-close"),
                    tooltip: "Close order details",
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey("customer-order-sheet-scroll"),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: hintFill,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: hintLine),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_orderStatusIcon(status),
                              size: 18, color: hintInk),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _orderStatusHint(status),
                              style: TextStyle(
                                  color: hintInk,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text("PICKUP", style: _sheetSectionStyle(context)),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.raised,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.event_rounded, size: 19, color: primary),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pickup == null
                                      ? "Pickup time not set"
                                      : _pickupAtFormat.format(pickup),
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.ink),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  created == null
                                      ? "Placed time not recorded"
                                      : "Placed ${_placedAtFormat.format(created)}",
                                  style:
                                      TextStyle(color: c.muted, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isOpenOrder(status) || status == "completed") ...[
                      const SizedBox(height: 16),
                      Text("ORDER PROGRESS",
                          style: _sheetSectionStyle(context)),
                      const SizedBox(height: 10),
                      _OrderProgress(status: status, history: history),
                    ],
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text("NOTE FOR THE COUNTER",
                          style: _sheetSectionStyle(context)),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: c.accent.withValues(alpha: 0.32)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.sticky_note_2_outlined,
                                size: 17, color: c.muted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(note,
                                  style: TextStyle(
                                      color: c.ink,
                                      fontSize: 13,
                                      height: 1.45)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            itemCount > 0 ? "ITEMS ($itemCount)" : "ITEMS",
                            style: _sheetSectionStyle(context),
                          ),
                        ),
                        if (items.isNotEmpty)
                          Text(
                            "${items.length} ${items.length == 1 ? "line" : "lines"}",
                            style: TextStyle(color: c.muted, fontSize: 11),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        children: [
                          if (items.isEmpty)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text("Item details unavailable.",
                                  style: TextStyle(
                                      color: c.muted, fontSize: 12.5)),
                            )
                          else
                            for (var i = 0; i < items.length; i++) ...[
                              if (i > 0) const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      (items[i]["name"] as String? ?? "Item")
                                          .trim(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: c.ink,
                                          height: 1.35),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 34,
                                    child: Text(
                                      "×${(items[i]["qty"] as num?)?.toInt() ?? 1}",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: c.muted, fontSize: 12.5),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 74,
                                    child: Text(
                                      formatPaise(_orderLineTotal(items[i])),
                                      textAlign: TextAlign.right,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          const SizedBox(height: 10),
                          const Divider(height: 1),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Total",
                                      style: TextStyle(
                                          color: c.muted,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600)),
                                  SizedBox(height: 1),
                                  Text("Pay at pickup",
                                      style: TextStyle(
                                          color: c.muted, fontSize: 10.5)),
                                ],
                              ),
                              const Spacer(),
                              Text(
                                formatPaise(total),
                                style: TextStyle(
                                    color: primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 19),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text("PAYMENT & HELP", style: _sheetSectionStyle(context)),
                    const SizedBox(height: 8),
                    FutureBuilder<Shop>(
                      future: shopFuture,
                      builder: (context, snapshot) {
                        final shop = snapshot.data;
                        final upiShop = shop != null && isValidUpiId(shop.upiId)
                            ? shop
                            : null;
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: primary.withValues(alpha: 0.12)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.payments_outlined,
                                      size: 18, color: primary),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      upiShop != null
                                          ? "Pay at the counter or open UPI for this order. Staff confirm every payment."
                                          : "Pay at the counter when you collect this order.",
                                      style: TextStyle(
                                          color: c.muted,
                                          fontSize: 12,
                                          height: 1.45),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (upiShop != null)
                                    UpiPayButton(
                                      upiId: upiShop.upiId,
                                      payeeName: upiShop.name,
                                      note: code.startsWith("#")
                                          ? "Preorder $code"
                                          : "Preorder",
                                      amountPaise: total,
                                      reference: id,
                                      label: "Open UPI",
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Theme.of(context)
                                            .colorScheme
                                            .onPrimary,
                                        backgroundColor: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        side: BorderSide.none,
                                        minimumSize: const Size(0, 44),
                                      ),
                                    ),
                                  WhatsAppAction(
                                    number: shop?.whatsappNumber ?? "",
                                    message: id.isEmpty
                                        ? "Hi, I need help with my order"
                                        : "Hi, I need help with order $id",
                                    label: "WhatsApp about this order",
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          Theme.of(context).colorScheme.primary,
                                      side: BorderSide(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary
                                              .withValues(alpha: 0.35)),
                                      minimumSize: const Size(0, 44),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderProgress extends StatelessWidget {
  const _OrderProgress({required this.status, required this.history});

  final String status;
  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    const steps = <(String, String, IconData)>[
      ("placed", "Placed", Icons.receipt_long_rounded),
      ("confirmed", "Confirmed", Icons.verified_rounded),
      ("ready", "Ready", Icons.shopping_bag_rounded),
      ("completed", "Completed", Icons.done_all_rounded),
    ];
    final current = steps.indexWhere((step) => step.$1 == status);
    if (current < 0) return const SizedBox.shrink();
    final accent = c.midnight ? c.statusFill(status) : statusColor(status);
    final accentInk = c.midnight
        ? c.statusInk(status)
        : readableTextOn(accent, preferred: c.card);
    final activeLine =
        c.midnight ? c.statusInk(status) : statusTextColor(status);
    final times = <String, DateTime>{};
    for (final event in history) {
      final key = event["status"]?.toString() ?? "";
      final at = DateTime.tryParse(event["at"]?.toString() ?? "");
      if (key.isNotEmpty && at != null) times[key] = at.toLocal();
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2.5,
                        color: i == 0
                            ? Colors.transparent
                            : i <= current
                                ? activeLine
                                : line,
                      ),
                    ),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= current ? accent : c.card,
                        border: Border.all(
                            color: i <= current ? accent : c.line, width: 1.5),
                      ),
                      child: Center(
                        child: Icon(
                          i < current ? Icons.check_rounded : steps[i].$3,
                          size: 14,
                          color: i <= current
                              ? accentInk
                              : c.muted.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 2.5,
                        color: i == steps.length - 1
                            ? Colors.transparent
                            : i < current
                                ? activeLine
                                : line,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  steps[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight:
                        i == current ? FontWeight.w800 : FontWeight.w600,
                    color: i <= current ? c.ink : c.muted,
                  ),
                ),
                const SizedBox(height: 1),
                SizedBox(
                  height: 14,
                  child: Text(
                    times[steps[i].$1] == null
                        ? ""
                        : _progressTimeFormat.format(times[steps[i].$1]!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
