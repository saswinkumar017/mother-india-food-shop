import "dart:async";

import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/auth_service.dart";
import "../../core/contact_actions.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/models.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

final _savedAtFormat = DateFormat("dd MMM · hh:mm a");
final _pickupAtFormat = DateFormat("d MMM yyyy · hh:mm a");
final _placedAtFormat = DateFormat("d MMM yyyy · hh:mm a");

String _orderShortNumber(String id) {
  final trimmed = id.trim();
  return trimmed.isEmpty ? "" : trimmed.split("-").last.toUpperCase();
}

String _orderItemsSummary(Map<String, dynamic> order) {
  final items = ((order["items"] as List?) ?? const []).whereType<Map>().toList();
  if (items.isEmpty) return "No items listed";
  final parts = items.map((item) {
    final name = (item["name"] as String? ?? "Item").trim();
    final qty = (item["qty"] as num?)?.toInt() ?? 1;
    return "$name ×$qty";
  }).toList();
  if (parts.length <= 3) return parts.join(", ");
  return "${parts.take(3).join(", ")} and ${parts.length - 3} more";
}

String _orderPickupSummary(Map<String, dynamic> order) {
  final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
  return pickup == null ? "pickup time not set" : _pickupAtFormat.format(pickup.toLocal());
}

/// Clear, human-readable details placed in the chat composer so the shop can
/// understand which preorder the customer is asking about without a raw id.
String orderChatDraftFor(Map<String, dynamic> order, {bool includeTotal = true}) {
  final number = _orderShortNumber(order["id"] as String? ?? "");
  final lines = <String>[
    "Hi, I have a question about ${number.isEmpty ? "my preorder" : "preorder #$number"}.",
    "Items: ${_orderItemsSummary(order)}",
    "Pickup: ${_orderPickupSummary(order)}",
    if (includeTotal) "Total: ${formatPaise(order["totalPaise"] as int? ?? 0)}",
  ];
  return lines.join("\n");
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.onOpenMenu, this.active = true, this.focusOrderId});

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

  /// Shared by every order card. The shop details are public and identical
  /// across cards, so each card must not start its own read or FutureBuilder.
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
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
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
                  Icon(Icons.cloud_off_rounded, size: 46, color: surfaceMuted(context)),
                  const SizedBox(height: 14),
                  Text(
                    "Orders unavailable",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Your orders could not be read, so this is not the same as having none.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: surfaceMuted(context), fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  Center(child: OutlinedButton(onPressed: _reload, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again"))),
                ],
              ),
            );
          }
          final orders = [...account.orders];
          final focusIndex = widget.focusOrderId == null
              ? -1
              : orders.indexWhere((order) => order["id"] == widget.focusOrderId);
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
                      Icon(Icons.receipt_long_outlined, size: 46, color: surfaceMuted(context)),
                      const SizedBox(height: 14),
                      Text("No preorders yet", textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
                      const SizedBox(height: 6),
                      Text(
                        "Pick something from the counter and it will appear here, with its pickup slot.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: surfaceMuted(context), fontSize: 13, height: 1.5),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(onPressed: widget.onOpenMenu, style: surfaceFilledButtonStyle(context), child: const Text("Browse the menu")),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(20, 8, 20, floatingNavClearance(context)),
                    itemCount: orders.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => index == 0
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.receipt_long_rounded, size: 22, color: Theme.of(context).colorScheme.primary),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "${orders.length} ${orders.length == 1 ? "preorder" : "preorders"} in your account",
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            "Show your order number at the counter. Payment is confirmed by the staff when you collect.",
                                            style: TextStyle(color: surfaceMuted(context), fontSize: 11.5, height: 1.4),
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
                                style: TextStyle(color: surfaceMuted(context, alpha: 0.7), fontSize: 11),
                              ),
                            ],
                          )
                        : _OrderCard(
                            order: orders[index - 1],
                            shopFuture: _shop(),
                            highlighted: orders[index - 1]["id"] == widget.focusOrderId,
                          ),
                  ),
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.shopFuture, this.highlighted = false});

  final Map<String, dynamic> order;
  final Future<Shop> shopFuture;
  final bool highlighted;

  void _openOrderDetails(BuildContext context) => _showOrderDetails(context, order: order, shopFuture: shopFuture);

  @override
  Widget build(BuildContext context) {
    final status = order["status"] as String? ?? "placed";
    final id = order["id"] as String? ?? "";
    final items = ((order["items"] as List?) ?? const []).cast<Map<String, dynamic>>();
    final total = order["totalPaise"] as int? ?? 0;
    final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
    final number = id.isEmpty ? "" : id.split("-").last.toUpperCase();
    return Container(
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: highlighted ? Theme.of(context).colorScheme.primary : line, width: highlighted ? 2 : 1),
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey("order-card-$id"),
          onTap: () => _openOrderDetails(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.shopping_bag_outlined, color: Theme.of(context).colorScheme.primary, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "PREORDER",
                      style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.1),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      id.isEmpty ? "Preorder" : "#$number",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor(status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(color: statusTextColor(status), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: cream,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: line),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule_rounded, size: 16, color: muted),
                const SizedBox(width: 7),
                const Text("Pickup", style: TextStyle(color: muted, fontSize: 11.5)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pickup == null ? "Time not set" : _pickupAtFormat.format(pickup.toLocal()),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "ITEMS",
            style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.1),
          ),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item["name"] as String? ?? "",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      "×${item["qty"] ?? 1}",
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  SizedBox(
                    width: 82,
                    child: Text(
                      formatPaise((item["lineTotalPaise"] as int?) ?? ((item["pricePaise"] as int? ?? 0) * (item["qty"] as int? ?? 1))),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 22),
          Row(
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Total", style: TextStyle(color: muted, fontSize: 11)),
                  SizedBox(height: 1),
                  Text("Pay at pickup", style: TextStyle(color: muted, fontSize: 10.5)),
                ],
              ),
              const Spacer(),
              Text(formatPaise(total), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800, fontSize: 19)),
            ],
          ),
          const SizedBox(height: 12),
          _OrderPaymentSection(order: order, shopFuture: shopFuture),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "Tap for order details",
                style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 2),
              Icon(Icons.expand_more_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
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

Future<void> _showOrderDetails(BuildContext context, {required Map<String, dynamic> order, required Future<Shop> shopFuture}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => _OrderDetailSheet(order: order, shopFuture: shopFuture),
  );
}

class _OrderDetailSheet extends StatelessWidget {
  const _OrderDetailSheet({required this.order, required this.shopFuture});

  final Map<String, dynamic> order;
  final Future<Shop> shopFuture;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final id = order["id"] as String? ?? "";
    final status = order["status"] as String? ?? "placed";
    final number = id.isEmpty ? "" : id.split("-").last.toUpperCase();
    final items = ((order["items"] as List?) ?? const []).cast<Map<String, dynamic>>();
    final total = order["totalPaise"] as int? ?? 0;
    final note = (order["note"] as String? ?? "").trim();
    final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
    final placed = DateTime.tryParse(order["createdAt"] as String? ?? "") ?? DateTime.tryParse(order["updatedAt"] as String? ?? "");
    final history = ((order["statusHistory"] as List?) ?? const [])
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final totalQty = items.fold<int>(0, (sum, item) => sum + ((item["qty"] as num?)?.toInt() ?? 1));
    final isOpen = status == "placed" || status == "confirmed" || status == "ready";
    final showProgress = isOpen || status == "completed";
    final cancelCopy = switch (status) {
      "cancelled" => "This order was cancelled.",
      "rejected" => "This order was rejected by the shop.",
      _ => "This order is ${status.replaceAll("_", " ")}.",
    };

    return SafeArea(
      key: const ValueKey("order-detail-sheet"),
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "ORDER DETAILS",
                          style: TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.3),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              id.isEmpty ? "Preorder" : "#$number",
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: ink) ??
                                  const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink),
                            ),
                            _OrderBadge(label: status.toUpperCase(), color: statusColor(status), textColor: statusTextColor(status)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: "Close",
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _OrderSectionTitle("PICKUP"),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cream,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.event_available_rounded, size: 20, color: primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pickup == null ? "Time not set" : _pickupAtFormat.format(pickup.toLocal()),
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  placed == null ? "Placed time not recorded" : "Placed ${_placedAtFormat.format(placed.toLocal())}",
                                  style: const TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const _OrderSectionTitle("ORDER PROGRESS"),
                    if (showProgress)
                      _OrderProgress(status: status, history: history)
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: statusColor(status).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: statusColor(status).withValues(alpha: 0.22)),
                        ),
                        child: Row(
                          children: [
                            Icon(status == "rejected" ? Icons.block_rounded : Icons.cancel_outlined, size: 18, color: statusTextColor(status)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cancelCopy,
                                style: TextStyle(color: statusTextColor(status), fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const _OrderSectionTitle("NOTE FOR THE COUNTER"),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: marigold.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: marigold.withValues(alpha: 0.32)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.sticky_note_2_outlined, size: 18, color: muted),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(note, style: const TextStyle(color: ink, fontSize: 13, height: 1.45)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    _OrderSectionTitle("ITEMS ($totalQty)"),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: line),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            if (i > 0) const Divider(height: 18),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    items[i]["name"] as String? ?? "",
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink, height: 1.35),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    "×${(items[i]["qty"] as num?)?.toInt() ?? 1}",
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w500),
                                  ),
                                ),
                                SizedBox(
                                  width: 80,
                                  child: Text(
                                    formatPaise(
                                      (items[i]["lineTotalPaise"] as num?)?.toInt() ??
                                          (((items[i]["pricePaise"] as num?)?.toInt() ?? 0) * ((items[i]["qty"] as num?)?.toInt() ?? 1)),
                                    ),
                                    textAlign: TextAlign.right,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const Divider(height: 22),
                          Row(
                            children: [
                              const Text("Total", style: TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              const Spacer(),
                              Text(formatPaise(total), style: TextStyle(color: primary, fontSize: 18, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const _OrderSectionTitle("PAYMENT & HELP"),
                    _OrderPaymentSection(order: order, shopFuture: shopFuture),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(color: paper, border: Border(top: BorderSide(color: line))),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const ValueKey("order-detail-close"),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text("Close", maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderBadge extends StatelessWidget {
  const _OrderBadge({required this.label, required this.color, this.textColor});

  final String label;
  final Color color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: textColor ?? color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.2),
      ),
    );
  }
}

class _OrderSectionTitle extends StatelessWidget {
  const _OrderSectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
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
    const steps = <(String, String, IconData)>[
      ("placed", "Placed", Icons.receipt_long_rounded),
      ("confirmed", "Confirmed", Icons.verified_rounded),
      ("ready", "Ready", Icons.shopping_bag_rounded),
      ("completed", "Completed", Icons.done_all_rounded),
    ];
    final current = steps.indexWhere((step) => step.$1 == status);
    if (current < 0) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    final times = <String, DateTime>{};
    for (final entry in history) {
      final key = entry["status"] as String?;
      final raw = entry["at"] as String? ?? entry["createdAt"] as String? ?? "";
      final at = DateTime.tryParse(raw);
      if (key != null && at != null) times.putIfAbsent(key, () => at.toLocal());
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
                    Expanded(child: Container(height: 2, color: i <= current ? accent : line)),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: i <= current ? accent : paper,
                        shape: BoxShape.circle,
                        border: Border.all(color: i <= current ? accent : line, width: 1.5),
                      ),
                      child: Icon(
                        i < current ? Icons.check_rounded : steps[i].$3,
                        size: 14,
                        color: i <= current ? readableTextOn(accent, preferred: paper) : muted.withValues(alpha: 0.55),
                      ),
                    ),
                    Expanded(child: Container(height: 2, color: i < current ? accent : line)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  steps[i].$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: i <= current ? ink : muted,
                    fontSize: 10,
                    fontWeight: i == current ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  times[steps[i].$1] == null ? "" : DateFormat("h:mm a").format(times[steps[i].$1]!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w500, height: 1.2),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _OrderPaymentSection extends StatelessWidget {
  const _OrderPaymentSection({required this.order, required this.shopFuture});

  final Map<String, dynamic> order;
  final Future<Shop> shopFuture;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return FutureBuilder<Shop>(
      future: shopFuture,
      builder: (context, snapshot) {
        final shop = snapshot.data;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.payments_outlined, size: 17, color: primary),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      "Pay at the counter when you collect this order.",
                      style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500, height: 1.4),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  WhatsAppAction(
                    number: shop?.whatsappNumber ?? "",
                    message: orderChatDraftFor(order, includeTotal: false),
                    label: "WhatsApp about this order",
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: primary.withValues(alpha: 0.35)),
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}