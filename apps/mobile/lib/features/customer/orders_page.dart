import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/auth_service.dart";
import "../../core/content_repository.dart";
import "../../core/theme.dart";

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.onOpenMenu, this.active = true});

  final VoidCallback onOpenMenu;

  /// The tab bar keeps every page mounted, so a newly placed preorder would
  /// otherwise stay invisible until a manual refresh. Reload on activation.
  final bool active;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late Future<PrivateSnapshot?> _data = _load();

  @override
  void didUpdateWidget(covariant OrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      setState(() => _data = _load(refresh: true));
    }
  }

  Future<PrivateSnapshot?> _load({bool refresh = false}) async {
    final uid = authService.current.value?.uid ?? "";
    if (uid.isEmpty) return null;
    return contentRepository.me(uid: uid, refresh: refresh);
  }

  Future<void> _reload() async {
    setState(() => _data = _load(refresh: true));
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My orders"),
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
            return const Center(child: CircularProgressIndicator(color: brand));
          }
          final account = snapshot.data;
          if (account == null) {
            return RefreshIndicator(
              color: brand,
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(28),
                children: [
                  const SizedBox(height: 60),
                  const Icon(Icons.cloud_off_rounded, size: 46, color: muted),
                  const SizedBox(height: 14),
                  const Text(
                    "Orders unavailable",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Your orders could not be read, so this is not the same as having none.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  Center(child: OutlinedButton(onPressed: _reload, child: const Text("Try again"))),
                ],
              ),
            );
          }
          final orders = account.orders;
          return RefreshIndicator(
            color: brand,
            onRefresh: _reload,
            child: orders.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(28),
                    children: [
                      const SizedBox(height: 60),
                      const Icon(Icons.receipt_long_outlined, size: 46, color: muted),
                      const SizedBox(height: 14),
                      const Text("No preorders yet", textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      const Text(
                        "Pick something from the counter and it will appear here, with its pickup slot.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 13, height: 1.5),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(onPressed: widget.onOpenMenu, child: const Text("Browse the menu")),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                    itemCount: orders.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => index == 0
                        ? Text(
                            "Saved ${DateFormat("dd MMM · hh:mm a").format(account.savedAt.toLocal())}",
                            style: const TextStyle(color: muted, fontSize: 11),
                          )
                        : _OrderCard(order: orders[index - 1]),
                  ),
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final status = order["status"] as String? ?? "placed";
    final items = ((order["items"] as List?) ?? const []).cast<Map<String, dynamic>>();
    final total = order["totalPaise"] as int? ?? 0;
    final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor(status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(color: statusColor(status), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                ),
              ),
              const Spacer(),
              Text(
                pickup == null ? "" : DateFormat("dd MMM · hh:mm a").format(pickup.toLocal()),
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Text("${item["qty"]} ×", style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(item["name"] as String? ?? "", style: const TextStyle(fontSize: 13.5))),
                  Text(formatPaise((item["lineTotalPaise"] as int?) ?? ((item["pricePaise"] as int? ?? 0) * (item["qty"] as int? ?? 1))), style: const TextStyle(fontSize: 12.5)),
                ],
              ),
            ),
          const Divider(height: 22),
          Row(
            children: [
              const Text("Total", style: TextStyle(color: muted, fontSize: 12)),
              const Spacer(),
              Text(formatPaise(total), style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 16)),
            ],
          ),
        ],
      ),
    );
  }
}
