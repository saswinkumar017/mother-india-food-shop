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

  @override
  Widget build(BuildContext context) {
    final status = order["status"] as String? ?? "placed";
    final id = order["id"] as String? ?? "";
    final items = ((order["items"] as List?) ?? const []).cast<Map<String, dynamic>>();
    final total = order["totalPaise"] as int? ?? 0;
    final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
    final number = id.isEmpty ? "" : id.split("-").last.toUpperCase();
    return Container(
      padding: const EdgeInsets.all(16),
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
              color: const Color(0xFFF7F2E8),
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
          FutureBuilder<Shop>(
            future: shopFuture,
            builder: (context, snapshot) {
              final shop = snapshot.data;
              final hasUpi = shop != null && isValidUpiId(shop.upiId);
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.payments_outlined, size: 17, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            hasUpi
                                ? "Pay at the counter or open UPI for this order. Staff confirm every payment."
                                : "Pay at the counter when you collect this order.",
                            style: const TextStyle(color: muted, fontSize: 11.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (hasUpi)
                          UpiPayButton(
                            upiId: shop.upiId,
                            payeeName: shop.name,
                            note: number.isEmpty ? "Preorder" : "Preorder #$number",
                            amountPaise: total,
                            reference: id,
                            label: "Open UPI",
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(context).colorScheme.onPrimary,
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              side: BorderSide.none,
                              minimumSize: const Size(0, 44),
                            ),
                          ),
                        WhatsAppAction(
                          number: shop?.whatsappNumber ?? "",
                          message: id.isEmpty ? "Hi, I need help with my order" : "Hi, I need help with order $id",
                          label: "WhatsApp about this order",
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.primary,
                            side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35)),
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
    );
  }
}
