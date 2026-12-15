import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/auth_service.dart";
import "../../core/theme.dart";
import "admin_helpers.dart";

List<Map<String, dynamic>> rows(Map<String, dynamic> data, String key) =>
    ((data[key] as List?) ?? const []).cast<Map<String, dynamic>>();

Future<bool> confirmAction(
  BuildContext context,
  String title,
  Future<void> Function() action, {
  String success = "Saved.",
  String body = "This writes an audit row. Continue?",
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
    this.onOpenSettlement,
    this.onOpenProducts,
    this.onOpenCustomers,
    this.active = true,
    this.refreshToken = 0,
  });

  final VoidCallback? onOpenOrders;
  final VoidCallback? onOpenSettlement;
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
    setState(() => _data = apiClient.get("/admin/dashboard"));
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: marigold));
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Dashboard unavailable",
            body: "The API did not answer. Check the connection and try again.",
            action: OutlinedButton(onPressed: _refresh, child: const Text("Try again")),
          );
        }
        final data = snapshot.data ?? {};
        final name = authService.current.value?.name.split(" ").first ?? "there";
        final settlements = ((data["recentSettlements"] as List?) ?? const []).cast<Map<String, dynamic>>();
        return RefreshIndicator(
          color: brand,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [maroon, Color(0xFF7A101C), brand], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text("TODAY AT THE COUNTER", style: TextStyle(color: marigold, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 1.6)),
                        const Spacer(),
                        Text(
                          DateFormat("hh:mm a").format(DateTime.now()),
                          style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 10.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text("Namaskaram, $name.", style: const TextStyle(color: cream, fontSize: 22, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat("EEEE, dd MMMM").format(DateTime.now()),
                      style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    const Text("Revenue today", style: TextStyle(color: Color(0xFFD8BFA9), fontSize: 10.5)),
                    const SizedBox(height: 2),
                    Text(
                      formatPaise((data["todayRevenuePaise"] as num?)?.toInt() ?? 0),
                      style: const TextStyle(color: cream, fontSize: 34, fontWeight: FontWeight.w700, height: 1.05),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: "Orders",
                      value: "${(data["todayOrders"] as num?)?.toInt() ?? 0}",
                      caption: "today",
                      icon: Icons.receipt_long_rounded,
                      accent: brand,
                      onTap: widget.onOpenOrders,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Metric(
                      label: "Outstanding",
                      value: formatPaise((data["totalOutstandingPaise"] as num?)?.toInt() ?? 0),
                      caption: "on cards",
                      icon: Icons.account_balance_wallet_rounded,
                      accent: leaf,
                      onTap: widget.onOpenSettlement,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _Metric(
                label: "Pending approvals",
                value: "${(data["pendingApprovals"] as num?)?.toInt() ?? 0}",
                caption: "customers waiting for regular status",
                icon: Icons.how_to_reg_rounded,
                accent: marigold,
                wide: true,
                onTap: widget.onOpenCustomers,
              ),
              const SizedBox(height: 22),
              Text("Jump to", style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _Shortcut(icon: Icons.receipt_long_rounded, label: "Orders", onTap: widget.onOpenOrders)),
                  const SizedBox(width: 8),
                  Expanded(child: _Shortcut(icon: Icons.payments_rounded, label: "Settle card", onTap: widget.onOpenSettlement)),
                  const SizedBox(width: 8),
                  Expanded(child: _Shortcut(icon: Icons.inventory_2_rounded, label: "Catalogue", onTap: widget.onOpenProducts)),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Text("Recent settlements", style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  const Text("Latest 5", style: TextStyle(color: muted, fontSize: 11)),
                ],
              ),
              const SizedBox(height: 10),
              if (settlements.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
                  child: const Text(
                    "No settlements yet. Cleared cards will appear here.",
                    style: TextStyle(color: muted, fontSize: 12.5),
                  ),
                )
              else
                for (final entry in settlements)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(color: leaf.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.south_west_rounded, size: 17, color: leaf),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            entry["customerName"] as String? ?? entry["userId"] as String? ?? "Customer",
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        Text(
                          formatPaise((entry["paidPaise"] as num?)?.toInt() ?? 0),
                          style: const TextStyle(color: leaf, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ],
                    ),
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
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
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
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
        child: Column(
          children: [
            Icon(icon, color: maroon, size: 21),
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
            Icon(icon, size: 42, color: muted),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12.5, height: 1.5)),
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

  @override
  void didUpdateWidget(covariant AdminOrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.active && widget.active) || oldWidget.refreshToken != widget.refreshToken) {
      refresh();
    }
  }

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/orders"));
  }

  Future<void> move(String id, String status) async {
    if (_moving.contains(id)) return;
    setState(() => _moving.add(id));
    try {
      await apiClient.post("/orders/$id/status", {"status": status});
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text("Order marked $status.")));
      }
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Cancel this preorder?"),
        content: Text(
          "${name.isEmpty ? "The customer" : name}'s preorder will be marked cancelled and will not be charged. This cannot be undone.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Keep order")),
          FilledButton(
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Orders unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(onPressed: refresh, child: const Text("Try again")),
          );
        }
        final orders = rows(snapshot.data ?? {}, "orders");
        if (orders.isEmpty) {
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(28),
              children: const [
                SizedBox(height: 60),
                Icon(Icons.receipt_long_outlined, size: 42, color: muted),
                SizedBox(height: 12),
                Text("No preorders yet.", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600)),
                SizedBox(height: 4),
                Text("New orders appear here as customers place them.", textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12.5)),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final id = order["id"] as String? ?? "";
              final status = order["status"] as String? ?? "";
              final next = {"placed": "confirmed", "confirmed": "ready", "ready": "completed"}[status];
              final pickup = DateTime.tryParse(order["pickupAt"] as String? ?? "");
              final note = order["note"] as String? ?? "";
              final phone = order["customerPhone"] as String? ?? "";
              final items = ((order["items"] as List?) ?? const []).cast<Map<String, dynamic>>();
              final busy = _moving.contains(id);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(order["customerName"] as String? ?? "", style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor(status).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(color: statusColor(status), fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                            ),
                          ),
                        ],
                      ),
                      if (phone.isNotEmpty) Text(phone, style: const TextStyle(color: muted, fontSize: 12)),
                      if (pickup != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.schedule_rounded, size: 14, color: brand),
                            const SizedBox(width: 5),
                            Text(
                              "Pickup ${DateFormat("EEE, dd MMM · hh:mm a").format(pickup.toLocal())}",
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Row(
                            children: [
                              Text("${item["qty"]} ×", style: const TextStyle(color: muted, fontSize: 12)),
                              const SizedBox(width: 5),
                              Expanded(child: Text(item["name"] as String? ?? "", style: const TextStyle(fontSize: 12.5))),
                              Text(
                                formatPaise((item["lineTotalPaise"] as num?)?.toInt() ?? 0),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      if (note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text("Note: $note", style: const TextStyle(color: muted, fontSize: 12, height: 1.4)),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text("Total", style: const TextStyle(color: muted, fontSize: 12)),
                          const Spacer(),
                          Text(formatPaise((order["totalPaise"] as num?)?.toInt() ?? 0), style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 15)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (busy)
                        const LinearProgressIndicator(minHeight: 3)
                      else
                        Wrap(
                          spacing: 8,
                          children: [
                            if (next != null) OutlinedButton(onPressed: () => move(id, next), child: Text("Mark $next")),
                            if (status == "placed" || status == "confirmed")
                              OutlinedButton(onPressed: () => cancelOrder(order), child: const Text("Cancel")),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class AdminSettlementPage extends StatefulWidget {
  const AdminSettlementPage({super.key, this.active = true, this.refreshToken = 0});

  final bool active;
  final int refreshToken;

  @override
  State<AdminSettlementPage> createState() => _AdminSettlementPageState();
}

class _AdminSettlementPageState extends State<AdminSettlementPage> {
  late Future<Map<String, dynamic>> _customers = apiClient.get("/admin/customers");
  String? _uid;
  String _mode = "full";
  String _method = "cash";
  final _paid = TextEditingController();
  final _note = TextEditingController();
  bool _reauth = false;
  bool _sending = false;
  String? _error;
  String? _success;
  Map<String, dynamic>? _receipt;
  Future<Map<String, dynamic>>? _previewFuture;

  /// One key per settlement intent so a lost response can be retried without
  /// charging twice. Changing any field starts a new intent.
  String? _intentKey;

  @override
  void didUpdateWidget(covariant AdminSettlementPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.active && widget.active) || oldWidget.refreshToken != widget.refreshToken) {
      _reloadCustomers();
    }
  }

  @override
  void dispose() {
    _paid.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _reloadCustomers() async {
    setState(() {
      _customers = apiClient.get("/admin/customers");
      _refreshPreview();
    });
    try {
      await _customers;
    } catch (_) {
      // The FutureBuilder shows the error and the retry control.
    }
  }

  void _changed(VoidCallback change) {
    _intentKey = null;
    setState(change);
  }

  void _refreshPreview() {
    if (_uid == null) {
      _previewFuture = null;
      return;
    }
    final paid = _mode == "partial" ? ((double.tryParse(_paid.text) ?? 0) * 100).round() : 0;
    _previewFuture = apiClient.get(
      "/admin/settlements/preview?userId=${Uri.encodeComponent(_uid!)}&mode=$_mode&paidPaise=$paid",
    );
  }

  Future<void> _settle() async {
    if (_uid == null || _sending) return;
    if (!_reauth) {
      setState(() => _error = "Confirm that you re-authenticated with the customer present.");
      return;
    }
    final body = <String, dynamic>{
      "userId": _uid,
      "mode": _mode,
      "method": _method,
      "note": _note.text.trim(),
    };
    if (_mode == "partial") {
      final rupees = double.tryParse(_paid.text.trim());
      if (rupees == null || rupees <= 0) {
        setState(() => _error = "Enter the amount received, in rupees.");
        return;
      }
      // Integer paise, rounded once. The API rejects a fractional amount.
      body["paidPaise"] = (rupees * 100).round();
    }
    setState(() {
      _sending = true;
      _error = null;
      _success = null;
    });
    _intentKey ??= newIdempotencyKey();
    try {
      final response = await apiClient.post("/settlements", body, idempotencyKey: _intentKey);
      _intentKey = null;
      final entry = (response["entry"] as Map?)?.cast<String, dynamic>();
      if (!mounted) return;
      setState(() {
        _success = "Settlement recorded.";
        _receipt = entry;
        _reauth = false;
        _paid.clear();
        _note.clear();
      });
      await _reloadCustomers();
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _customers,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Customers unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(onPressed: _reloadCustomers, child: const Text("Try again")),
          );
        }
        final customers = rows(snapshot.data ?? {}, "customers");
        return RefreshIndicator(
          onRefresh: _reloadCustomers,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lock_clock_rounded, size: 18, color: brand),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Settling is a sensitive action. The server accepts it only within 15 minutes of a real sign-in. If it is rejected, sign out and sign in again.",
                        style: TextStyle(color: muted, fontSize: 11.5, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: ValueKey("settle-customer-$_uid"),
                initialValue: _uid,
                decoration: const InputDecoration(labelText: "Customer"),
                items: [
                  const DropdownMenuItem(value: null, child: Text("Choose a customer")),
                  ...customers.map((customer) => DropdownMenuItem(
                        value: customer["uid"] as String,
                        child: Text("${customer["name"]} · ${formatPaise(customer["balancePaise"] as int? ?? 0)}"),
                      )),
                ],
                onChanged: (value) => _changed(() {
                  _uid = value;
                  _reauth = false;
                  _receipt = null;
                  _success = null;
                  _refreshPreview();
                }),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey("settle-mode-$_mode"),
                initialValue: _mode,
                decoration: const InputDecoration(labelText: "Mode"),
                items: const [
                  DropdownMenuItem(value: "full", child: Text("Full settlement (discount applies)")),
                  DropdownMenuItem(value: "partial", child: Text("Partial (no discount)")),
                ],
                onChanged: (value) => _changed(() {
                  _mode = value ?? "full";
                  _refreshPreview();
                }),
              ),
              if (_mode == "partial")
                TextField(
                  controller: _paid,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: "Amount received (₹)"),
                  onChanged: (_) => _changed(_refreshPreview),
                ),
              DropdownButtonFormField<String>(
                key: ValueKey("settle-method-$_method"),
                initialValue: _method,
                decoration: const InputDecoration(labelText: "Method"),
                items: const [
                  DropdownMenuItem(value: "cash", child: Text("Cash")),
                  DropdownMenuItem(value: "upi", child: Text("UPI")),
                ],
                onChanged: (value) => _changed(() => _method = value ?? "cash"),
              ),
              TextField(
                controller: _note,
                maxLength: 300,
                decoration: const InputDecoration(labelText: "Note (optional)", counterText: ""),
                onChanged: (_) => _intentKey = null,
              ),
              CheckboxListTile(
                value: _reauth,
                onChanged: _sending ? null : (value) => setState(() => _reauth = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  "I re-authenticated with the customer present.",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text("Required before recording money.", style: TextStyle(fontSize: 11.5)),
              ),
              const SizedBox(height: 8),
              if (_uid == null)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      "Choose a customer to see the server's settlement calculation.",
                      style: TextStyle(color: muted, fontSize: 12.5),
                    ),
                  ),
                )
              else
                FutureBuilder<Map<String, dynamic>>(
                  future: _previewFuture,
                  builder: (context, previewSnapshot) {
                    if (previewSnapshot.connectionState == ConnectionState.waiting) {
                      return const Card(
                        color: maroon,
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: LinearProgressIndicator(color: marigold),
                        ),
                      );
                    }
                    if (previewSnapshot.hasError) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Preview unavailable", style: TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 4),
                              Text(apiErrorMessage(previewSnapshot.error!), style: const TextStyle(color: muted, fontSize: 12)),
                              TextButton(onPressed: () => setState(_refreshPreview), child: const Text("Try again")),
                            ],
                          ),
                        ),
                      );
                    }
                    final data = previewSnapshot.data;
                    if (data == null) return const SizedBox.shrink();
                    final balance = (data["balancePaise"] as num?)?.toInt() ?? 0;
                    final rateBps = (data["discountRateBps"] as num?)?.toInt() ?? 0;
                    final preview = (data["preview"] as Map?)?.cast<String, dynamic>();
                    if (balance <= 0) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text("This card has nothing outstanding.", style: TextStyle(color: leaf, fontWeight: FontWeight.w600)),
                        ),
                      );
                    }
                    if (preview == null) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            "Enter a partial amount between ₹0.01 and the full balance to see the calculation.",
                            style: TextStyle(color: muted, fontSize: 12.5, height: 1.45),
                          ),
                        ),
                      );
                    }
                    final discount = (preview["discountPaise"] as num?)?.toInt() ?? 0;
                    final collect = (preview["paidPaise"] as num?)?.toInt() ?? 0;
                    final after = (preview["balanceAfterPaise"] as num?)?.toInt() ?? balance;
                    return Card(
                      color: maroon,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "SERVER MATH · ${(rateBps / 100).toStringAsFixed(rateBps % 100 == 0 ? 0 : 1)}% RATE",
                              style: const TextStyle(color: marigold, fontSize: 11),
                            ),
                            const SizedBox(height: 4),
                            Text("Balance ${formatPaise(balance)}", style: const TextStyle(color: cream, fontSize: 22, fontWeight: FontWeight.w700)),
                            Text("Discount ${formatPaise(discount)}", style: const TextStyle(color: cream)),
                            Text("Collect ${formatPaise(collect)}", style: const TextStyle(color: marigold, fontSize: 18, fontWeight: FontWeight.w700)),
                            Text("Balance after ${formatPaise(after)}", style: const TextStyle(color: cream)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _uid == null || _sending ? null : _settle,
                child: _sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                    : const Text("Confirm settlement"),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                  child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
                ),
              ],
              if (_success != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: leaf.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_success!, style: const TextStyle(color: leaf, fontWeight: FontWeight.w600, fontSize: 12.5)),
                      if (_receipt != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          "Receipt ${_receipt!["id"] ?? ""}",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                        Text(
                          "Collected ${formatPaise((_receipt!["paidPaise"] as num?)?.toInt() ?? 0)} · ${_receipt!["method"] ?? ""}",
                          style: const TextStyle(color: ink, fontSize: 12.5),
                        ),
                        Text(
                          "Balance after ${formatPaise((_receipt!["balanceAfterPaise"] as num?)?.toInt() ?? 0)}",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key, this.active = true, this.refreshToken = 0});

  final bool active;
  final int refreshToken;

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  late Future<List<Object>> _data = _load();
  final _search = TextEditingController();
  String _query = "";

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
    setState(() => _data = next);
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
      builder: (context) => _ProductEditorSheet(product: product, categories: categories),
    );
    if (!mounted || result == null) return;
    await refresh();
    if (!mounted || result != "saved") return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(product == null ? "Product added." : "Product saved.")));
  }

  Widget _emptyCatalogue(List<Map<String, dynamic>> categories) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _AdminNoticeCard(
        icon: Icons.inventory_2_outlined,
        title: "No products yet",
        body: categories.isEmpty
            ? "Add a category in the shop admin first. Every product here needs a category."
            : "Add the first item so it appears on the menu.",
        action: categories.isEmpty
            ? null
            : FilledButton.icon(
                onPressed: () => _openEditor(null, categories),
                icon: const Icon(Icons.add_rounded),
                label: const Text("Add the first product"),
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
    final available = product["isAvailable"] == true;
    final price = (product["pricePaise"] as num?)?.toInt() ?? 0;
    final name = product["name"] as String? ?? "";
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onTap: () => _openEditor(product, categories),
        title: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          "${categoryName.isEmpty ? "Uncategorised" : categoryName} · ${available ? "Available" : "Sold out"}",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(formatPaise(price), style: const TextStyle(color: brand, fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, color: muted, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Object>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: _AdminEmpty(
              icon: Icons.cloud_off_rounded,
              title: "Catalogue unavailable",
              body: apiErrorMessage(snapshot.error!),
              action: OutlinedButton(onPressed: refresh, child: const Text("Try again")),
            ),
          );
        }
        final products = rows(snapshot.data![0] as Map<String, dynamic>, "products");
        final catalog = snapshot.data![1] as Map<String, dynamic>;
        final categories = ((catalog["categories"] as List?) ?? const []).cast<Map<String, dynamic>>();
        final filtered = products.where((product) => matchesProductQuery(product, _query)).toList();
        return Scaffold(
          floatingActionButton: categories.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openEditor(null, categories),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text("New product"),
                ),
          body: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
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
                  const SizedBox(height: 10),
                  Text(
                    _query.isEmpty ? "${products.length} products" : "${filtered.length} of ${products.length} products",
                    style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.2),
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
  const _ProductEditorSheet({required this.product, required this.categories});

  final Map<String, dynamic>? product;
  final List<Map<String, dynamic>> categories;

  @override
  State<_ProductEditorSheet> createState() => _ProductEditorSheetState();
}

class _ProductEditorSheetState extends State<_ProductEditorSheet> {
  late final bool _isNew = widget.product == null;
  late final TextEditingController _name;
  late final TextEditingController _nameTa;
  late final TextEditingController _price;
  late final TextEditingController _regular;
  late final TextEditingController _image;
  late final TextEditingController _description;
  String? _categoryId;
  bool _available = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final product = widget.product ?? const <String, dynamic>{};
    _name = TextEditingController(text: product["name"] as String? ?? "");
    _nameTa = TextEditingController(text: product["nameTa"] as String? ?? "");
    final price = (product["pricePaise"] as num?)?.toInt() ?? 0;
    final regular = (product["regularPricePaise"] as num?)?.toInt();
    _price = TextEditingController(text: _isNew ? "" : _rupees(price));
    _regular = TextEditingController(text: regular == null ? "" : _rupees(regular));
    _image = TextEditingController(text: product["imageUrl"] as String? ?? "");
    _description = TextEditingController(text: product["description"] as String? ?? "");
    _available = product["isAvailable"] as bool? ?? true;

    final categoryIds = widget.categories.map((category) => category["id"]).toSet();
    _categoryId = product["categoryId"] as String?;
    if (!categoryIds.contains(_categoryId)) {
      _categoryId = widget.categories.isEmpty ? null : widget.categories.first["id"] as String?;
    }
  }

  static String _rupees(int paise) => (paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2);

  @override
  void dispose() {
    for (final controller in [_name, _nameTa, _price, _regular, _image, _description]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fail(String message) => setState(() => _error = message);

  Future<void> _save() async {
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
    final regularText = _regular.text.trim();
    final regular = regularText.isEmpty ? null : double.tryParse(regularText);
    if (regularText.isNotEmpty && (regular == null || regular < 0)) {
      _fail("Enter a valid regular price, or leave it blank.");
      return;
    }
    if (regular != null && regular < price) {
      _fail("The regular price must be at least the sale price.");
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
      regularPricePaise: regular == null ? null : (regular * 100).round(),
      imageUrl: _image.text,
      isAvailable: _available,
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
      body: "It disappears from the menu and catalogue immediately. Past orders keep their own copy. This cannot be undone.",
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
        height: (media.size.height - media.viewInsets.bottom) * 0.92,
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
                        Text(_isNew ? "New product" : "Edit product", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                        Text(
                          _isNew ? "It appears on the menu as soon as you save." : "Changes reach the menu as soon as you save.",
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
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: "Name"),
                  ),
                  TextField(
                    controller: _nameTa,
                    decoration: const InputDecoration(
                      labelText: "Tamil name (optional)",
                      helperText: "Used when the Tamil menu is on.",
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _price,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: "Price (₹)"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _regular,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: "Regular price (₹)", helperText: "Optional"),
                        ),
                      ),
                    ],
                  ),
                  if (widget.categories.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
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
                  TextField(
                    controller: _image,
                    decoration: const InputDecoration(
                      labelText: "Image URL (optional)",
                      hintText: "/images/mysore-pak.jpg",
                    ),
                  ),
                  TextField(
                    controller: _description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: "Description (optional)"),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _available,
                    onChanged: _saving ? null : (value) => setState(() => _available = value),
                    title: const Text("Available to order", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: const Text("Sold-out products stay visible but cannot be added.", style: TextStyle(fontSize: 11.5)),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                      child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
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
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                      : Text(_isNew ? "Add product" : "Save product"),
                ),
              ),
            ),
          ],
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
    setState(() => _data = next);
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
    final regulars = offer["audience"] == "regular";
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
                  Text(_discountLabel(offer), style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 15)),
                ],
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 12, height: 1.4)),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  _AdminChip(label: regulars ? "REGULARS" : "EVERYONE", color: regulars ? maroon : brand),
                  const SizedBox(width: 6),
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
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: _AdminEmpty(
              icon: Icons.cloud_off_rounded,
              title: "Offers unavailable",
              body: apiErrorMessage(snapshot.error!),
              action: OutlinedButton(onPressed: refresh, child: const Text("Try again")),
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
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                const Text(
                  "Audience is configuration: everyone or regulars only. Guests never receive member offers.",
                  style: TextStyle(color: muted, fontSize: 12, height: 1.45),
                ),
                const SizedBox(height: 12),
                if (offers.isEmpty)
                  _AdminNoticeCard(
                    icon: Icons.local_offer_outlined,
                    title: "No offers yet",
                    body: "Publish a public or regulars-only offer. It starts immediately and can be paused at any time.",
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
  late String _audience;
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
    _audience = offer["audience"] as String? ?? "public";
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
      audience: _audience,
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
                        Text(_isNew ? "New offer" : "Edit offer", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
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
                    key: ValueKey("offer-editor-audience-$_audience"),
                    initialValue: _audience,
                    decoration: const InputDecoration(labelText: "Audience"),
                    items: const [
                      DropdownMenuItem(value: "public", child: Text("Everyone")),
                      DropdownMenuItem(value: "regular", child: Text("Regulars only")),
                    ],
                    onChanged: (value) => setState(() => _audience = value ?? "public"),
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
                    title: const Text("Live for customers", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Text(
                      _active ? "Visible wherever the offer applies." : "Hidden until you switch it back on.",
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                      child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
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
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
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
    setState(() => _data = apiClient.get("/admin/customers"));
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
  }

  Future<void> setStatus(Map<String, dynamic> customer, bool approve) async {
    final uid = customer["uid"] as String? ?? "";
    if (uid.isEmpty || _moving.contains(uid) || customerRoleOf(customer) == "admin") return;
    final name = (customer["name"] as String? ?? "").trim();
    await confirmAction(
      context,
      approve ? 'Approve ${name.isEmpty ? "this customer" : name}?' : "Revoke regular status?",
      () async {
        setState(() => _moving.add(uid));
        try {
          await apiClient.post("/admin/customers/$uid/${approve ? "approve" : "revoke"}", {});
          await refresh();
        } finally {
          if (mounted) setState(() => _moving.remove(uid));
        }
      },
      success: approve ? "Regular approved." : "Regular status revoked.",
      body: approve
          ? "They get member prices, regulars-only offers and a privilege card from now on. This writes an audit row."
          : "Member prices and regulars-only offers disappear immediately. Their outstanding balance stays on the books and can still be settled. This writes an audit row.",
      confirmLabel: approve ? "Approve" : "Revoke status",
      destructive: !approve,
    );
  }

  Future<void> _addRegular() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _NewRegularSheet(),
    );
    if (!mounted || created != true) return;
    await refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text("Account created. Approve it to unlock member pricing.")));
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
        "pending" => 0,
        "admin" => 1,
        _ => 2,
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Customers unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(onPressed: refresh, child: const Text("Try again")),
          );
        }
        final all = rows(snapshot.data ?? {}, "customers");
        final pending = all.where((customer) => customerRoleOf(customer) == "pending").length;
        final filtered = all.where((customer) => matchesCustomerQuery(customer, _query)).toList()
          ..sort((a, b) {
            final rank = _rank(a).compareTo(_rank(b));
            if (rank != 0) return rank;
            final an = (a["name"] as String? ?? "").toLowerCase();
            final bn = (b["name"] as String? ?? "").toLowerCase();
            return an.compareTo(bn);
          });
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            children: [
              if (all.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                    pending == 0
                        ? "${all.length} ${all.length == 1 ? "account" : "accounts"} · all approved"
                        : "${all.length} ${all.length == 1 ? "account" : "accounts"} · $pending waiting",
                    style: const TextStyle(color: muted, fontSize: 12),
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
                  onPressed: _addRegular,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: const Text("New regular"),
                ),
                const SizedBox(height: 14),
              ],
              if (all.isEmpty)
                _AdminNoticeCard(
                  icon: Icons.people_outline_rounded,
                  title: "No customers yet",
                  body: "Add a counter account for a regular, or wait for a customer to sign in to the app.",
                  action: FilledButton.icon(
                    onPressed: _addRegular,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                    label: const Text("Add the first regular"),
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
    final balance = (customer["balancePaise"] as num?)?.toInt() ?? 0;
    final chipColor = switch (role) {
      "admin" => maroon,
      "regular" => leaf,
      _ => marigold,
    };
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
                        Text(
                          "Balance ${formatPaise(balance)}",
                          style: TextStyle(
                            color: balance > 0 ? brand : muted,
                            fontWeight: balance > 0 ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (role == "admin")
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Tooltip(
                    message: "Admin accounts are managed in the admin console",
                    child: Icon(Icons.verified_user_rounded, color: maroon, size: 22),
                  ),
                )
              else if (busy)
                const SizedBox(
                  width: 84,
                  height: 44,
                  child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                )
              else if (role == "pending")
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: _compactFilled,
                    onPressed: () => setStatus(customer, true),
                    child: const Text("Approve"),
                  ),
                )
              else
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    style: _compactDanger,
                    onPressed: () => setStatus(customer, false),
                    child: const Text("Revoke"),
                  ),
                ),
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

class _NewRegularSheet extends StatefulWidget {
  const _NewRegularSheet();

  @override
  State<_NewRegularSheet> createState() => _NewRegularSheetState();
}

class _NewRegularSheetState extends State<_NewRegularSheet> {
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
                const Expanded(child: Text("New regular account", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
                IconButton(tooltip: "Close", onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ],
            ),
            const Text(
              "Creates a counter account for a regular. It starts pending; approve it here to unlock member prices, offers and the privilege card.",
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
                decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _create,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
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

  void _retry() => setState(() => _data = _load());

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
          child: Row(
            children: [
              const Expanded(child: Text("Customer", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              IconButton(tooltip: "Close", onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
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
              final ledger = rows(data, "ledger");
              final orders = rows(data, "orders");
              final name = (customer["name"] as String? ?? "").trim();
              final phone = (customer["phone"] as String? ?? "").trim();
              final role = customerRoleOf(customer);
              final balance = (customer["balancePaise"] as num?)?.toInt() ?? 0;
              final chipColor = switch (role) {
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
                        backgroundColor: maroon,
                        child: Text(
                          initialsOf(name.isEmpty ? "Customer" : name),
                          style: const TextStyle(color: marigold, fontWeight: FontWeight.w800, fontSize: 14),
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
                            if (phone.isNotEmpty)
                              Text(phone, style: const TextStyle(color: muted, fontSize: 12.5)),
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
                    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Outstanding balance", style: TextStyle(color: muted, fontSize: 11)),
                        const SizedBox(height: 2),
                        Text(formatPaise(balance), style: TextStyle(color: balance > 0 ? brand : leaf, fontSize: 28, fontWeight: FontWeight.w700, height: 1.1)),
                        const SizedBox(height: 8),
                        Text(
                          "Joined ${adminDateLabel(customer["createdAt"])}"
                          "${(customer["oldestUnpaidAt"] as String?) == null ? "" : " · oldest unpaid ${adminDateLabel(customer["oldestUnpaidAt"])}"}",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                        if (role == "admin") ...[
                          const SizedBox(height: 8),
                          const Text(
                            "Admin accounts are managed in the admin console and cannot be approved or revoked here.",
                            style: TextStyle(color: maroon, fontSize: 11.5, height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Text("Statement", style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text("${ledger.length} ${ledger.length == 1 ? "entry" : "entries"}", style: const TextStyle(color: muted, fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (ledger.isEmpty)
                    const Text("No entries yet. Charges appear when an order is completed; settlements appear when the card is cleared.", style: TextStyle(color: muted, fontSize: 12.5, height: 1.45))
                  else
                    for (final entry in ledger) _LedgerLine(entry: entry),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Text("Preorders", style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text("${orders.length} ${orders.length == 1 ? "order" : "orders"}", style: const TextStyle(color: muted, fontSize: 11)),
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

class _LedgerLine extends StatelessWidget {
  const _LedgerLine({required this.entry});

  final Map<String, dynamic> entry;

  @override
  Widget build(BuildContext context) {
    final type = entry["type"] as String? ?? "charge";
    final charge = (entry["chargePaise"] as num?)?.toInt() ?? 0;
    final paid = (entry["paidPaise"] as num?)?.toInt() ?? 0;
    final discount = (entry["discountPaise"] as num?)?.toInt() ?? 0;
    final balanceAfter = (entry["balanceAfterPaise"] as num?)?.toInt();
    final isCredit = charge == 0 && (paid > 0 || discount > 0);
    final amount = isCredit ? paid + discount : charge;
    final note = entry["note"] as String? ?? "";
    final label = switch (type) {
      "settlement" => "Settlement",
      "adjustment" => "Adjustment",
      _ => "Counter charge",
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: (isCredit ? leaf : brand).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(isCredit ? Icons.south_west_rounded : Icons.north_east_rounded, size: 16, color: isCredit ? leaf : brand),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                Text(
                  "${adminDateLabel(entry["createdAt"], pattern: "d MMM · hh:mm a")}"
                  "${note.isEmpty ? "" : " · $note"}${balanceAfter == null ? "" : " · balance ${formatPaise(balanceAfter)}"}",
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            "${isCredit ? "−" : "+"}${formatPaise(amount)}",
            style: TextStyle(color: isCredit ? leaf : brand, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ],
      ),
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
                  style: TextStyle(color: statusColor(status), fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.5),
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
    setState(() => _data = apiClient.get("/admin/campaigns"));
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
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
          ? "Every customer returns to the default shop theme immediately. This writes an audit row."
          : replaces
              ? 'This becomes the live campaign. "${live["name"]}" stops being live immediately, so customers see this campaign instead. This writes an audit row.'
              : "This becomes the live campaign for every customer. This writes an audit row.",
      confirmLabel: published ? "Unpublish" : replaces ? "Publish and replace" : "Publish",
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
    if (!mounted || action != "edit") return;
    await _edit(campaign);
  }

  Future<void> _create() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _CampaignEditorSheet(),
    );
    if (!mounted || saved != true) return;
    await refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text("Draft created. Publish it when it is ready.")));
  }

  Future<void> _edit(Map<String, dynamic> campaign) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _CampaignEditorSheet(campaign: campaign),
    );
    if (!mounted || saved != true) return;
    await refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text("Campaign saved.")));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Campaigns unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(onPressed: refresh, child: const Text("Try again")),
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
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
            children: [
              if (campaigns.isEmpty)
                _AdminNoticeCard(
                  icon: Icons.campaign_outlined,
                  title: "No campaigns yet",
                  body: "A campaign gives the shop a festival theme, hero and sections. Create a draft, preview it, then publish when it is ready.",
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
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        live == null
                            ? "Customers see the default shop theme until a campaign is published."
                            : '"${live["name"]}" is live for every customer.',
                        style: const TextStyle(color: muted, fontSize: 11.5, height: 1.4),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _create,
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
    final sections = campaignSectionsFor(campaign, asMember: true);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(campaign),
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
              Text(adminScheduleLabel(campaign), style: const TextStyle(color: muted, fontSize: 11.5)),
              const SizedBox(height: 2),
              Text(
                "${sections.length} ${sections.length == 1 ? "section" : "sections"} · updated ${adminDateLabel(campaign["updatedAt"], pattern: "d MMM")}",
                style: const TextStyle(color: muted, fontSize: 11),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text("v${campaign["version"] ?? 1}", style: const TextStyle(color: muted, fontSize: 10.5)),
                  const Spacer(),
                  TextButton.icon(
                    style: _compactText,
                    onPressed: () => _edit(campaign),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text("Edit"),
                  ),
                  const SizedBox(width: 4),
                  if (busy)
                    const SizedBox(
                      width: 92,
                      height: 44,
                      child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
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

class _CampaignPalette {
  const _CampaignPalette(this.name, this.colors);

  final String name;
  final Map<String, String> colors;
}

const _campaignPalettes = [
  _CampaignPalette("Festival maroon", {
    "primary": "#7e1d2d",
    "accent": "#d99a1e",
    "surface": "#fbf3e3",
    "onSurface": "#fff8e7",
  }),
  _CampaignPalette("Counter green", {
    "primary": "#1d5a3a",
    "accent": "#e6a41c",
    "surface": "#f6f1e4",
    "onSurface": "#fff8e7",
  }),
  _CampaignPalette("Marigold", {
    "primary": "#a35f05",
    "accent": "#7e1d2d",
    "surface": "#fdf2dc",
    "onSurface": "#fff8e7",
  }),
  _CampaignPalette("Ink", {
    "primary": "#241512",
    "accent": "#e6a41c",
    "surface": "#f4ede2",
    "onSurface": "#fff8e7",
  }),
];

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
      "regularOffers" => Icons.card_giftcard_rounded,
      "textBlock" => Icons.notes_rounded,
      "banner" => Icons.image_outlined,
      _ => Icons.widgets_outlined,
    };

String _campaignSectionDetail(Map<String, dynamic> section) {
  final type = section["type"] as String? ?? "";
  final ids = ((section["productIds"] ?? section["offerIds"]) as List?) ?? const [];
  return switch (type) {
    "productCarousel" => "${ids.length} ${ids.length == 1 ? "product" : "products"}",
    "offerGrid" => "${ids.length} ${ids.length == 1 ? "offer" : "offers"}",
    "regularOffers" => "Visible to approved regulars only",
    "textBlock" => (section["body"] as String? ?? "").trim().isEmpty ? "Text block" : (section["body"] as String).trim(),
    "banner" => (section["href"] as String? ?? "").trim().isEmpty ? "Banner" : (section["href"] as String).trim(),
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
  bool _asMember = true;

  @override
  Widget build(BuildContext context) {
    final campaign = widget.campaign;
    final theme = (campaign["theme"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final hero = (campaign["hero"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final primary = _campaignColor(theme["primary"], maroon);
    final onPrimary = _campaignColor(theme["onSurface"], paper);
    final accent = _campaignColor(theme["accent"], marigold);
    final surface = _campaignColor(theme["surface"], cream);
    final sections = campaignSectionsFor(campaign, asMember: _asMember);
    final allSections = campaignSectionsFor(campaign, asMember: true);
    final hidden = allSections.length - sections.length;
    final published = campaign["status"] == "published";
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
          child: Row(
            children: [
              const Expanded(child: Text("Campaign", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              IconButton(tooltip: "Close", onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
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
                        _swatch(surface),
                        const SizedBox(width: 6),
                        _swatch(onPrimary),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      (hero["title"] as String? ?? "").trim().isEmpty ? (campaign["name"] as String? ?? "Campaign") : hero["title"] as String,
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
              const SizedBox(height: 14),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text("Guest")),
                  ButtonSegment(value: true, label: Text("Regular")),
                ],
                selected: {_asMember},
                onSelectionChanged: (values) => setState(() => _asMember = values.first),
              ),
              const SizedBox(height: 8),
              Text(
                _asMember
                    ? "Approved members see every section."
                    : "Guests see public sections only; member-offer blocks are hidden.",
                style: const TextStyle(color: muted, fontSize: 11.5),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text("Sections", style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  Text("${sections.length} shown", style: const TextStyle(color: muted, fontSize: 11)),
                ],
              ),
              const SizedBox(height: 8),
              if (sections.isEmpty)
                Text(
                  _asMember || hidden == 0
                      ? "No sections yet. Edit the campaign to add a text block, banner or member offers."
                      : "No public sections. Every section in this campaign is for members only.",
                  style: const TextStyle(color: muted, fontSize: 12.5, height: 1.45),
                )
              else
                for (final section in sections) _sectionLine(section),
              if (!_asMember && hidden > 0) ...[
                const SizedBox(height: 4),
                Text("$hidden member-only ${hidden == 1 ? "section" : "sections"} hidden from guests.", style: const TextStyle(color: marigold, fontSize: 11, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Schedule · ${adminScheduleLabel(campaign)}", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                    if (campaign["publishedAt"] != null) ...[
                      const SizedBox(height: 4),
                      Text("Published ${adminDateLabel(campaign["publishedAt"], pattern: "d MMM yyyy · hh:mm a")}", style: const TextStyle(color: muted, fontSize: 11.5)),
                    ],
                    const SizedBox(height: 4),
                    Text("Version ${campaign["version"] ?? 1} · updated ${adminDateLabel(campaign["updatedAt"])}", style: const TextStyle(color: muted, fontSize: 11.5)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, "edit"),
                icon: const Icon(Icons.edit_outlined, size: 19),
                label: const Text("Edit campaign"),
              ),
              const SizedBox(height: 6),
              const Text(
                "Preview only. Publish from the campaign list to change what customers see.",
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
          Icon(_campaignSectionIcon(type), size: 18, color: maroon),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.isEmpty ? campaignSectionLabel(type) : title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                Text(
                  _campaignSectionDetail(section),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          if (type == "regularOffers") ...[
            const SizedBox(width: 6),
            const _AdminChip(label: "MEMBERS", color: leaf),
          ],
        ],
      ),
    );
  }
}

class _CampaignEditorSheet extends StatefulWidget {
  const _CampaignEditorSheet({this.campaign});

  final Map<String, dynamic>? campaign;

  @override
  State<_CampaignEditorSheet> createState() => _CampaignEditorSheetState();
}

class _CampaignEditorSheetState extends State<_CampaignEditorSheet> {
  late final bool _editing = widget.campaign != null;
  late final TextEditingController _name;
  late final TextEditingController _slug;
  late final TextEditingController _heroTitle;
  late final TextEditingController _heroSubtitle;
  late final TextEditingController _ctaLabel;
  late final TextEditingController _ctaHref;
  late final TextEditingController _imageUrl;
  late DateTime _startsAt;
  late DateTime _endsAt;
  late Map<String, String> _theme;
  late int _paletteIndex;
  late List<Map<String, dynamic>> _sections;
  bool _slugTouched = false;
  int _step = 0;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final campaign = widget.campaign ?? const <String, dynamic>{};
    final hero = (campaign["hero"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final sourceTheme = (campaign["theme"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    _name = TextEditingController(text: campaign["name"] as String? ?? "");
    _slug = TextEditingController(text: campaign["slug"] as String? ?? "");
    _heroTitle = TextEditingController(text: hero["title"] as String? ?? "");
    _heroSubtitle = TextEditingController(text: hero["subtitle"] as String? ?? "");
    _ctaLabel = TextEditingController(text: hero["ctaLabel"] as String? ?? "See the menu");
    _ctaHref = TextEditingController(text: hero["ctaHref"] as String? ?? "/menu");
    _imageUrl = TextEditingController(text: hero["imageUrl"] as String? ?? "");
    _startsAt = DateTime.tryParse(campaign["startsAt"] as String? ?? "")?.toLocal() ?? DateTime.now();
    _endsAt = DateTime.tryParse(campaign["endsAt"] as String? ?? "")?.toLocal() ?? DateTime.now().add(const Duration(days: 30));
    if (!_endsAt.isAfter(_startsAt)) _endsAt = _startsAt.add(const Duration(days: 30));
    final fallback = _campaignPalettes.first.colors;
    _theme = {
      "primary": sourceTheme["primary"] as String? ?? fallback["primary"]!,
      "accent": sourceTheme["accent"] as String? ?? fallback["accent"]!,
      "surface": sourceTheme["surface"] as String? ?? fallback["surface"]!,
      "onSurface": sourceTheme["onSurface"] as String? ?? fallback["onSurface"]!,
    };
    _paletteIndex = _paletteIndexFor(_theme);
    _sections = [
      for (final section in campaignSectionsFor(campaign, asMember: true)) Map<String, dynamic>.from(section),
    ];
    _slugTouched = _editing;
  }

  int _paletteIndexFor(Map<String, String> theme) {
    for (var index = 0; index < _campaignPalettes.length; index++) {
      final colors = _campaignPalettes[index].colors;
      if (colors.entries.every((entry) => theme[entry.key] == entry.value)) return index;
    }
    return -1;
  }

  @override
  void dispose() {
    for (final controller in [_name, _slug, _heroTitle, _heroSubtitle, _ctaLabel, _ctaHref, _imageUrl]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _nameChanged(String value) {
    if (_slugTouched) return;
    final slug = campaignSlugFor(value);
    if (_slug.text != slug) _slug.text = slug;
  }

  String? _validateStep() {
    if (_step == 0) {
      if (_name.text.trim().isEmpty) return "Enter a campaign name.";
      if (_slug.text.trim().isEmpty) return "Enter a URL slug.";
      if (!_endsAt.isAfter(_startsAt)) return "The end date must be after the start date.";
    }
    if (_step == 1) {
      if (_heroTitle.text.trim().isEmpty) return "Enter a hero headline.";
      if (_ctaLabel.text.trim().isEmpty) return "Enter a button label.";
      if (_ctaHref.text.trim().isEmpty) return "Enter a button link.";
    }
    return null;
  }

  void _next() {
    final error = _validateStep();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (_step < 2) {
      setState(() {
        _step++;
        _error = null;
      });
      return;
    }
    _save();
  }

  void _back() {
    if (_step == 0) return;
    setState(() {
      _step--;
      _error = null;
    });
  }

  Future<void> _pickDate(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _startsAt : _endsAt,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      helpText: start ? "Campaign starts" : "Campaign ends",
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _startsAt = picked;
        if (!_endsAt.isAfter(_startsAt)) _endsAt = _startsAt.add(const Duration(days: 1));
      } else {
        _endsAt = picked;
        if (!_endsAt.isAfter(_startsAt)) _startsAt = _endsAt.subtract(const Duration(days: 1));
      }
      _error = null;
    });
  }

  void _moveSection(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _sections.length) return;
    setState(() {
      final section = _sections.removeAt(index);
      _sections.insert(target, section);
    });
  }

  Future<void> _removeSection(int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Remove this section?"),
        content: const Text("It is removed when you save the campaign."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Keep")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: brand),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Remove"),
          ),
        ],
      ),
    );
    if (ok == true && mounted) setState(() => _sections.removeAt(index));
  }

  Future<void> _addSection() async {
    final type = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text("Add a section"),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(context, "textBlock"), child: const Text("Text block")),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, "banner"), child: const Text("Banner")),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, "regularOffers"), child: const Text("Member offers")),
        ],
      ),
    );
    if (type == null || !mounted) return;
    if (type == "regularOffers") {
      setState(() => _sections.add({"type": "regularOffers", "title": "Extra for regulars"}));
      return;
    }
    final draft = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _SectionDraftDialog(type: type),
    );
    if (draft != null && mounted) setState(() => _sections.add(draft));
  }

  Future<void> _save() async {
    final error = _validateStep();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = <String, dynamic>{
      "name": _name.text.trim(),
      "slug": _slug.text.trim(),
      "startsAt": _startsAt.toUtc().toIso8601String(),
      "endsAt": _endsAt.toUtc().toIso8601String(),
      "theme": _theme,
      "hero": {
        "title": _heroTitle.text.trim(),
        "subtitle": _heroSubtitle.text.trim(),
        "imageUrl": _imageUrl.text.trim(),
        "ctaLabel": _ctaLabel.text.trim(),
        "ctaHref": _ctaHref.text.trim(),
      },
      "sections": _sections,
    };
    try {
      if (_editing) {
        final id = widget.campaign?["id"] as String? ?? "";
        await apiClient.patch("/admin/campaigns/$id", body);
      } else {
        await apiClient.post("/admin/campaigns", {...body, "status": "draft"});
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * 0.94,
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
                        Text(_editing ? "Edit campaign" : "New campaign", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                        Text(
                          _editing ? "Changes reach customers as soon as you save." : "Saved as a draft. Publish it when it is ready.",
                          style: const TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(tooltip: "Close", onPressed: _saving ? null : () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      for (var index = 0; index < 3; index++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: EdgeInsets.only(right: index == 2 ? 0 : 6),
                            decoration: BoxDecoration(
                              color: index <= _step ? brand : line,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Step ${_step + 1} of 3 · ${["Basics", "Hero", "Look & sections"][_step]}",
                    style: const TextStyle(color: muted, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_step == 0) ..._basicFields() else if (_step == 1) ..._heroFields() else ..._lookFields(),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                        child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(child: OutlinedButton(onPressed: _saving ? null : _back, child: const Text("Back"))),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _saving ? null : _next,
                      child: _saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                          : Text(_step < 2 ? "Continue" : (_editing ? "Save changes" : "Create draft")),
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

  List<Widget> _basicFields() => [
        TextField(
          key: const ValueKey("campaign-name"),
          controller: _name,
          onChanged: _nameChanged,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: "Campaign name"),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey("campaign-slug"),
          controller: _slug,
          onChanged: (_) => _slugTouched = true,
          decoration: const InputDecoration(
            labelText: "URL slug",
            helperText: "Lowercase letters, numbers and dashes.",
          ),
        ),
        const SizedBox(height: 10),
        _DateField(label: "Starts", value: adminDateLabel(_startsAt.toIso8601String()), onTap: () => _pickDate(true)),
        const SizedBox(height: 10),
        _DateField(label: "Ends", value: adminDateLabel(_endsAt.toIso8601String()), onTap: () => _pickDate(false)),
        const SizedBox(height: 12),
        const Text(
          "A published campaign replaces the shop theme until its end date. Customers still see the default theme if the window has passed.",
          style: TextStyle(color: muted, fontSize: 11.5, height: 1.45),
        ),
      ];

  List<Widget> _heroFields() => [
        TextField(
          key: const ValueKey("campaign-hero-title"),
          controller: _heroTitle,
          textCapitalization: TextCapitalization.sentences,
          maxLines: 2,
          decoration: const InputDecoration(labelText: "Hero headline"),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _heroSubtitle,
          textCapitalization: TextCapitalization.sentences,
          maxLines: 2,
          decoration: const InputDecoration(labelText: "Hero subtitle"),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _ctaLabel,
          decoration: const InputDecoration(labelText: "Button label"),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _ctaHref,
          decoration: const InputDecoration(labelText: "Button link", hintText: "/menu"),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _imageUrl,
          decoration: const InputDecoration(
            labelText: "Hero image path or URL",
            hintText: "/images/hero-festive-sweets.jpg",
            helperText: "Image upload is managed in the web editor; paste a hosted path or URL.",
          ),
        ),
      ];

  List<Widget> _lookFields() => [
        const Text("Theme", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_paletteIndex == -1)
              ChoiceChip(
                label: const Text("Current"),
                selected: true,
                onSelected: (_) {},
              ),
            for (var index = 0; index < _campaignPalettes.length; index++)
              ChoiceChip(
                label: Text(_campaignPalettes[index].name),
                selected: _paletteIndex == index,
                onSelected: (_) => setState(() {
                  _paletteIndex = index;
                  _theme = Map<String, String>.from(_campaignPalettes[index].colors);
                }),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Text("Sections", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const Spacer(),
            TextButton.icon(
              onPressed: _addSection,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text("Add"),
            ),
          ],
        ),
        if (_sections.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
            child: const Text(
              "No sections yet. Add a text block, banner or member offers. Product and offer grids stay on the web editor.",
              style: TextStyle(color: muted, fontSize: 12, height: 1.45),
            ),
          )
        else
          for (var index = 0; index < _sections.length; index++) _sectionRow(index),
        const SizedBox(height: 10),
        const Text(
          "Use the arrows to reorder sections. Removing a section is applied when you save.",
          style: TextStyle(color: muted, fontSize: 10.5),
        ),
      ];

  Widget _sectionRow(int index) {
    final section = _sections[index];
    final type = section["type"] as String? ?? "";
    final title = (section["title"] as String? ?? "").trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 4, 2, 4),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(
        children: [
          Icon(_campaignSectionIcon(type), size: 18, color: maroon),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.isEmpty ? campaignSectionLabel(type) : title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                Text(campaignSectionLabel(type), style: const TextStyle(color: muted, fontSize: 10)),
              ],
            ),
          ),
          IconButton(
            tooltip: "Move section up",
            onPressed: index == 0 ? null : () => _moveSection(index, -1),
            icon: const Icon(Icons.arrow_upward_rounded, size: 18),
          ),
          IconButton(
            tooltip: "Move section down",
            onPressed: index == _sections.length - 1 ? null : () => _moveSection(index, 1),
            icon: const Icon(Icons.arrow_downward_rounded, size: 18),
          ),
          IconButton(
            tooltip: "Remove section",
            onPressed: () => _removeSection(index),
            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: brand),
          ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(58),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      onPressed: onTap,
      child: Row(
        children: [
          const Icon(Icons.calendar_today_outlined, size: 18, color: maroon),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: muted, fontSize: 10.5)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(color: ink, fontSize: 13.5, fontWeight: FontWeight.w600)),
            ],
          ),
          const Spacer(),
          const Icon(Icons.chevron_right_rounded, color: muted),
        ],
      ),
    );
  }
}

class _SectionDraftDialog extends StatefulWidget {
  const _SectionDraftDialog({required this.type});

  final String type;

  @override
  State<_SectionDraftDialog> createState() => _SectionDraftDialogState();
}

class _SectionDraftDialogState extends State<_SectionDraftDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _href = TextEditingController();
  final _image = TextEditingController();
  String? _error;

  bool get _isBanner => widget.type == "banner";

  @override
  void dispose() {
    for (final controller in [_title, _body, _href, _image]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = "Enter a section title.");
      return;
    }
    if (_isBanner) {
      Navigator.pop(context, <String, dynamic>{
        "type": "banner",
        "title": title,
        "imageUrl": _image.text.trim(),
        "href": _href.text.trim(),
      });
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      "type": "textBlock",
      "title": title,
      "body": _body.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isBanner ? "New banner" : "New text block"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey("section-title"),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: "Title"),
            ),
            const SizedBox(height: 10),
            if (_isBanner) ...[
              TextField(
                controller: _image,
                decoration: const InputDecoration(labelText: "Image path or URL"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _href,
                decoration: const InputDecoration(labelText: "Link", hintText: "/menu"),
              ),
            ] else
              TextField(
                controller: _body,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: "Text"),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: brand, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        FilledButton(onPressed: _submit, child: const Text("Add")),
      ],
    );
  }
}


class AdminAuditPage extends StatefulWidget {
  const AdminAuditPage({super.key});

  @override
  State<AdminAuditPage> createState() => _AdminAuditPageState();
}

class _AdminAuditPageState extends State<AdminAuditPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/audit");

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/audit"));
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder renders the error and offers a retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Audit trail unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(onPressed: refresh, child: const Text("Try again")),
          );
        }
        final entries = rows(snapshot.data ?? {}, "entries");
        return RefreshIndicator(
          onRefresh: refresh,
          child: entries.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(28),
                  children: const [
                    SizedBox(height: 60),
                    Icon(Icons.history_rounded, size: 42, color: muted),
                    SizedBox(height: 12),
                    Text("No audit entries yet.", textAlign: TextAlign.center),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final at = DateTime.tryParse(entry["at"] as String? ?? "");
                    return ListTile(
                      title: Text(entry["action"] as String? ?? ""),
                      subtitle: Text(
                        "${entry["summary"] ?? ""}${at == null ? "" : " · ${DateFormat("dd MMM · hh:mm a").format(at.toLocal())}"}",
                      ),
                      trailing: Text(entry["device"] as String? ?? "", style: const TextStyle(color: muted, fontSize: 11)),
                    );
                  },
                ),
        );
      },
    );
  }
}

class AdminSettingsPage extends StatefulWidget {
  const AdminSettingsPage({super.key});

  @override
  State<AdminSettingsPage> createState() => _AdminSettingsPageState();
}

class _AdminSettingsPageState extends State<AdminSettingsPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/settings");
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();
  final _whatsapp = TextEditingController();
  final _rate = TextEditingController();
  final _limit = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  String? _error;
  String? _message;

  @override
  void dispose() {
    for (final controller in [_name, _phone, _address, _hours, _whatsapp, _rate, _limit]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Fills the fields once. Reassigning text on every build would reset what
  /// the owner has typed (the rate in particular).
  void _fill(Map<String, dynamic> data) {
    if (_loaded) return;
    _loaded = true;
    _name.text = data["name"] as String? ?? "";
    _phone.text = data["phone"] as String? ?? "";
    _address.text = data["address"] as String? ?? "";
    _hours.text = data["hours"] as String? ?? "";
    _whatsapp.text = data["whatsappNumber"] as String? ?? "";
    final bps = (data["discountRateBps"] as num?)?.toInt() ?? 0;
    _rate.text = (bps / 100).toStringAsFixed(bps % 100 == 0 ? 0 : 1);
    final limit = (data["creditLimitPaise"] as num?)?.toInt() ?? 0;
    _limit.text = (limit / 100).toStringAsFixed(limit % 100 == 0 ? 0 : 2);
  }

  static String _percentLabel(int bps) => "${(bps / 100).toStringAsFixed(bps % 100 == 0 ? 0 : 1)}%";

  Future<void> _reload() async {
    _loaded = false;
    setState(() {
      _data = apiClient.get("/admin/settings");
      _error = null;
    });
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder shows the error and the retry control.
    }
  }

  Future<void> _save(Map<String, dynamic> data) async {
    final percent = double.tryParse(_rate.text.trim());
    final limit = double.tryParse(_limit.text.trim());
    if (percent == null || percent < 0 || percent > 100) {
      setState(() => _error = "Enter a settlement discount between 0 and 100%.");
      return;
    }
    if (limit == null || limit < 0) {
      setState(() => _error = "Enter a credit limit of ₹0 or more.");
      return;
    }
    if (_name.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _address.text.trim().isEmpty ||
        _hours.text.trim().isEmpty ||
        _whatsapp.text.trim().isEmpty) {
      setState(() => _error = "Name, phone, address, hours and WhatsApp are all required.");
      return;
    }

    // The discount and credit limit apply to every customer, so a correction
    // to either one is confirmed with the old and new values before saving.
    final nextRate = (percent * 100).round();
    final nextLimit = (limit * 100).round();
    final currentRate = (data["discountRateBps"] as num?)?.toInt() ?? 0;
    final currentLimit = (data["creditLimitPaise"] as num?)?.toInt() ?? 0;
    if (nextRate != currentRate || nextLimit != currentLimit) {
      final changes = <String>[
        if (nextRate != currentRate) "Settlement discount: ${_percentLabel(currentRate)} → ${_percentLabel(nextRate)}",
        if (nextLimit != currentLimit) "Credit limit: ${formatPaise(currentLimit)} → ${formatPaise(nextLimit)}",
      ];
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Change shop-wide terms?"),
          content: Text("${changes.join("\n")}\n\nEvery customer's next settlement and credit check uses these values."),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Keep current")),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Save changes")),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _message = null;
    });
    try {
      final response = await apiClient.patch("/admin/settings", {
        ...data,
        "name": _name.text.trim(),
        "phone": _phone.text.trim(),
        "address": _address.text.trim(),
        "hours": _hours.text.trim(),
        "whatsappNumber": _whatsapp.text.trim(),
        "discountRateBps": (percent * 100).round(),
        "creditLimitPaise": (limit * 100).round(),
      });
      final next = (response["settings"] as Map?)?.cast<String, dynamic>() ?? data;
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _AdminEmpty(
            icon: Icons.cloud_off_rounded,
            title: "Settings unavailable",
            body: apiErrorMessage(snapshot.error!),
            action: OutlinedButton(onPressed: _reload, child: const Text("Try again")),
          );
        }
        final data = snapshot.data ?? const <String, dynamic>{};
        _fill(data);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: "Shop name")),
            TextField(controller: _phone, decoration: const InputDecoration(labelText: "Phone")),
            TextField(controller: _address, decoration: const InputDecoration(labelText: "Address")),
            TextField(controller: _hours, decoration: const InputDecoration(labelText: "Hours")),
            TextField(controller: _whatsapp, decoration: const InputDecoration(labelText: "WhatsApp number")),
            TextField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: "Settlement discount (%)",
                helperText: "Applies only to a full settlement",
              ),
            ),
            TextField(
              controller: _limit,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: "Credit limit (₹)"),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
              ),
            ],
            if (_message != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: leaf.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Text(_message!, style: const TextStyle(color: leaf, fontWeight: FontWeight.w600, fontSize: 12.5)),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : () => _save(data),
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                  : const Text("Save settings"),
            ),
          ],
        );
      },
    );
  }
}


