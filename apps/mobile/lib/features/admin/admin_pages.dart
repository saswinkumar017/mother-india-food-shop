import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/app_update.dart";
import "../../core/app_update_card.dart";
import "../../core/auth_service.dart";
import "../../core/campaign_scope.dart";
import "../../core/contact.dart";
import "../../core/contact_actions.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/images.dart";
import "../../core/new_year_campaign.dart";
import "../../core/theme.dart";
import "../chat/chat_page.dart";
import "admin_helpers.dart";
import "campaign_editor.dart";
import "stock_status_picker.dart";

List<Map<String, dynamic>> rows(Map<String, dynamic> data, String key) =>
    ((data[key] as List?) ?? const []).cast<Map<String, dynamic>>();

Future<bool> confirmAction(
  BuildContext context,
  String title,
  Future<void> Function() action, {
  String success = "Saved.",
  String body = "Continue?",
  String confirmLabel = "Continue",
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: brand) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await action();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(success)));
    }
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(apiErrorMessage(error)), backgroundColor: brand));
    }
    return false;
  }
}

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({
    super.key,
    this.onOpenOrders,
    this.onOpenProducts,
    this.onOpenCustomers,
    this.active = true,
    this.refreshToken = 0,
  });

  final VoidCallback? onOpenOrders;
  final VoidCallback? onOpenProducts;
  final VoidCallback? onOpenCustomers;
  final bool active;
  final int refreshToken;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/dashboard");

  @override
  void didUpdateWidget(covariant AdminDashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.active && widget.active) || oldWidget.refreshToken != widget.refreshToken) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _data = apiClient.get("/admin/dashboard");
    });
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Dashboard unavailable",
            body: "The API did not answer. Check the connection and try again.",
            action: OutlinedButton(
              onPressed: _refresh,
              style: surfaceOutlinedButtonStyle(context),
              child: const Text("Try again"),
            ),
          );
        }
        final data = snapshot.data ?? {};
        final name = authService.current.value?.name.split(" ").first ?? "there";
        // The dashboard hero follows the active campaign, so the admin console
        // never shows a hardcoded maroon card while a festival is published.
        final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
        final heroText = readableTextOn(palette.primary, preferred: paper);
        final heroSoft = heroText.withValues(alpha: 0.72);
        return RefreshIndicator(
          color: surfaceAccent(context),
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(18, 8, 18, floatingNavClearance(context)),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      palette.primary,
                      Color.lerp(palette.primary, palette.accent, 0.18)!,
                      Color.lerp(palette.primary, palette.accent, 0.42)!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            "TODAY AT THE COUNTER",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: palette.accent, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.6),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          DateFormat("hh:mm a").format(DateTime.now()),
                          style: TextStyle(color: heroSoft, fontSize: 10.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text("Namaskaram, $name.",
                        style: TextStyle(color: heroText, fontSize: 22, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat("EEEE, dd MMMM").format(DateTime.now()),
                      style: TextStyle(color: heroSoft, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    Text("Revenue today", style: TextStyle(color: heroSoft, fontSize: 10.5)),
                    const SizedBox(height: 2),
                    Text(
                      formatPaise((data["todayRevenuePaise"] as num?)?.toInt() ?? 0),
                      style: TextStyle(color: heroText, fontSize: 34, fontWeight: FontWeight.w700, height: 1.05),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _Metric(
                label: "Active customers",
                value: "${(data["activeCustomers"] as num?)?.toInt() ?? 0}",
                caption: "can order now",
                icon: Icons.how_to_reg_rounded,
                // This metric card is cream paper, so the icon needs the dark
                // campaign primary, not the gold accent meant for dark surfaces.
                accent: Theme.of(context).colorScheme.primary,
                wide: true,
                onTap: widget.onOpenCustomers,
              ),
              const SizedBox(height: 22),
              Text("Jump to",
                  style:
                      Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                      child: _Shortcut(icon: Icons.receipt_long_rounded, label: "Orders", onTap: widget.onOpenOrders)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _Shortcut(
                          icon: Icons.people_outline_rounded, label: "Customers", onTap: widget.onOpenCustomers)),
                  const SizedBox(width: 8),
                  Expanded(
                      child:
                          _Shortcut(icon: Icons.inventory_2_rounded, label: "Catalogue", onTap: widget.onOpenProducts)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.accent,
    this.onTap,
    this.wide = false,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;
  final VoidCallback? onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration:
            BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, color: accent, size: 18),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: wide ? 18 : 20, fontWeight: FontWeight.w700, color: ink),
                  ),
                  Text(caption, style: const TextStyle(color: muted, fontSize: 9.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration:
            BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
        child: Column(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 21),
            const SizedBox(height: 6),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _AdminEmpty extends StatelessWidget {
  const _AdminEmpty({required this.icon, required this.title, required this.body, required this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: surfaceMuted(context)),
            const SizedBox(height: 12),
            Text(title,
                style:
                    Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 6),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(color: surfaceMuted(context), fontSize: 12.5, height: 1.5)),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key, this.active = true, this.refreshToken = 0});

  final bool active;
  final int refreshToken;

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/orders");
  final Set<String> _moving = {};
  final TextEditingController _search = TextEditingController();
  String _query = "";
  String _filter = "open";

  // Inline row buttons must opt out of the form theme's full-width minimum.
  static final ButtonStyle _cardActionStyle = FilledButton.styleFrom(
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
  );

  @override
  void didUpdateWidget(covariant AdminOrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.active && widget.active) || oldWidget.refreshToken != widget.refreshToken) {
      refresh();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final next = apiClient.get("/admin/orders");
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
  }

  Future<void> move(String id, String status) async {
    if (id.isEmpty || _moving.contains(id)) return;
    setState(() => _moving.add(id));
    try {
      await apiClient.post("/orders/$id/status", {"status": status});
      await refresh();
      if (!mounted) return;
      final message = switch (status) {
        "confirmed" => "Order confirmed.",
        "ready" => "Order marked ready for pickup.",
        "completed" => "Order completed.",
        "cancelled" => "Order cancelled.",
        _ => "Order updated.",
      };
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(apiErrorMessage(error)), backgroundColor: brand));
      }
    } finally {
      if (mounted) setState(() => _moving.remove(id));
    }
  }

  Future<void> cancelOrder(Map<String, dynamic> order) async {
    final id = order["id"] as String? ?? "";
    if (id.isEmpty || _moving.contains(id)) return;
    final name = (order["customerName"] as String? ?? "").trim();
    final code = adminOrderShortCode(id);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Cancel $code?"),
        content: Text(
          "${name.isEmpty ? "The customer" : name}'s preorder will be marked cancelled and will not be prepared. This cannot be undone.",
        ),
        actions: [
          TextButton(
            key: const ValueKey("admin-order-cancel-keep"),
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Keep order"),
          ),
          FilledButton(
            key: const ValueKey("admin-order-cancel-confirm"),
            style: FilledButton.styleFrom(backgroundColor: brand),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Cancel order"),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await move(id, "cancelled");
  }

  Future<void> _openDetail(Map<String, dynamic> order) async {
    final id = order["id"] as String? ?? "";
    final status = order["status"] as String? ?? "placed";
    final next = adminOrderNextStatus(status);
    final busy = _moving.contains(id);
    final canCancel = status == "placed" || status == "confirmed";
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => _OrderDetailSheet(
        order: order,
        busy: busy,
        nextStatus: next,
        onAdvance: next.isEmpty
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                move(id, next);
              },
        onCancel: canCancel
            ? () {
                Navigator.of(sheetContext).pop();
                cancelOrder(order);
              }
            : null,
      ),
    );
  }

  bool _matchesFilter(String status, String filter) => switch (filter) {
        "all" => true,
        "open" => adminOrderIsOpen(status),
        "cancelled" => status == "cancelled" || status == "rejected",
        _ => status == filter,
      };

  int _orderGroup(String status) => switch (status) {
        "ready" => 0,
        "confirmed" => 1,
        "placed" => 2,
        "completed" => 3,
        _ => 4,
      };

  DateTime? _orderTime(Map<String, dynamic> order, String key) =>
      DateTime.tryParse(order[key]?.toString() ?? "")?.toLocal();

  int _compareOrders(Map<String, dynamic> a, Map<String, dynamic> b) {
    final sa = a["status"]?.toString() ?? "";
    final sb = b["status"]?.toString() ?? "";
    final group = _orderGroup(sa).compareTo(_orderGroup(sb));
    if (group != 0) return group;
    // Open work is ordered by the next pickup slot; history is newest first.
    if (_orderGroup(sa) <= 2) {
      final pa = _orderTime(a, "pickupAt");
      final pb = _orderTime(b, "pickupAt");
      if (pa != null && pb != null) {
        final byPickup = pa.compareTo(pb);
        if (byPickup != 0) return byPickup;
      } else if (pa != null) {
        return -1;
      } else if (pb != null) {
        return 1;
      }
    }
    final ua = _orderTime(a, "updatedAt") ?? DateTime.fromMillisecondsSinceEpoch(0);
    final ub = _orderTime(b, "updatedAt") ?? DateTime.fromMillisecondsSinceEpoch(0);
    return ub.compareTo(ua);
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = "");
  }

  void _showAllOrders() {
    _search.clear();
    setState(() {
      _query = "";
      _filter = "all";
    });
  }

  Widget _emptyFiltered(BuildContext context) {
    final hasQuery = _query.trim().isNotEmpty;
    final title = hasQuery
        ? "No matching orders"
        : _filter == "open"
            ? "No open orders"
            : "No orders in this view";
    final body = hasQuery
        ? "Try another customer, phone number, order code or item."
        : _filter == "open"
            ? "Everything in the queue is completed or cancelled."
            : "Choose All to see every preorder on record.";
    return Padding(
      padding: const EdgeInsets.only(top: 34),
      child: Column(
        children: [
          Icon(hasQuery ? Icons.search_off_rounded : Icons.inbox_outlined, size: 42, color: surfaceMuted(context)),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
          const SizedBox(height: 5),
          Text(body,
              textAlign: TextAlign.center,
              style: TextStyle(color: surfaceMuted(context), fontSize: 12.5, height: 1.45)),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: hasQuery ? _clearSearch : _showAllOrders,
            style: surfaceOutlinedButtonStyle(context),
            child: Text(hasQuery ? "Clear search" : "Show all orders"),
          ),
        ],
      ),
    );
  }

  Widget _summaryHero(
    BuildContext context, {
    required int openCount,
    required int todayPickups,
    required int newCount,
    required int confirmedCount,
    required int readyCount,
  }) {
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final heroText = readableTextOn(palette.primary, preferred: paper);
    final soft = heroText.withValues(alpha: 0.74);
    final eyebrow = readableTextOn(palette.primary, preferred: palette.accent);
    final subtitle = openCount == 0
        ? "New preorders will appear here as customers check out."
        : todayPickups == 0
            ? "No pickups scheduled for today"
            : "$todayPickups ${todayPickups == 1 ? "pickup" : "pickups"} scheduled for today";
    return Container(
      key: const ValueKey("admin-orders-summary"),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            palette.primary,
            Color.lerp(palette.primary, palette.accent, 0.24)!,
            Color.lerp(palette.primary, palette.accent, 0.42)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "PREORDER QUEUE",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: eyebrow, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.5),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                DateFormat("EEE, d MMM").format(DateTime.now()),
                style: TextStyle(color: soft, fontSize: 10.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            openCount == 0 ? "Queue is clear" : "$openCount open ${openCount == 1 ? "order" : "orders"}",
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: heroText, fontSize: 23, height: 1.15),
          ),
          const SizedBox(height: 3),
          Text(subtitle, style: TextStyle(color: soft, fontSize: 11.5)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _OrderStat(label: "New", value: newCount, ink: heroText, soft: soft)),
              const SizedBox(width: 8),
              Expanded(child: _OrderStat(label: "Confirmed", value: confirmedCount, ink: heroText, soft: soft)),
              const SizedBox(width: 8),
              Expanded(child: _OrderStat(label: "Ready", value: readyCount, ink: heroText, soft: soft)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterStrip(BuildContext context, Map<String, int> counts) {
    const filters = <(String, String)>[
      ("all", "All"),
      ("open", "Open"),
      ("placed", "New"),
      ("confirmed", "Confirmed"),
      ("ready", "Ready"),
      ("completed", "Completed"),
      ("cancelled", "Cancelled"),
    ];
    final primary = Theme.of(context).colorScheme.primary;
    final selectedInk = readableTextOn(primary, preferred: paper);
    return SizedBox(
      height: 48,
      child: ListView.separated(
        key: const ValueKey("admin-orders-filters"),
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (key, label) = filters[index];
          final selected = _filter == key;
          return ChoiceChip(
            key: ValueKey("admin-orders-filter-$key"),
            label: Text("$label ${counts[key] ?? 0}"),
            selected: selected,
            onSelected: (_) => setState(() => _filter = key),
            showCheckmark: false,
            selectedColor: primary,
            backgroundColor: paper,
            side: BorderSide(color: selected ? primary : line),
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? selectedInk : ink,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Orders unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(
                onPressed: refresh, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
          );
        }
        final orders = rows(snapshot.data ?? {}, "orders");
        if (orders.isEmpty) {
          return RefreshIndicator(
            color: surfaceAccent(context),
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(28),
              children: [
                const SizedBox(height: 60),
                Icon(Icons.receipt_long_outlined, size: 42, color: surfaceMuted(context)),
                const SizedBox(height: 12),
                Text(
                  "No preorders yet.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  "New orders appear here as customers place them.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: surfaceMuted(context), fontSize: 12.5),
                ),
              ],
            ),
          );
        }

        String statusOf(Map<String, dynamic> order) => order["status"] as String? ?? "placed";
        int countWhere(bool Function(String status) test) => orders.where((order) => test(statusOf(order))).length;
        final counts = <String, int>{
          "all": orders.length,
          "open": countWhere(adminOrderIsOpen),
          "placed": countWhere((status) => status == "placed"),
          "confirmed": countWhere((status) => status == "confirmed"),
          "ready": countWhere((status) => status == "ready"),
          "completed": countWhere((status) => status == "completed"),
          "cancelled": countWhere((status) => status == "cancelled" || status == "rejected"),
        };
        final now = DateTime.now();
        final todayPickups = orders
            .where((order) => adminOrderIsOpen(statusOf(order)) && adminOrderIsPickupToday(order["pickupAt"], now: now))
            .length;
        final visible = orders
            .where((order) => _matchesFilter(statusOf(order), _filter) && matchesAdminOrderQuery(order, _query))
            .toList()
          ..sort(_compareOrders);

        final header = <Widget>[
          _summaryHero(
            context,
            openCount: counts["open"] ?? 0,
            todayPickups: todayPickups,
            newCount: counts["placed"] ?? 0,
            confirmedCount: counts["confirmed"] ?? 0,
            readyCount: counts["ready"] ?? 0,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextField(
              key: const ValueKey("admin-orders-search"),
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: "Search customer, phone, order or item",
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: "Clear search",
                        onPressed: _clearSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _filterStrip(context, counts),
          ),
          if (_query.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(
                "${visible.length} ${visible.length == 1 ? "match" : "matches"} for \"${_query.trim()}\"",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted, fontSize: 11.5),
              ),
            ),
        ];
        final bodyCount = visible.isEmpty ? 1 : visible.length;
        return RefreshIndicator(
          color: surfaceAccent(context),
          onRefresh: refresh,
          child: ListView.builder(
            key: const PageStorageKey("admin-orders-list"),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 10, 16, floatingNavClearance(context)),
            itemCount: header.length + bodyCount,
            itemBuilder: (context, index) {
              if (index < header.length) return header[index];
              if (visible.isEmpty) return _emptyFiltered(context);
              final order = visible[index - header.length];
              final id = order["id"] as String? ?? "";
              final status = statusOf(order);
              final next = adminOrderNextStatus(status);
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _OrderCard(
                  order: order,
                  status: status,
                  nextStatus: next,
                  busy: _moving.contains(id),
                  onOpen: () => _openDetail(order),
                  onAdvance: next.isEmpty ? null : () => move(id, next),
                  actionStyle: _cardActionStyle,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _OrderStat extends StatelessWidget {
  const _OrderStat({required this.label, required this.value, required this.ink, required this.soft});

  final String label;
  final int value;
  final Color ink;
  final Color soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ink.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("$value", style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w700, height: 1.1)),
          const SizedBox(height: 1),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: soft, fontSize: 9.5, fontWeight: FontWeight.w600)),
        ],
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

class _OrderAvatar extends StatelessWidget {
  const _OrderAvatar({required this.name, this.size = 38});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final initials = _orderInitials(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: primary.withValues(alpha: 0.10), shape: BoxShape.circle),
      child: Text(
        initials,
        style: TextStyle(color: primary, fontSize: size * 0.34, fontWeight: FontWeight.w800),
      ),
    );
  }
}

String _orderInitials(String name) {
  final parts = name.trim().split(RegExp(r"\s+")).where((part) => part.isNotEmpty).toList();
  if (parts.isEmpty) return "?";
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts[1].characters.first).toUpperCase();
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.status,
    required this.nextStatus,
    required this.busy,
    required this.onOpen,
    required this.onAdvance,
    required this.actionStyle,
  });

  final Map<String, dynamic> order;
  final String status;
  final String nextStatus;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback? onAdvance;
  final ButtonStyle actionStyle;

  @override
  Widget build(BuildContext context) {
    final id = order["id"] as String? ?? "";
    final code = adminOrderShortCode(id);
    final name =
        (order["customerName"] as String? ?? "").trim().isEmpty ? "Customer" : (order["customerName"] as String).trim();
    final phone = (order["customerPhone"] as String? ?? "").trim();
    final note = (order["note"] as String? ?? "").trim();
    final items = adminOrderItems(order);
    final totalPaise = (order["totalPaise"] as num?)?.toInt() ?? 0;
    final itemCount = items.fold<int>(0, (sum, item) => sum + ((item["qty"] as num?)?.toInt() ?? 1));
    final preview = items.take(2).map((item) {
      final qty = (item["qty"] as num?)?.toInt() ?? 1;
      return "${qty}x ${item["name"] ?? "Item"}";
    }).join(", ");
    final itemSummary = items.isEmpty
        ? "No items listed"
        : "$itemCount ${itemCount == 1 ? "item" : "items"} - $preview${items.length > 2 ? " +${items.length - 2} more" : ""}";
    final pickupRaw = order["pickupAt"];
    final pickup = DateTime.tryParse(pickupRaw?.toString() ?? "")?.toLocal();
    final pickupToday = adminOrderIsPickupToday(pickupRaw);
    final overdue = adminOrderIsOpen(status) && pickup != null && pickup.isBefore(DateTime.now());
    final primary = Theme.of(context).colorScheme.primary;

    return Material(
      key: ValueKey("admin-order-$id"),
      color: paper,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: status == "ready" ? statusColor(status).withValues(alpha: 0.45) : line),
      ),
      child: InkWell(
        onTap: busy ? null : onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 3, color: statusColor(status)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          code,
                          style:
                              TextStyle(color: primary, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.4),
                        ),
                      ),
                      if (note.isNotEmpty) ...[
                        const SizedBox(width: 7),
                        const Icon(Icons.sticky_note_2_outlined, size: 14, color: muted),
                      ],
                      const Spacer(),
                      const SizedBox(width: 8),
                      Flexible(
                        child: _OrderBadge(
                          label: adminOrderStatusLabel(status),
                          color: statusColor(status),
                          textColor: statusTextColor(status),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _OrderAvatar(name: name),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              phone.isEmpty ? "No phone on account" : phone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: muted, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text("TOTAL",
                              style: TextStyle(
                                  color: muted, fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
                          const SizedBox(height: 1),
                          Text(
                            formatPaise(totalPaise),
                            style: TextStyle(color: primary, fontSize: 16, fontWeight: FontWeight.w800, height: 1.15),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: cream,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: line),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.event_rounded, size: 16, color: primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "PICKUP",
                                style: TextStyle(
                                    color: muted, fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 1),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                adminOrderPickupLabel(pickupRaw),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink),
                              ),
                            ],
                          ),
                        ),
                        if (overdue) ...[
                          const SizedBox(width: 6),
                          const _OrderBadge(label: "PAST DUE", color: brand, textColor: brand),
                        ] else if (pickupToday) ...[
                          const SizedBox(width: 6),
                          _OrderBadge(label: "TODAY", color: statusColor("ready"), textColor: statusTextColor("ready")),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.inventory_2_outlined, size: 15, color: muted),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          itemSummary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: ink, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(Icons.sticky_note_2_outlined, size: 14, color: muted),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted, fontSize: 11.5, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (busy)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(minHeight: 4, color: primary, backgroundColor: line),
                      ),
                    )
                  else
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: onOpen,
                          icon: const Icon(Icons.visibility_outlined, size: 16),
                          label: const Text("Details"),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            foregroundColor: primary,
                            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (nextStatus.isNotEmpty && onAdvance != null)
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton(
                                key: ValueKey("admin-order-action-$id"),
                                onPressed: onAdvance,
                                style: actionStyle,
                                child: Text(
                                  adminOrderActionLabel(nextStatus),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderDetailSheet extends StatelessWidget {
  const _OrderDetailSheet({
    required this.order,
    required this.busy,
    required this.nextStatus,
    required this.onAdvance,
    required this.onCancel,
  });

  final Map<String, dynamic> order;
  final bool busy;
  final String nextStatus;
  final VoidCallback? onAdvance;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final id = order["id"] as String? ?? "";
    final status = order["status"] as String? ?? "placed";
    final code = adminOrderShortCode(id);
    final name =
        (order["customerName"] as String? ?? "").trim().isEmpty ? "Customer" : (order["customerName"] as String).trim();
    final phone = (order["customerPhone"] as String? ?? "").trim();
    final note = (order["note"] as String? ?? "").trim();
    final items = adminOrderItems(order);
    final totalPaise = (order["totalPaise"] as num?)?.toInt() ?? 0;
    final totalQty = items.fold<int>(0, (sum, item) => sum + ((item["qty"] as num?)?.toInt() ?? 1));
    final pickupRaw = order["pickupAt"];
    final pickup = DateTime.tryParse(pickupRaw?.toString() ?? "")?.toLocal();
    final pickupToday = adminOrderIsPickupToday(pickupRaw);
    final overdue = adminOrderIsOpen(status) && pickup != null && pickup.isBefore(DateTime.now());
    final statusText = adminOrderStatusLabel(status);
    final history = <Map<String, dynamic>>[];
    for (final event in (order["statusHistory"] as List?) ?? const []) {
      if (event is Map) history.add(event.map((key, value) => MapEntry(key.toString(), value)));
    }
    final created = DateTime.tryParse(order["createdAt"]?.toString() ?? "")?.toLocal();
    final placedLine =
        created == null ? "Placed time not recorded" : "Placed ${DateFormat("d MMM, h:mm a").format(created)}";
    final nextLabel = adminOrderActionLabel(nextStatus);
    final nextIcon = switch (nextStatus) {
      "confirmed" => Icons.verified_rounded,
      "ready" => Icons.shopping_bag_rounded,
      "completed" => Icons.done_all_rounded,
      _ => Icons.arrow_forward_rounded,
    };

    return SafeArea(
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
                          style:
                              TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.3),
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
                                  ?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
                            ),
                            _OrderBadge(
                              label: statusText,
                              color: statusColor(status),
                              textColor: statusTextColor(status),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: "Close",
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _OrderSectionTitle("CUSTOMER"),
                    Row(
                      children: [
                        _OrderAvatar(name: name, size: 40),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink)),
                              const SizedBox(height: 2),
                              Text(
                                phone.isEmpty ? "No phone on account" : phone,
                                style: const TextStyle(color: muted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const _OrderSectionTitle("PICKUP"),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cream,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: line),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.event_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  adminOrderPickupLabel(pickupRaw),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink),
                                ),
                                const SizedBox(height: 2),
                                Text(placedLine, style: const TextStyle(color: muted, fontSize: 11.5)),
                              ],
                            ),
                          ),
                          if (overdue)
                            const _OrderBadge(label: "PAST DUE", color: brand, textColor: brand)
                          else if (pickupToday)
                            _OrderBadge(
                                label: "TODAY", color: statusColor("ready"), textColor: statusTextColor("ready")),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (adminOrderIsOpen(status) || status == "completed") ...[
                      const _OrderSectionTitle("ORDER PROGRESS"),
                      _OrderProgress(status: status, history: history),
                    ] else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: statusColor(status).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: statusColor(status).withValues(alpha: 0.24)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              status == "rejected" ? Icons.block_rounded : Icons.cancel_outlined,
                              size: 18,
                              color: statusTextColor(status),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                statusText == "Rejected"
                                    ? "This preorder was rejected."
                                    : "This preorder was cancelled.",
                                style: TextStyle(
                                    color: statusTextColor(status), fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const _OrderSectionTitle("KITCHEN NOTE"),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: marigold.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: marigold.withValues(alpha: 0.32)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.sticky_note_2_outlined, size: 17, color: statusTextColor("ready")),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(note, style: const TextStyle(color: ink, fontSize: 13, height: 1.45)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _OrderSectionTitle("ITEMS ($totalQty)"),
                        const Spacer(),
                        Text(
                          "${items.length} ${items.length == 1 ? "line" : "lines"}",
                          style: const TextStyle(color: muted, fontSize: 11),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: line),
                      ),
                      child: Column(
                        children: [
                          if (items.isEmpty)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text("Item details unavailable.", style: TextStyle(color: muted, fontSize: 12.5)),
                            )
                          else
                            for (var i = 0; i < items.length; i++) ...[
                              if (i > 0) const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      items[i]["name"] as String? ?? "Item",
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12.5, fontWeight: FontWeight.w600, color: ink, height: 1.35),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 34,
                                    child: Text(
                                      "x${(items[i]["qty"] as num?)?.toInt() ?? 1}",
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: muted, fontSize: 12),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 80,
                                    child: Text(
                                      formatPaise((items[i]["lineTotalPaise"] as num?)?.toInt() ?? 0),
                                      textAlign: TextAlign.right,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink),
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
                              const Text("Total",
                                  style: TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              const Spacer(),
                              Text(
                                formatPaise(totalPaise),
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (whatsappTargetDigits(phone) != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: WhatsAppAction(
                          number: phone,
                          message: "Hi, this is Mother India Food Shop about your preorder.",
                          label: "WhatsApp customer",
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            foregroundColor: brand,
                            side: const BorderSide(color: line),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: paper,
                border: Border(top: BorderSide(color: line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (nextStatus.isNotEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey("admin-order-detail-action"),
                        onPressed: busy ? null : onAdvance,
                        icon: Icon(nextIcon, size: 18),
                        label: Text(nextLabel),
                      ),
                    ),
                  if (nextStatus.isNotEmpty && onCancel != null) const SizedBox(height: 8),
                  if (onCancel != null)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const ValueKey("admin-order-detail-cancel"),
                        onPressed: busy ? null : onCancel,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          foregroundColor: brand,
                          side: BorderSide(color: brand.withValues(alpha: 0.35)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text("Cancel order"),
                      ),
                    ),
                  if (nextStatus.isEmpty && onCancel == null)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        key: const ValueKey("admin-order-detail-close"),
                        onPressed: () => Navigator.pop(context),
                        child: const Text("Close"),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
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
    final accent = statusColor(status);
    final accentInk = readableTextOn(accent, preferred: paper);
    final activeLine = statusTextColor(status);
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
                        color: i <= current ? accent : paper,
                        border: Border.all(color: i <= current ? accent : line, width: 1.5),
                      ),
                      child: Center(
                        child: Icon(
                          i < current ? Icons.check_rounded : steps[i].$3,
                          size: 14,
                          color: i <= current ? accentInk : muted.withValues(alpha: 0.55),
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
                    fontSize: 10,
                    fontWeight: i == current ? FontWeight.w800 : FontWeight.w600,
                    color: i <= current ? ink : muted,
                  ),
                ),
                const SizedBox(height: 1),
                SizedBox(
                  height: 13,
                  child: Text(
                    times[steps[i].$1] == null ? "" : DateFormat("h:mm a").format(times[steps[i].$1]!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 8.5, color: muted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key, this.active = true, this.refreshToken = 0, this.pickProductImage});

  final bool active;
  final int refreshToken;
  final Future<CampaignPickedImage?> Function()? pickProductImage;

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  late Future<List<Object>> _data = _load();
  final _search = TextEditingController();
  String _query = "";
  String _statusFilter = "all";

  @override
  void didUpdateWidget(covariant AdminProductsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.active && widget.active) || oldWidget.refreshToken != widget.refreshToken) {
      refresh();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Object>> _load() async {
    final results = await Future.wait<Map<String, dynamic>>([
      apiClient.get("/admin/products"),
      apiClient.get("/catalog"),
    ]);
    return results;
  }

  Future<void> refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = "");
  }

  Future<void> _openEditor(Map<String, dynamic>? product, List<Map<String, dynamic>> categories) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _ProductEditorSheet(
        product: product,
        categories: categories,
        pickImage: widget.pickProductImage,
      ),
    );
    if (!mounted || result == null) return;
    await refresh();
    if (!mounted || result != "saved") return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(product == null ? "Product added." : "Product saved.")));
  }

  Future<void> _openCategories() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _CategoriesSheet(onChanged: refresh),
    );
  }

  Widget _emptyCatalogue(List<Map<String, dynamic>> categories) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _AdminNoticeCard(
        icon: Icons.inventory_2_outlined,
        title: "No products yet",
        body: categories.isEmpty
            ? "Add a menu category first. Every product here needs one."
            : "Add the first item so it appears on the menu.",
        action: FilledButton.icon(
          onPressed: categories.isEmpty ? _openCategories : () => _openEditor(null, categories),
          icon: Icon(categories.isEmpty ? Icons.category_outlined : Icons.add_rounded),
          label: Text(categories.isEmpty ? "Add a category" : "Add the first product",
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> product, List<Map<String, dynamic>> categories) {
    final category = categories.firstWhere(
      (item) => item["id"] == product["categoryId"],
      orElse: () => const <String, dynamic>{},
    );
    final categoryName = (category["name"] as String? ?? "").trim();
    final availability = normaliseStockStatus(
      product["availability"] ?? ((product["isAvailable"] == true) ? "available" : "sold_out"),
    );
    final price = (product["pricePaise"] as num?)?.toInt() ?? 0;
    final name = product["name"] as String? ?? "";
    final id = product["id"] as String? ?? "";
    final image = (product["imageUrl"] as String? ?? "").trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            onTap: () => _openEditor(product, categories),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: image.isEmpty
                          ? const ColoredBox(
                              color: line,
                              child: Center(child: Icon(Icons.bakery_dining_outlined, color: muted)),
                            )
                          : CounterImage(path: image, radius: 12, scrim: false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          categoryName.isEmpty ? "Uncategorised" : categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(formatPaise(price),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                  const Icon(Icons.chevron_right_rounded, color: muted, size: 20),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: StockStatusPicker(
              initialStatus: availability,
              onSet: (status) => apiClient.patch("/admin/products/$id", {"availability": status}),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Object>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Scaffold(body: Center(child: CircularProgressIndicator(color: surfaceAccent(context))));
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: _AdminEmpty(
              icon: Icons.cloud_off_rounded,
              title: "Catalogue unavailable",
              body: apiErrorMessage(snapshot.error!),
              action: OutlinedButton(
                  onPressed: refresh, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
            ),
          );
        }
        final products = rows(snapshot.data![0] as Map<String, dynamic>, "products");
        final catalog = snapshot.data![1] as Map<String, dynamic>;
        final categories = ((catalog["categories"] as List?) ?? const []).cast<Map<String, dynamic>>();
        final filtered = products
            .where(
              (product) =>
                  matchesProductQuery(product, _query) &&
                  (_statusFilter == "all" ||
                      normaliseStockStatus(
                            product["availability"] ?? ((product["isAvailable"] == true) ? "available" : "sold_out"),
                          ) ==
                          _statusFilter),
            )
            .toList();
        return Scaffold(
          floatingActionButton: categories.isEmpty
              ? null
              : Padding(
                  // The shell extends its body behind the floating nav pill,
                  // so lift the add button clear of the bar.
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                  child: FloatingActionButton.extended(
                    onPressed: () => _openEditor(null, categories),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text("New product"),
                  ),
                ),
          body: RefreshIndicator(
            color: surfaceAccent(context),
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 12, 16, floatingNavClearance(context) + 72),
              children: [
                _ManageCategoriesCard(count: categories.length, onTap: _openCategories),
                const SizedBox(height: 12),
                if (products.isNotEmpty) ...[
                  TextField(
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: "Search products",
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: "Clear search",
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Builder(
                        builder: (context) {
                          final selected = _statusFilter == "all";
                          final onSelected = Theme.of(context).colorScheme.onPrimary;
                          return ChoiceChip(
                            avatar: Icon(Icons.select_all_rounded, size: 16, color: selected ? onSelected : muted),
                            label: const Text("All"),
                            labelStyle: TextStyle(
                              fontSize: 13,
                              color: selected ? onSelected : ink,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                            ),
                            showCheckmark: false,
                            selected: selected,
                            onSelected: (_) => setState(() => _statusFilter = "all"),
                          );
                        },
                      ),
                      for (final status in stockStatuses) ...[
                        Builder(
                          builder: (context) {
                            final selected = _statusFilter == status.key;
                            final onStatus = readableTextOn(status.color, preferred: ink);
                            return ChoiceChip(
                              avatar: Icon(status.icon, size: 16, color: selected ? onStatus : muted),
                              label: Text(status.label),
                              labelStyle: TextStyle(
                                fontSize: 13,
                                color: selected ? onStatus : ink,
                                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                              ),
                              showCheckmark: false,
                              selected: selected,
                              selectedColor: status.color,
                              onSelected: (_) => setState(() => _statusFilter = status.key),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _query.isEmpty && _statusFilter == "all"
                        ? "${products.length} products"
                        : "${filtered.length} of ${products.length} products",
                    style: TextStyle(
                        color: surfaceMuted(context), fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 8),
                ],
                if (products.isEmpty)
                  _emptyCatalogue(categories)
                else if (filtered.isEmpty)
                  _AdminNoticeCard(
                    icon: Icons.search_off_rounded,
                    title: "No products match",
                    body: 'Nothing matches "$_query". Try part of the English or Tamil name.',
                    action: TextButton(onPressed: _clearSearch, child: const Text("Clear search")),
                  )
                else
                  for (final product in filtered) _productCard(product, categories),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProductEditorSheet extends StatefulWidget {
  const _ProductEditorSheet({required this.product, required this.categories, this.pickImage});

  final Map<String, dynamic>? product;
  final List<Map<String, dynamic>> categories;
  final Future<CampaignPickedImage?> Function()? pickImage;

  @override
  State<_ProductEditorSheet> createState() => _ProductEditorSheetState();
}

class _ProductEditorSheetState extends State<_ProductEditorSheet> {
  late final bool _isNew = widget.product == null;
  late final TextEditingController _name;
  late final TextEditingController _nameTa;
  late final TextEditingController _price;
  late final TextEditingController _image;
  late final TextEditingController _description;
  String? _categoryId;
  String _availability = "available";
  bool _saving = false;
  bool _imageUploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final product = widget.product ?? const <String, dynamic>{};
    _name = TextEditingController(text: product["name"] as String? ?? "");
    _nameTa = TextEditingController(text: product["nameTa"] as String? ?? "");
    final price = (product["pricePaise"] as num?)?.toInt() ?? 0;
    _price = TextEditingController(text: _isNew ? "" : _rupees(price));
    _image = TextEditingController(text: product["imageUrl"] as String? ?? "");
    _description = TextEditingController(text: product["description"] as String? ?? "");
    _availability =
        product["availability"] as String? ?? ((product["isAvailable"] as bool? ?? true) ? "available" : "sold_out");

    final categoryIds = widget.categories.map((category) => category["id"]).toSet();
    _categoryId = product["categoryId"] as String?;
    if (!categoryIds.contains(_categoryId)) {
      _categoryId = widget.categories.isEmpty ? null : widget.categories.first["id"] as String?;
    }
  }

  static String _rupees(int paise) => (paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2);

  @override
  void dispose() {
    for (final controller in [_name, _nameTa, _price, _image, _description]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fail(String message) => setState(() => _error = message);

  Future<void> _save() async {
    if (_imageUploading) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _fail("Enter a product name.");
      return;
    }
    final price = double.tryParse(_price.text.trim());
    if (price == null || price <= 0) {
      _fail("Enter a price greater than ₹0.");
      return;
    }
    final categoryId = _categoryId;
    if (categoryId == null) {
      _fail("Choose a category.");
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = productPayloadFor(
      existing: widget.product,
      name: name,
      nameTa: _nameTa.text,
      description: _description.text,
      categoryId: categoryId,
      pricePaise: (price * 100).round(),
      imageUrl: _image.text,
      availability: _availability,
    );
    try {
      final id = widget.product?["id"] as String?;
      if (id == null) {
        await apiClient.post("/admin/products", payload);
      } else {
        await apiClient.patch("/admin/products/$id", payload);
      }
      if (!mounted) return;
      Navigator.pop(context, "saved");
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    final id = widget.product?["id"] as String?;
    if (id == null) return;
    final removed = await confirmAction(
      context,
      "Remove this product?",
      () async {
        await apiClient.delete("/admin/products/$id");
      },
      success: "Product removed.",
      body:
          "It disappears from the menu and catalogue immediately. Past orders keep their own copy. This cannot be undone.",
      confirmLabel: "Remove product",
      destructive: true,
    );
    if (!mounted || !removed) return;
    Navigator.pop(context, "removed");
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * 0.90,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_isNew ? "New product" : "Edit product",
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                        Text(
                          _isNew
                              ? "It appears on the menu as soon as you save."
                              : "Changes reach the menu as soon as you save.",
                          style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: "Close",
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: "Name"),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nameTa,
                    decoration: const InputDecoration(
                      labelText: "Tamil name (optional)",
                      helperText: "Used when the Tamil menu is on.",
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: "Price (₹)"),
                  ),
                  const SizedBox(height: 14),
                  if (widget.categories.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        "No categories are available. Add one in the shop admin first.",
                        style: TextStyle(color: brand, fontSize: 12.5, height: 1.45),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey("product-editor-category-$_categoryId"),
                      initialValue: _categoryId,
                      decoration: const InputDecoration(labelText: "Category"),
                      items: [
                        for (final category in widget.categories)
                          DropdownMenuItem(
                            value: category["id"] as String,
                            child: Text(category["name"] as String? ?? ""),
                          ),
                      ],
                      onChanged: (value) => setState(() => _categoryId = value),
                    ),
                  const SizedBox(height: 14),
                  CampaignImageField(
                    label: "Product photo",
                    controller: _image,
                    keyName: "product-image",
                    pickImage: widget.pickImage,
                    previewWidth: 88,
                    previewHeight: 88,
                    onUploadingChanged: (uploading) {
                      if (mounted) setState(() => _imageUploading = uploading);
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: "Description (optional)"),
                  ),
                  const SizedBox(height: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Availability", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final status in stockStatuses)
                            Builder(
                              builder: (context) {
                                final selected = _availability == status.key;
                                final onStatus = readableTextOn(status.color, preferred: ink);
                                return ChoiceChip(
                                  avatar: Icon(status.icon, size: 16, color: selected ? onStatus : muted),
                                  label: Text(status.label),
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    color: selected ? onStatus : ink,
                                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                  ),
                                  showCheckmark: false,
                                  selected: selected,
                                  selectedColor: status.color,
                                  onSelected: _saving ? null : (_) => setState(() => _availability = status.key),
                                );
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Unavailable products stay visible but cannot be added.",
                        style: TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration:
                          BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                      child: Text(_error!,
                          style:
                              const TextStyle(color: brand, fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.45)),
                    ),
                  ],
                  if (!_isNew) ...[
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _saving ? null : _remove,
                        style: TextButton.styleFrom(
                          foregroundColor: brand,
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft,
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text("Remove product"),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey("product-save"),
                  onPressed: (_saving || _imageUploading) ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                      : Text(_imageUploading ? "Uploading photo..." : (_isNew ? "Add product" : "Save product"),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageCategoriesCard extends StatelessWidget {
  const _ManageCategoriesCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = count == 0
        ? "Add a category before adding products."
        : "$count ${count == 1 ? "category" : "categories"} · add, rename or remove";
    return Semantics(
      button: true,
      label: "Manage menu categories",
      child: Container(
        decoration:
            BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
        child: InkWell(
          key: const ValueKey("manage-categories"),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.category_outlined, color: Theme.of(context).colorScheme.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Menu categories", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      const SizedBox(height: 1),
                      Text(subtitle, style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  count == 0 ? "Add" : "Manage",
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                Icon(Icons.chevron_right_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoriesSheet extends StatefulWidget {
  const _CategoriesSheet({required this.onChanged});

  final Future<void> Function() onChanged;

  @override
  State<_CategoriesSheet> createState() => _CategoriesSheetState();
}

class _CategoriesSheetState extends State<_CategoriesSheet> {
  late Future<List<Map<String, dynamic>>> _data = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final response = await apiClient.get("/admin/categories");
    return rows(response, "categories");
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _data = _load();
    });
  }

  Future<void> _openEditor([Map<String, dynamic>? category]) async {
    final isNew = category == null;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CategoryEditorSheet(category: category),
    );
    if (!mounted || result == null) return;
    _reload();
    try {
      await widget.onChanged();
    } catch (_) {
      // The catalogue page shows its own retry state if the refresh fails.
    }
    if (!mounted || result != "saved") return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(isNew ? "Category added." : "Category saved.")));
  }

  Widget _categoryTile(Map<String, dynamic> category) {
    final id = category["id"] as String? ?? "";
    final name = (category["name"] as String? ?? "").trim();
    final nameTa = (category["nameTa"] as String? ?? "").trim();
    final order = (category["sortOrder"] as num?)?.toInt() ?? 0;
    final active = category["isActive"] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: InkWell(
        key: ValueKey("category-row-$id"),
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openEditor(category),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? "Untitled category" : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nameTa.isEmpty ? "Order $order" : "$nameTa · Order $order",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _AdminChip(label: active ? "SHOWN" : "HIDDEN", color: active ? leaf : muted),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, color: muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return SafeArea(
      top: false,
      child: SizedBox(
        key: const ValueKey("categories-sheet"),
        height: height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Menu categories", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        SizedBox(height: 2),
                        Text(
                          "Customers see categories in this order.",
                          style: TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: "Close",
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off_rounded, color: muted, size: 34),
                            const SizedBox(height: 8),
                            Text(
                              apiErrorMessage(snapshot.error!),
                              textAlign: TextAlign.center,
                              style:
                                  const TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w500, height: 1.4),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                                onPressed: _reload,
                                style: surfaceOutlinedButtonStyle(context),
                                child: const Text("Try again")),
                          ],
                        ),
                      ),
                    );
                  }
                  final categories = snapshot.data ?? const <Map<String, dynamic>>[];
                  if (categories.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.category_outlined, color: muted, size: 36),
                            SizedBox(height: 10),
                            Text("No categories yet", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            SizedBox(height: 4),
                            Text(
                              "Add the first category to start building the menu.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    itemCount: categories.length,
                    itemBuilder: (context, index) => _categoryTile(categories[index]),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey("add-category"),
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text("New category", maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _isCategoryInUseError(Object error) {
  if (error is! DioException) return false;
  final data = error.response?.data;
  return data is Map && data["error"] == "category_in_use_conflict";
}

class _CategoryEditorSheet extends StatefulWidget {
  const _CategoryEditorSheet({this.category});

  final Map<String, dynamic>? category;

  @override
  State<_CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<_CategoryEditorSheet> {
  late final bool _isNew = widget.category == null;
  late final TextEditingController _name;
  late final TextEditingController _nameTa;
  late final TextEditingController _sortOrder;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final category = widget.category ?? const <String, dynamic>{};
    _name = TextEditingController(text: category["name"] as String? ?? "");
    _nameTa = TextEditingController(text: category["nameTa"] as String? ?? "");
    _sortOrder = TextEditingController(text: ((category["sortOrder"] as num?)?.toInt() ?? 0).toString());
    _isActive = category["isActive"] as bool? ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _nameTa.dispose();
    _sortOrder.dispose();
    super.dispose();
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _fail("Enter a category name.");
      return;
    }
    final order = int.tryParse(_sortOrder.text.trim());
    if (order == null || order < 0) {
      _fail("Enter an order of 0 or more.");
      return;
    }
    final payload = categoryPayloadFor(
      existing: widget.category,
      name: name,
      nameTa: _nameTa.text,
      sortOrder: order,
      isActive: _isActive,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = widget.category?["id"] as String?;
      if (id == null) {
        await apiClient.post("/admin/categories", payload);
      } else {
        await apiClient.patch("/admin/categories/$id", payload);
      }
      if (!mounted) return;
      Navigator.pop(context, "saved");
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(error);
        });
      }
    }
  }

  Future<void> _remove() async {
    final id = widget.category?["id"] as String?;
    if (id == null || _saving) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Remove this category?"),
        content: const Text("Move or remove its products first. This cannot be undone."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text("Cancel", maxLines: 1, overflow: TextOverflow.ellipsis)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: brand),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Remove category", maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await apiClient.delete("/admin/categories/$id");
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, "removed");
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text("Category removed.")));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _isCategoryInUseError(error)
            ? "Move or remove its products before deleting this category."
            : apiErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: (media.size.height - media.viewInsets.bottom) * 0.88),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            key: const ValueKey("category-editor"),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_isNew ? "New category" : "Edit category",
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            _isNew
                                ? "It appears as a menu section as soon as you save."
                                : "Changes reach the menu as soon as you save.",
                            style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: "Close",
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey("category-name"),
                  controller: _name,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: "Name"),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey("category-name-ta"),
                  controller: _nameTa,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: "Tamil name (optional)",
                    helperText: "Used when the Tamil menu is on.",
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey("category-sort-order"),
                  controller: _sortOrder,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "Order on menu",
                    helperText: "Lower numbers appear first.",
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  key: const ValueKey("category-active"),
                  contentPadding: EdgeInsets.zero,
                  value: _isActive,
                  onChanged: _saving ? null : (value) => setState(() => _isActive = value),
                  title: const Text("Show on menu", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text("Hidden categories stay off the customer menu.",
                      style: TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w500)),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration:
                        BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                    child: Text(_error!,
                        style:
                            const TextStyle(color: brand, fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.45)),
                  ),
                ],
                if (!_isNew) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const ValueKey("category-remove"),
                      onPressed: _saving ? null : _remove,
                      style: TextButton.styleFrom(
                        foregroundColor: brand,
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                        minimumSize: const Size(0, 44),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text("Remove category"),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  key: const ValueKey("category-save"),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                      : Text(_isNew ? "Add category" : "Save category", maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminOffersPage extends StatefulWidget {
  const AdminOffersPage({super.key});

  @override
  State<AdminOffersPage> createState() => _AdminOffersPageState();
}

class _AdminOffersPageState extends State<AdminOffersPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/offers");

  Future<void> refresh() async {
    final next = apiClient.get("/admin/offers");
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
  }

  Future<void> _openEditor(Map<String, dynamic>? offer) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _OfferEditorSheet(offer: offer),
    );
    if (!mounted || result == null) return;
    await refresh();
    if (!mounted || result != "saved") return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(offer == null ? "Offer published." : "Offer saved.")));
  }

  static String _discountLabel(Map<String, dynamic> offer) {
    if (offer["kind"] == "flat") {
      return formatPaise((offer["flatOffPaise"] as num?)?.toInt() ?? 0);
    }
    final bps = (offer["percentBps"] as num?)?.toInt() ?? 0;
    return "${(bps / 100).toStringAsFixed(bps % 100 == 0 ? 0 : 1)}%";
  }

  Widget _offerCard(Map<String, dynamic> offer) {
    final title = offer["title"] as String? ?? "";
    final description = (offer["description"] as String? ?? "").trim();
    final active = offer["isActive"] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openEditor(offer),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(_discountLabel(offer),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700, fontSize: 15)),
                ],
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 12, height: 1.4)),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  _AdminChip(label: active ? "LIVE" : "PAUSED", color: active ? leaf : muted),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded, color: muted, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Scaffold(body: Center(child: CircularProgressIndicator(color: surfaceAccent(context))));
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: _AdminEmpty(
              icon: Icons.cloud_off_rounded,
              title: "Offers unavailable",
              body: apiErrorMessage(snapshot.error!),
              action: OutlinedButton(
                  onPressed: refresh, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
            ),
          );
        }
        final offers = rows(snapshot.data ?? {}, "offers");
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openEditor(null),
            icon: const Icon(Icons.add_rounded),
            label: const Text("New offer"),
          ),
          body: RefreshIndicator(
            color: surfaceAccent(context),
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text(
                  "Every live offer is visible to all customers and applied at the counter.",
                  style: TextStyle(color: surfaceMuted(context), fontSize: 12, height: 1.45),
                ),
                const SizedBox(height: 12),
                if (offers.isEmpty)
                  _AdminNoticeCard(
                    icon: Icons.local_offer_outlined,
                    title: "No offers yet",
                    body: "Publish an offer. It starts immediately and can be paused at any time.",
                    action: FilledButton.icon(
                      onPressed: () => _openEditor(null),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text("Create the first offer"),
                    ),
                  )
                else
                  for (final offer in offers) _offerCard(offer),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OfferEditorSheet extends StatefulWidget {
  const _OfferEditorSheet({required this.offer});

  final Map<String, dynamic>? offer;

  @override
  State<_OfferEditorSheet> createState() => _OfferEditorSheetState();
}

class _OfferEditorSheetState extends State<_OfferEditorSheet> {
  late final bool _isNew = widget.offer == null;
  late final TextEditingController _title;
  late final TextEditingController _titleTa;
  late final TextEditingController _description;
  late final TextEditingController _percent;
  late final TextEditingController _flat;
  late String _kind;
  late bool _active;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final offer = widget.offer ?? const <String, dynamic>{};
    _title = TextEditingController(text: offer["title"] as String? ?? "");
    _titleTa = TextEditingController(text: offer["titleTa"] as String? ?? "");
    _description = TextEditingController(text: offer["description"] as String? ?? "");
    final bps = (offer["percentBps"] as num?)?.toInt() ?? 1000;
    final flat = (offer["flatOffPaise"] as num?)?.toInt();
    _percent = TextEditingController(text: _isNew ? "" : _rupees(bps));
    _flat = TextEditingController(text: flat == null ? "" : _rupees(flat));
    _kind = offer["kind"] as String? ?? "percent";
    _active = offer["isActive"] as bool? ?? true;
  }

  static String _rupees(int paise) => (paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2);

  @override
  void dispose() {
    for (final controller in [_title, _titleTa, _description, _percent, _flat]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fail(String message) => setState(() => _error = message);

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _fail("Enter an offer title.");
      return;
    }
    int? percentBps;
    int? flatPaise;
    if (_kind == "percent") {
      final percent = double.tryParse(_percent.text.trim());
      if (percent == null || percent <= 0 || percent > 100) {
        _fail("Enter a discount between 0.1% and 100%.");
        return;
      }
      percentBps = (percent * 100).round();
    } else {
      final flat = double.tryParse(_flat.text.trim());
      if (flat == null || flat <= 0) {
        _fail("Enter a flat discount greater than ₹0.");
        return;
      }
      flatPaise = (flat * 100).round();
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = offerPayloadFor(
      existing: widget.offer,
      title: title,
      titleTa: _titleTa.text,
      description: _description.text,
      kind: _kind,
      percentBps: percentBps,
      flatOffPaise: flatPaise,
      isActive: _active,
      now: DateTime.now(),
    );
    try {
      final id = widget.offer?["id"] as String?;
      if (id == null) {
        await apiClient.post("/admin/offers", payload);
      } else {
        await apiClient.patch("/admin/offers/$id", payload);
      }
      if (!mounted) return;
      Navigator.pop(context, "saved");
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    final id = widget.offer?["id"] as String?;
    if (id == null) return;
    final removed = await confirmAction(
      context,
      "Remove this offer?",
      () async {
        await apiClient.delete("/admin/offers/$id");
      },
      success: "Offer removed.",
      body: "It stops showing on the storefront immediately. This cannot be undone.",
      confirmLabel: "Remove offer",
      destructive: true,
    );
    if (!mounted || !removed) return;
    Navigator.pop(context, "removed");
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * 0.9,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_isNew ? "New offer" : "Edit offer",
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                        Text(
                          _isNew ? "New offers are live unless you pause them." : "Changes apply immediately.",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: "Close",
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: "Title"),
                  ),
                  TextField(
                    controller: _titleTa,
                    decoration: const InputDecoration(labelText: "Tamil title (optional)"),
                  ),
                  TextField(
                    controller: _description,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: "Description (optional)"),
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey("offer-editor-kind-$_kind"),
                    initialValue: _kind,
                    decoration: const InputDecoration(labelText: "Discount type"),
                    items: const [
                      DropdownMenuItem(value: "percent", child: Text("Percent off")),
                      DropdownMenuItem(value: "flat", child: Text("Flat amount off")),
                    ],
                    onChanged: (value) => setState(() => _kind = value ?? "percent"),
                  ),
                  if (_kind == "percent")
                    TextField(
                      controller: _percent,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: "Discount (%)"),
                    )
                  else
                    TextField(
                      controller: _flat,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: "Amount off (₹)"),
                    ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _active,
                    onChanged: _saving ? null : (value) => setState(() => _active = value),
                    title: Text("Live for customers",
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: ink)),
                    subtitle: Text(
                      _active ? "Visible wherever the offer applies." : "Hidden until you switch it back on.",
                      style: const TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration:
                          BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                      child: Text(_error!,
                          style:
                              const TextStyle(color: brand, fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.45)),
                    ),
                  ],
                  if (!_isNew) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _saving ? null : _remove,
                        style: TextButton.styleFrom(foregroundColor: brand),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text("Remove offer"),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                      : Text(_isNew ? "Publish offer" : "Save offer"),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminCustomersPage extends StatefulWidget {
  const AdminCustomersPage({super.key, this.active = true, this.refreshToken = 0});

  final bool active;
  final int refreshToken;

  @override
  State<AdminCustomersPage> createState() => _AdminCustomersPageState();
}

class _AdminCustomersPageState extends State<AdminCustomersPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/customers");
  final Set<String> _moving = {};
  final _search = TextEditingController();
  String _query = "";

  // The app theme gives primary buttons an infinite minimum width so forms get
  // full-width actions. Inline row actions must opt out, otherwise a ListTile
  // trailing button consumes the tile and collapses the title.
  static final ButtonStyle _compactFilled = FilledButton.styleFrom(
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 14),
  );
  static final ButtonStyle _compactDanger = OutlinedButton.styleFrom(
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    foregroundColor: brand,
    side: BorderSide(color: brand.withValues(alpha: 0.35)),
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminCustomersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.active && widget.active) || oldWidget.refreshToken != widget.refreshToken) {
      refresh();
    }
  }

  Future<void> refresh() async {
    setState(() {
      _data = apiClient.get("/admin/customers");
    });
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
  }

  Future<void> setActive(Map<String, dynamic> customer, bool active) async {
    final uid = customer["uid"] as String? ?? "";
    final role = customerRoleOf(customer);
    if (uid.isEmpty || _moving.contains(uid) || role == "admin" || role == "developer" || _isMe(customer)) return;
    final name = (customer["name"] as String? ?? "").trim();
    await confirmAction(
      context,
      active
          ? 'Reactivate ${name.isEmpty ? "this customer" : name}?'
          : 'Deactivate ${name.isEmpty ? "this customer" : name}?',
      () async {
        setState(() => _moving.add(uid));
        try {
          await apiClient.patch("/admin/customers/$uid", {"isActive": active});
          await refresh();
        } finally {
          if (mounted) setState(() => _moving.remove(uid));
        }
      },
      success: active ? "Customer reactivated." : "Customer deactivated.",
      body: active
          ? "They can sign in and place preorders again."
          : "They can no longer sign in or place preorders. Their past orders stay on record.",
      confirmLabel: active ? "Reactivate" : "Deactivate",
      destructive: !active,
    );
  }

  Future<void> removeCustomer(Map<String, dynamic> customer) async {
    final uid = customer["uid"] as String? ?? "";
    final role = customerRoleOf(customer);
    if (uid.isEmpty || _moving.contains(uid) || role == "admin" || role == "developer" || _isMe(customer)) return;
    final name = (customer["name"] as String? ?? "").trim();
    await confirmAction(
      context,
      'Remove ${name.isEmpty ? "this customer" : name}?',
      () async {
        setState(() => _moving.add(uid));
        try {
          await apiClient.delete("/admin/customers/$uid");
          await refresh();
        } finally {
          if (mounted) setState(() => _moving.remove(uid));
        }
      },
      success: "Customer removed.",
      body:
          "This permanently removes the account. Accounts with past preorders cannot be removed; deactivate them instead so their order history stays on record.",
      confirmLabel: "Remove",
      destructive: true,
    );
  }

  Future<void> _addCustomer() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _NewCustomerSheet(),
    );
    if (!mounted || created != true) return;
    await refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text("Account created. It is ready to use now.")));
  }

  Future<void> _openDetails(Map<String, dynamic> customer) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.9,
        child: _CustomerDetailSheet(customer: customer),
      ),
    );
  }

  bool _isMe(Map<String, dynamic> customer) {
    final me = authService.current.value;
    if (me == null) return false;
    final uid = customer["uid"] as String? ?? "";
    if (me.apiUid != null && me.apiUid == uid) return true;
    final name = (customer["name"] as String? ?? "").trim().toLowerCase();
    return me.email.isNotEmpty && name == me.email.toLowerCase();
  }

  int _rank(Map<String, dynamic> customer) => switch (customerRoleOf(customer)) {
        "inactive" => 0,
        "admin" || "developer" => 1,
        _ => 2,
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Customers unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(
                onPressed: refresh, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
          );
        }
        final all = rows(snapshot.data ?? {}, "customers");
        final inactive = all.where((customer) => customerRoleOf(customer) == "inactive").length;
        final filtered = all.where((customer) => matchesCustomerQuery(customer, _query)).toList()
          ..sort((a, b) {
            final rank = _rank(a).compareTo(_rank(b));
            if (rank != 0) return rank;
            final an = (a["name"] as String? ?? "").toLowerCase();
            final bn = (b["name"] as String? ?? "").toLowerCase();
            return an.compareTo(bn);
          });
        return RefreshIndicator(
          color: surfaceAccent(context),
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            children: [
              if (all.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                    inactive == 0
                        ? "${all.length} ${all.length == 1 ? "account" : "accounts"} · all active"
                        : "${all.length} ${all.length == 1 ? "account" : "accounts"} · $inactive inactive",
                    style: TextStyle(color: surfaceMuted(context), fontSize: 12),
                  ),
                ),
                TextField(
                  key: const ValueKey("customer-search"),
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: "Search customers",
                    hintText: "Name or phone",
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: "Clear search",
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = "");
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _addCustomer,
                  style: surfaceFilledButtonStyle(context),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: const Text("New customer"),
                ),
                const SizedBox(height: 14),
              ],
              if (all.isEmpty)
                _AdminNoticeCard(
                  icon: Icons.people_outline_rounded,
                  title: "No customers yet",
                  body: "Add a counter account for a customer, or wait for someone to sign in to the app.",
                  action: FilledButton.icon(
                    onPressed: _addCustomer,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                    label: const Text("Add the first customer"),
                  ),
                )
              else if (filtered.isEmpty)
                _AdminNoticeCard(
                  icon: Icons.search_off_rounded,
                  title: "No matches",
                  body: 'No customer name or phone contains "$_query".',
                  action: TextButton(
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = "");
                    },
                    child: const Text("Clear search"),
                  ),
                ),
              for (final customer in filtered) _customerCard(customer),
            ],
          ),
        );
      },
    );
  }

  Widget _customerCard(Map<String, dynamic> customer) {
    final uid = customer["uid"] as String? ?? "";
    final role = customerRoleOf(customer);
    final busy = _moving.contains(uid);
    final isMe = _isMe(customer);
    final name = (customer["name"] as String? ?? "").trim();
    final phone = (customer["phone"] as String? ?? "").trim();
    final chipColor = switch (role) {
      "developer" => const Color(0xFF2F5DA8),
      "admin" => maroon,
      "regular" => leaf,
      _ => marigold,
    };
    final protectedAccount = role == "admin" || role == "developer" || isMe;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetails(customer),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name.isEmpty ? "Unnamed customer" : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 6),
                          const Text("You", style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      phone.isEmpty ? "No phone" : phone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _AdminChip(label: customerRoleLabel(customer), color: chipColor),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (protectedAccount)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Tooltip(
                    message: role == "developer"
                        ? "Developer accounts are protected"
                        : role == "admin"
                            ? "Admin accounts are managed in the admin console"
                            : "You cannot deactivate or remove your own account",
                    child: Icon(Icons.verified_user_rounded, color: Theme.of(context).colorScheme.primary, size: 22),
                  ),
                )
              else if (busy)
                const SizedBox(
                  width: 132,
                  height: 44,
                  child:
                      Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                )
              else ...[
                SizedBox(
                  height: 48,
                  child: role == "inactive"
                      ? FilledButton(
                          style: _compactFilled,
                          onPressed: () => setActive(customer, true),
                          child: const Text("Reactivate"),
                        )
                      : OutlinedButton(
                          style: _compactDanger,
                          onPressed: () => setActive(customer, false),
                          child: const Text("Deactivate"),
                        ),
                ),
                PopupMenuButton<String>(
                  tooltip: "More actions",
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (value) {
                    if (value == "remove") removeCustomer(customer);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: "remove",
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_remove_outlined, color: brand, size: 18),
                          SizedBox(width: 8),
                          Text("Remove account", style: TextStyle(color: brand)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminChip extends StatelessWidget {
  const _AdminChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textColor = color == marigold ? const Color(0xFF7A4E00) : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.8),
      ),
    );
  }
}

class _AdminNoticeCard extends StatelessWidget {
  const _AdminNoticeCard({required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
      child: Column(
        children: [
          Icon(icon, size: 36, color: muted),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 4),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12.5, height: 1.45)),
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}

class _NewCustomerSheet extends StatefulWidget {
  const _NewCustomerSheet();

  @override
  State<_NewCustomerSheet> createState() => _NewCustomerSheetState();
}

class _NewCustomerSheetState extends State<_NewCustomerSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_saving) return;
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty) {
      setState(() => _error = "Enter the customer's name.");
      return;
    }
    final digits = phone.replaceAll(RegExp(r"\D"), "");
    if (digits.length < 6) {
      setState(() => _error = "Enter a phone number with at least 6 digits.");
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await apiClient.post("/admin/customers", {"name": name, "phone": phone});
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(999)),
              ),
            ),
            Row(
              children: [
                const Expanded(
                    child: Text("New customer account", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
                IconButton(
                    tooltip: "Close", onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ],
            ),
            const Text(
              "Creates a counter account for a customer. It is active immediately and can place preorders.",
              style: TextStyle(color: muted, fontSize: 12.5, height: 1.45),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey("new-customer-name"),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: "Full name"),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey("new-customer-phone"),
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _create(),
              decoration: const InputDecoration(labelText: "Phone", hintText: "+91 90000 00000"),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration:
                    BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                child: Text(_error!,
                    style: const TextStyle(color: brand, fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.45)),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _create,
              child: _saving
                  ? const SizedBox(
                      width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                  : const Text("Create account"),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerDetailSheet extends StatefulWidget {
  const _CustomerDetailSheet({required this.customer});

  final Map<String, dynamic> customer;

  @override
  State<_CustomerDetailSheet> createState() => _CustomerDetailSheetState();
}

class _CustomerDetailSheetState extends State<_CustomerDetailSheet> {
  late Future<Map<String, dynamic>> _data = _load();

  Future<Map<String, dynamic>> _load() {
    final uid = widget.customer["uid"] as String? ?? "";
    return apiClient.get("/admin/customers/$uid");
  }

  void _retry() => setState(() {
        _data = _load();
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
          child: Row(
            children: [
              const Expanded(child: Text("Customer", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              IconButton(
                  tooltip: "Close", onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                // This sheet is always a paper surface, so the campaign primary
                // (dark green, maroon) stays legible here.
                return Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary));
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: _AdminNoticeCard(
                      icon: Icons.cloud_off_rounded,
                      title: "Customer unavailable",
                      body: apiErrorMessage(snapshot.error!),
                      action: OutlinedButton(onPressed: _retry, child: const Text("Try again")),
                    ),
                  ),
                );
              }
              final data = snapshot.data ?? const <String, dynamic>{};
              final customer = (data["customer"] as Map?)?.cast<String, dynamic>() ?? widget.customer;
              final orders = rows(data, "orders");
              final name = (customer["name"] as String? ?? "").trim();
              final phone = (customer["phone"] as String? ?? "").trim();
              final role = customerRoleOf(customer);
              final chipColor = switch (role) {
                "developer" => const Color(0xFF2F5DA8),
                "admin" => maroon,
                "regular" => leaf,
                _ => marigold,
              };
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: Text(
                          initialsOf(name.isEmpty ? "Customer" : name),
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name.isEmpty ? "Unnamed customer" : name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                            if (phone.isNotEmpty) Text(phone, style: const TextStyle(color: muted, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      _AdminChip(label: customerRoleLabel(customer), color: chipColor),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Joined ${adminDateLabel(customer["createdAt"])}",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                        if (role == "admin" || role == "developer") ...[
                          const SizedBox(height: 8),
                          Text(
                            role == "developer"
                                ? "Developer accounts are protected and cannot be deactivated or removed here."
                                : "Admin accounts are managed in the admin console and cannot be deactivated here.",
                            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 11.5, height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey("customer-chat-button"),
                      onPressed: () {
                        final uid = customer["uid"] as String? ?? "";
                        if (uid.isEmpty) return;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatPage(
                              admin: true,
                              customerUid: uid,
                              customerName: name.isEmpty ? "Unnamed customer" : name,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.forum_outlined, size: 18),
                      label: const Text("Chat with customer"),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Text("Preorders", style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text("${orders.length} ${orders.length == 1 ? "order" : "orders"}",
                          style: const TextStyle(color: muted, fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (orders.isEmpty)
                    const Text("No preorders from this account.", style: TextStyle(color: muted, fontSize: 12.5))
                  else
                    for (final order in orders) _CustomerOrderLine(order: order),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CustomerOrderLine extends StatelessWidget {
  const _CustomerOrderLine({required this.order});

  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final status = order["status"] as String? ?? "";
    final items = ((order["items"] as List?) ?? const []).length;
    final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.isEmpty ? "Order" : status[0].toUpperCase() + status.substring(1),
                  style: TextStyle(
                      color: statusTextColor(status), fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.5),
                ),
                const SizedBox(height: 2),
                Text(
                  "$items ${items == 1 ? "item" : "items"}"
                  "${pickup == null ? "" : " · pickup ${adminDateLabel(order["pickupAt"], pattern: "d MMM · hh:mm a")}"}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatPaise((order["totalPaise"] as num?)?.toInt() ?? 0),
            style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class AdminCampaignsPage extends StatefulWidget {
  const AdminCampaignsPage({super.key});

  @override
  State<AdminCampaignsPage> createState() => _AdminCampaignsPageState();
}

class _AdminCampaignsPageState extends State<AdminCampaignsPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/campaigns");
  final Set<String> _moving = {};

  static final ButtonStyle _compactFilled = FilledButton.styleFrom(
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 14),
  );
  static final ButtonStyle _compactDanger = OutlinedButton.styleFrom(
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    foregroundColor: brand,
    side: BorderSide(color: brand.withValues(alpha: 0.35)),
  );
  static final ButtonStyle _compactText = TextButton.styleFrom(
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 10),
  );

  Future<void> refresh() async {
    setState(() {
      _data = apiClient.get("/admin/campaigns");
    });
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
    // The admin just changed the live campaign: refresh the shared campaign
    // state right away so the theme switches without waiting for the poll.
    if (mounted) await CampaignScope.maybeOf(context)?.refresh();
  }

  Map<String, dynamic>? _liveCampaign(List<Map<String, dynamic>> campaigns) {
    for (final campaign in campaigns) {
      if (campaign["status"] == "published") return campaign;
    }
    return null;
  }

  Future<void> toggle(Map<String, dynamic> campaign, Map<String, dynamic>? live) async {
    final id = campaign["id"] as String? ?? "";
    if (id.isEmpty || _moving.contains(id)) return;
    final published = campaign["status"] == "published";
    final name = campaign["name"] as String? ?? "this campaign";
    final replaces = !published && live != null && live["id"] != id;
    await confirmAction(
      context,
      published ? 'Unpublish "$name"?' : 'Publish "$name"?',
      () async {
        setState(() => _moving.add(id));
        try {
          await apiClient.post("/admin/campaigns/$id/${published ? "unpublish" : "publish"}", {});
          await refresh();
        } finally {
          if (mounted) setState(() => _moving.remove(id));
        }
      },
      success: published ? "Campaign unpublished." : "Campaign published.",
      body: published
          ? "Customers go back to the default shop look straight away."
          : replaces
              ? 'Customers will see this campaign instead, and "${live["name"]}" will stop being live right away.'
              : "Customers will see this campaign right away.",
      confirmLabel: published
          ? "Unpublish"
          : replaces
              ? "Publish and replace"
              : "Publish",
      destructive: published || replaces,
    );
  }

  Future<void> _openDetail(Map<String, dynamic> campaign) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.9,
        child: _CampaignDetailSheet(campaign: campaign),
      ),
    );
    if (!mounted || action == null) return;
    if (action == "reset") {
      await _reset(campaign);
    } else if (action == "edit") {
      await _edit(campaign);
    }
  }

  Future<void> _reset(Map<String, dynamic> campaign) async {
    final id = campaign["id"] as String? ?? "";
    if (id.isEmpty || _moving.contains(id)) return;
    final name = campaign["name"] as String? ?? "this campaign";
    await confirmAction(
      context,
      'Reset "$name"?',
      () async {
        setState(() => _moving.add(id));
        try {
          await apiClient.post("/admin/campaigns/$id/reset", {});
          await refresh();
        } finally {
          if (mounted) setState(() => _moving.remove(id));
        }
      },
      success: "Campaign reset to draft with no discount.",
      body:
          "The campaign becomes a draft and its discount is removed. If it is live now, customers go back to the shop's normal look and prices.",
      confirmLabel: "Reset",
      destructive: true,
    );
  }

  Future<void> _create() async {
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const CampaignEditorSheet(),
    );
    if (!mounted || saved == null) return;
    await refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(saved == "published"
              ? "Campaign created and published."
              : "Draft created. Publish it when it is ready.")));
  }

  Future<void> _edit(Map<String, dynamic> campaign) async {
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => CampaignEditorSheet(campaign: campaign),
    );
    if (!mounted || saved == null) return;
    await refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(switch (saved) {
        "published" => "Campaign saved and published.",
        "reset" => "Campaign reset to draft with no discount.",
        _ => "Campaign saved.",
      })));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: surfaceAccent(context)));
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Campaigns unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(
                onPressed: refresh, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
          );
        }
        final campaigns = rows(snapshot.data ?? {}, "campaigns");
        final live = _liveCampaign(campaigns);
        final ordered = [...campaigns]..sort((a, b) {
            final ap = a["status"] == "published" ? 0 : 1;
            final bp = b["status"] == "published" ? 0 : 1;
            if (ap != bp) return ap - bp;
            final ad = DateTime.tryParse(a["updatedAt"] as String? ?? "") ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bd = DateTime.tryParse(b["updatedAt"] as String? ?? "") ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bd.compareTo(ad);
          });
        return RefreshIndicator(
          color: surfaceAccent(context),
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
            children: [
              if (campaigns.isEmpty)
                _AdminNoticeCard(
                  icon: Icons.campaign_outlined,
                  title: "No campaigns yet",
                  body:
                      "A campaign gives the shop a festival look, a main banner and extra sections. Create a draft, check it, then publish when it is ready.",
                  action: FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text("Create the first campaign"),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${campaigns.length} ${campaigns.length == 1 ? "campaign" : "campaigns"} · ${live == null ? "no live campaign" : "1 live"}",
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72), fontSize: 12),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        live == null
                            ? "Customers see the normal shop look until a campaign is published."
                            : '"${live["name"]}" is live for every customer.',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72),
                            fontSize: 11.5,
                            height: 1.4),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _create,
                        style: surfaceFilledButtonStyle(context),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: const Text("New campaign"),
                      ),
                    ],
                  ),
                ),
                for (final campaign in ordered) _campaignCard(campaign, live),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _campaignCard(Map<String, dynamic> campaign, Map<String, dynamic>? live) {
    final id = campaign["id"] as String? ?? "";
    final name = campaign["name"] as String? ?? "Untitled campaign";
    final published = campaign["status"] == "published";
    final busy = _moving.contains(id);
    final sections = campaignSectionsFor(campaign);
    final builtIn = NewYearCampaign.isBuiltIn(
      id: id,
      slug: campaign["slug"] as String?,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: builtIn ? null : () => _openDetail(campaign),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _AdminChip(label: published ? "LIVE" : "DRAFT", color: published ? leaf : muted),
                ],
              ),
              const SizedBox(height: 3),
              if (builtIn)
                const Text(
                  "Built-in New Year campaign · publish or unpublish only",
                  style: TextStyle(color: muted, fontSize: 11.5),
                )
              else
                Text(adminScheduleLabel(campaign), style: const TextStyle(color: muted, fontSize: 11.5)),
              if (!builtIn) ...[
                const SizedBox(height: 2),
                Text(
                  "${sections.length} ${sections.length == 1 ? "section" : "sections"} · updated ${adminDateLabel(campaign["updatedAt"], pattern: "d MMM")}",
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
              if (!builtIn && ((campaign["discountPercent"] as num?)?.toInt() ?? 0) > 0) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.local_offer_outlined, size: 13, color: leaf),
                    const SizedBox(width: 4),
                    Text(
                      adminDiscountLabel(campaign),
                      key: ValueKey("campaign-card-discount-$id"),
                      style: const TextStyle(color: leaf, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  const Spacer(),
                  if (!builtIn) ...[
                    TextButton.icon(
                      style: _compactText,
                      onPressed: () => _edit(campaign),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text("Edit"),
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (busy)
                    const SizedBox(
                      width: 92,
                      height: 44,
                      child: Center(
                          child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                    )
                  else if (published)
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        style: _compactDanger,
                        onPressed: () => toggle(campaign, live),
                        child: const Text("Unpublish"),
                      ),
                    )
                  else
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        style: _compactFilled,
                        onPressed: () => toggle(campaign, live),
                        child: const Text("Publish"),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _campaignColor(Object? value, Color fallback) {
  final raw = (value ?? "").toString().replaceFirst("#", "").trim();
  if (raw.length != 6) return fallback;
  final parsed = int.tryParse(raw, radix: 16);
  if (parsed == null) return fallback;
  return Color(0xFF000000 | parsed);
}

IconData _campaignSectionIcon(String? type) => switch (type) {
      "productCarousel" => Icons.view_carousel_outlined,
      "offerGrid" => Icons.local_offer_outlined,
      "textBlock" => Icons.notes_rounded,
      "banner" => Icons.image_outlined,
      "splash" => Icons.auto_awesome_outlined,
      "offerPopup" => Icons.picture_in_picture_outlined,
      _ => Icons.widgets_outlined,
    };

String _campaignSectionDetail(Map<String, dynamic> section) {
  final type = section["type"] as String? ?? "";
  final ids = ((section["productIds"] ?? section["offerIds"]) as List?) ?? const [];
  return switch (type) {
    "productCarousel" => "${ids.length} ${ids.length == 1 ? "product" : "products"}",
    "offerGrid" => "${ids.length} ${ids.length == 1 ? "offer" : "offers"}",
    "textBlock" => (section["body"] as String? ?? "").trim().isEmpty ? "Text" : (section["body"] as String).trim(),
    "banner" => campaignDestinationLabel(section["href"] as String? ?? ""),
    "splash" =>
      (section["imageUrl"] as String? ?? "").trim().isEmpty ? "Built-in opening picture" : "Custom opening picture",
    "offerPopup" => "Shown as a popup on app entry",
    _ => "Section",
  };
}

class _CampaignDetailSheet extends StatefulWidget {
  const _CampaignDetailSheet({required this.campaign});

  final Map<String, dynamic> campaign;

  @override
  State<_CampaignDetailSheet> createState() => _CampaignDetailSheetState();
}

class _CampaignDetailSheetState extends State<_CampaignDetailSheet> {
  @override
  Widget build(BuildContext context) {
    final campaign = widget.campaign;
    final theme = (campaign["theme"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final hero = (campaign["hero"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final primary = _campaignColor(theme["primary"], maroon);
    final onPrimary = readableTextOn(primary, preferred: paper);
    final accent = _campaignColor(theme["accent"], marigold);
    final sections = campaignSectionsFor(campaign);
    final published = campaign["status"] == "published";
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
          child: Row(
            children: [
              const Expanded(child: Text("Campaign", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              IconButton(
                  tooltip: "Close", onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _AdminChip(label: published ? "LIVE" : "DRAFT", color: onPrimary),
                        const Spacer(),
                        _swatch(accent),
                        const SizedBox(width: 6),
                        _swatch(paper),
                        const SizedBox(width: 6),
                        _swatch(onPrimary),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      (hero["title"] as String? ?? "").trim().isEmpty
                          ? (campaign["name"] as String? ?? "Campaign")
                          : hero["title"] as String,
                      style: TextStyle(color: onPrimary, fontSize: 24, fontWeight: FontWeight.w700, height: 1.15),
                    ),
                    if ((hero["subtitle"] as String? ?? "").trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        hero["subtitle"] as String,
                        style: TextStyle(color: onPrimary.withValues(alpha: 0.82), fontSize: 12.5, height: 1.45),
                      ),
                    ],
                    if ((hero["ctaLabel"] as String? ?? "").trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
                        child: Text(
                          hero["ctaLabel"] as String,
                          style: TextStyle(color: primary, fontWeight: FontWeight.w700, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text("Extra sections", style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  Text("${sections.length} shown", style: const TextStyle(color: muted, fontSize: 11)),
                ],
              ),
              const SizedBox(height: 8),
              if (sections.isEmpty)
                const Text(
                  "No sections yet. Edit the campaign to add text or a photo banner.",
                  style: TextStyle(color: muted, fontSize: 12.5, height: 1.45),
                )
              else
                for (final section in sections) _sectionLine(section),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Schedule · ${adminScheduleLabel(campaign)}",
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                    if (campaign["publishedAt"] != null) ...[
                      const SizedBox(height: 4),
                      Text("Published ${adminDateLabel(campaign["publishedAt"], pattern: "d MMM yyyy · hh:mm a")}",
                          style: const TextStyle(color: muted, fontSize: 11.5)),
                    ],
                    const SizedBox(height: 4),
                    Text("Last updated ${adminDateLabel(campaign["updatedAt"])}",
                        style: const TextStyle(color: muted, fontSize: 11.5)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.local_offer_outlined, size: 15, color: leaf),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            adminDiscountLabel(campaign),
                            key: const ValueKey("campaign-detail-discount"),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ((campaign["discountPercent"] as num?)?.toInt() ?? 0) > 0
                          ? "Lower menu prices apply automatically while the campaign is live. Offers and campaign discounts never stack; customers pay the lower price. When the window ends the campaign closes and prices return to normal."
                          : "Prices stay at the normal menu and any live offers. Edit the campaign to add a percentage discount.",
                      style: const TextStyle(color: muted, fontSize: 11, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, "edit"),
                icon: const Icon(Icons.edit_outlined, size: 19),
                label: const Text("Edit campaign"),
              ),
              if (published || ((campaign["discountPercent"] as num?)?.toInt() ?? 0) > 0) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  key: const ValueKey("campaign-detail-reset"),
                  onPressed: () => Navigator.pop(context, "reset"),
                  style: TextButton.styleFrom(foregroundColor: brand),
                  icon: const Icon(Icons.restart_alt_rounded, size: 19),
                  label: const Text("Reset campaign to draft with no discount"),
                ),
              ],
              const SizedBox(height: 6),
              const Text(
                "Preview only. Use Reset to stop a live campaign or clear its discount.",
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _swatch(Color color) => Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: paper.withValues(alpha: 0.5)),
        ),
      );

  Widget _sectionLine(Map<String, dynamic> section) {
    final type = section["type"] as String? ?? "";
    final title = (section["title"] as String? ?? "").trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(
        children: [
          Icon(_campaignSectionIcon(type), size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.isEmpty ? campaignSectionLabel(type) : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                Text(
                  _campaignSectionDetail(section),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key, this.updateController});

  /// Optional override for widget tests; defaults to the card's own controller.
  final AppUpdateController? updateController;

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/settings");
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();
  final _whatsapp = TextEditingController();
  final _upiId = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  String? _error;
  String? _message;

  @override
  void dispose() {
    for (final controller in [_name, _phone, _address, _hours, _whatsapp, _upiId]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Fills the fields once. Reassigning text on every build would reset what
  /// the owner has typed.
  void _fill(Map<String, dynamic> data) {
    if (_loaded) return;
    _loaded = true;
    _name.text = data["name"] as String? ?? "";
    _phone.text = data["phone"] as String? ?? "";
    _address.text = data["address"] as String? ?? "";
    _hours.text = data["hours"] as String? ?? "";
    _whatsapp.text = data["whatsappNumber"] as String? ?? "";
    _upiId.text = data["upiId"] as String? ?? "";
  }

  Future<void> _reload() async {
    _loaded = false;
    setState(() {
      _data = apiClient.get("/admin/settings");
      _error = null;
      _message = null;
    });
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder shows the error and the retry control.
    }
  }

  /// Only the six customer-facing fields are shown. The API still stores the
  /// map link, app link and default theme, so spreading [data] keeps them
  /// intact when the visible fields are saved.
  Future<void> _save(Map<String, dynamic> data) async {
    setState(() {
      _error = null;
      _message = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      final response = await apiClient.patch("/admin/settings/shop", {
        ...data,
        "name": _name.text.trim(),
        "phone": _phone.text.trim(),
        "address": _address.text.trim(),
        "hours": _hours.text.trim(),
        "whatsappNumber": _whatsapp.text.trim(),
        "upiId": _upiId.text.trim(),
      });
      final next = (response["settings"] as Map?)?.cast<String, dynamic>() ?? data;
      // Customer screens read the shared shop copy; apply the saved details
      // before they rebuild so a UPI or contact change shows everywhere.
      await contentRepository.applyShop(next);
      bumpPublicContentRevision();
      if (!mounted) return;
      setState(() {
        _message = "Settings saved.";
        _loaded = false;
        _data = Future.value(next);
      });
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value, String message) => (value ?? "").trim().isEmpty ? message : null;

  // Seeded shop numbers are placeholders until the owner fills in real ones.
  // Keep them saveable so unrelated settings (hours, address, UPI) are never
  // blocked; the preview still flags them and customer actions stay hidden.
  bool _canKeepPlaceholder(String value) {
    if (!isPlaceholderPhone(value)) return false;
    final digits = value.replaceAll(RegExp(r"[^\d]"), "");
    return digits.length >= 10 && digits.length <= 12;
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? "").trim();
    if (phone.isEmpty) return "Enter the phone number.";
    if (_canKeepPlaceholder(phone) || isValidShopPhone(phone)) return null;
    return "Enter a 10-digit number, like +91 98765 43210.";
  }

  String? _validateWhatsapp(String? value) {
    final number = (value ?? "").trim();
    if (number.isEmpty) return "Enter the WhatsApp number.";
    if (_canKeepPlaceholder(number) || isValidShopWhatsapp(number)) return null;
    return "Enter a 10-digit number, like +91 98765 43210.";
  }

  /// Live preview of the customer-facing details edited above, including the
  /// same placeholder guards the Visit page uses.
  Widget _customerPreview() {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    final whatsapp = _whatsapp.text.trim();
    final address = _address.text.trim();
    final hours = _hours.text.trim();
    final upiId = _upiId.text.trim();
    final phoneReady = isValidShopPhone(phone);
    final whatsappReady = whatsappDialDigits(whatsapp) != null;
    final addressReady = address.isNotEmpty && !address.toLowerCase().contains("to be confirmed");
    final openStatus = shopOpenStatus(hours);
    final upiReady = isValidUpiId(upiId);

    String contactValue(String value, bool ready) {
      if (ready) return value;
      if (value.isEmpty) return "Not set";
      return "Placeholder — replace it";
    }

    return Container(
      key: const ValueKey("settings-preview"),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: leaf.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.visibility_outlined, size: 18, color: leaf),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("What customers see",
                        style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700, height: 1.2)),
                    const SizedBox(height: 2),
                    Text("Live preview of the Visit page and preorder payment.",
                        style: const TextStyle(color: muted, fontSize: 11.5, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _SettingsPreviewRow(
            icon: Icons.storefront_rounded,
            label: "Shop name",
            value: name.isEmpty ? "Not set" : name,
            note: name.isEmpty
                ? "Shown in the app header and UPI payee name."
                : "Used on the app header and as the UPI payee name.",
            warning: name.isEmpty,
          ),
          _SettingsPreviewRow(
            icon: Icons.schedule_rounded,
            label: "Hours",
            value: hours.isEmpty ? "Not set" : hours,
            note: openStatus?.label ??
                "Add a daily range like Daily, 8:00 AM - 9:00 PM to show Open now or Closed now on Visit.",
            noteColor: openStatus == null ? muted : (openStatus.isOpen ? leaf : brand),
            warning: hours.isEmpty,
          ),
          _SettingsPreviewRow(
            icon: Icons.call_outlined,
            label: "Phone",
            value: contactValue(phone, phoneReady),
            note: phoneReady
                ? "Call the shop is shown on Visit."
                : "The Call button is hidden on Visit until a real number is saved.",
            warning: !phoneReady,
          ),
          _SettingsPreviewRow(
            icon: Icons.chat_outlined,
            label: "WhatsApp",
            value: contactValue(whatsapp, whatsappReady),
            note: whatsappReady ? "Message on WhatsApp is shown on Visit." : "The WhatsApp button is hidden on Visit.",
            warning: !whatsappReady,
          ),
          _SettingsPreviewRow(
            icon: Icons.place_outlined,
            label: "Address",
            value: addressReady ? address : (address.isEmpty ? "Not set" : "Shop address to be confirmed"),
            note: addressReady
                ? "Shown on Visit with a copy button and directions."
                : "Visit asks customers to check at the counter for the address.",
            warning: !addressReady,
          ),
          _SettingsPreviewRow(
            icon: Icons.qr_code_2_rounded,
            label: "UPI ID",
            value: upiId.isEmpty ? "Not set" : upiId,
            note: upiReady ? "UPI payment is offered on preorders." : "The UPI payment option is hidden on preorders.",
            warning: upiId.isNotEmpty && !upiReady,
            last: true,
          ),
        ],
      ),
    );
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    required String hint,
    required String helper,
    required IconData icon,
    required FormFieldValidator<String> validator,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.sentences,
    TextInputAction textInputAction = TextInputAction.next,
    int minLines = 1,
    int maxLines = 1,
    bool autocorrect = true,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      minLines: minLines,
      maxLines: maxLines,
      autocorrect: autocorrect,
      enableSuggestions: autocorrect,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 2,
        errorMaxLines: 2,
        filled: true,
        fillColor: cream,
        prefixIcon: Icon(icon, size: 20),
        alignLabelWithHint: maxLines > 1,
        helperStyle: const TextStyle(color: muted, fontSize: 11.5, height: 1.35),
        hintStyle: TextStyle(color: muted.withValues(alpha: 0.75), fontSize: 14),
        errorStyle: const TextStyle(color: brand, fontSize: 11.5, height: 1.35),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand, width: 1.4)),
        errorBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand, width: 1.5)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        AppUpdateCard(controller: widget.updateController),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator(color: surfaceAccent(context))),
              );
            }
            if (snapshot.hasError) {
              return _AdminEmpty(
                icon: Icons.cloud_off_rounded,
                title: "Settings unavailable",
                body: apiErrorMessage(snapshot.error!),
                action: OutlinedButton(
                    onPressed: _reload, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
              );
            }
            final data = snapshot.data ?? const <String, dynamic>{};
            _fill(data);
            return Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SettingsSection(
                    icon: Icons.storefront_rounded,
                    title: "Shop details",
                    subtitle: "Shop identity and contact details.",
                    children: [
                      _field(
                        key: const ValueKey("settings-name"),
                        controller: _name,
                        label: "Shop name",
                        hint: "Mother India Food Shop",
                        helper: "Used as the UPI payee name for preorder payments.",
                        icon: Icons.storefront_outlined,
                        textCapitalization: TextCapitalization.words,
                        validator: (value) => _required(value, "Enter the shop name."),
                      ),
                      const SizedBox(height: 14),
                      _field(
                        key: const ValueKey("settings-phone"),
                        controller: _phone,
                        label: "Phone number",
                        hint: "+91 98765 43210",
                        helper: "Shown on the Visit page with a tap-to-call button. Use 10 digits or +91.",
                        icon: Icons.call_outlined,
                        keyboardType: TextInputType.phone,
                        autocorrect: false,
                        validator: _validatePhone,
                      ),
                      const SizedBox(height: 14),
                      _field(
                        key: const ValueKey("settings-whatsapp"),
                        controller: _whatsapp,
                        label: "WhatsApp number",
                        hint: "+91 98765 43210",
                        helper: "Customers message this number to order on WhatsApp. Use 10 digits or +91.",
                        icon: Icons.chat_outlined,
                        keyboardType: TextInputType.phone,
                        autocorrect: false,
                        validator: _validateWhatsapp,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    icon: Icons.location_on_rounded,
                    title: "Visit & payment",
                    subtitle: "Address, hours and UPI shown to customers.",
                    children: [
                      _field(
                        key: const ValueKey("settings-address"),
                        controller: _address,
                        label: "Address",
                        hint: "Street, area, city, PIN",
                        helper: "Shown on Visit with a copy button and directions. Also used in the site footer.",
                        icon: Icons.place_outlined,
                        keyboardType: TextInputType.streetAddress,
                        textCapitalization: TextCapitalization.words,
                        minLines: 1,
                        maxLines: 2,
                        validator: (value) => _required(value, "Enter the shop address."),
                      ),
                      const SizedBox(height: 14),
                      _field(
                        key: const ValueKey("settings-hours"),
                        controller: _hours,
                        label: "Opening hours",
                        hint: "Daily, 8:00 AM - 9:00 PM",
                        helper:
                            "Use a daily range like Daily, 8:00 AM - 9:00 PM to show Open now or Closed now on Visit.",
                        icon: Icons.schedule_outlined,
                        validator: (value) => _required(value, "Enter the opening hours."),
                      ),
                      const SizedBox(height: 14),
                      _field(
                        key: const ValueKey("settings-upi"),
                        controller: _upiId,
                        label: "UPI ID (optional)",
                        hint: "name@bank",
                        helper: "Used for preorder UPI payments in the app. Leave blank to hide the UPI option.",
                        icon: Icons.qr_code_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        validator: (value) {
                          final upiId = (value ?? "").trim();
                          if (upiId.isEmpty || isValidUpiId(upiId)) return null;
                          return "Enter a UPI ID like name@bank (one @).";
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: Listenable.merge([_name, _phone, _address, _hours, _whatsapp, _upiId]),
                    builder: (context, _) => _customerPreview(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    _SettingsNotice(message: _error!, color: surfaceError(context), icon: Icons.error_outline_rounded),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    _SettingsNotice(
                        message: _message!, color: surfaceSuccess(context), icon: Icons.check_circle_outline_rounded),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    key: const ValueKey("save-settings"),
                    onPressed: _saving ? null : () => _save(data),
                    style: surfaceFilledButtonStyle(context),
                    icon: _saving
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: surfaceFilledForeground(context)),
                          )
                        : const Icon(Icons.check_rounded, size: 19),
                    label: Text(_saving ? "Saving…" : "Save settings"),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.icon, required this.title, required this.subtitle, required this.children});

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration:
                    BoxDecoration(color: primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, size: 18, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700, height: 1.2)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: muted, fontSize: 11.5, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _SettingsPreviewRow extends StatelessWidget {
  const _SettingsPreviewRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.note,
    this.noteColor,
    this.warning = false,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String note;
  final Color? noteColor;
  final bool warning;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final danger = surfaceError(context);
    final noteTint = warning ? danger : (noteColor ?? muted);
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: warning ? danger : Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                ),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w600, height: 1.35)),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: TextStyle(
                    color: noteTint,
                    fontSize: 11.5,
                    height: 1.35,
                    fontWeight: warning ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsNotice extends StatelessWidget {
  const _SettingsNotice({required this.message, required this.color, required this.icon});

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 9),
            Expanded(
              child: Text(message,
                  style: TextStyle(color: color, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}
