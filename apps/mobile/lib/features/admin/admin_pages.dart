import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/auth_service.dart";
import "../../core/theme.dart";

List<Map<String, dynamic>> rows(Map<String, dynamic> data, String key) =>
    ((data[key] as List?) ?? const []).cast<Map<String, dynamic>>();

Future<void> confirmAction(BuildContext context, String title, Future<void> Function() action) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: const Text("This writes an audit row. Continue?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Continue")),
      ],
    ),
  );
  if (ok == true) await action();
}

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key, this.onOpenOrders, this.onOpenSettlement, this.onOpenProducts});

  final VoidCallback? onOpenOrders;
  final VoidCallback? onOpenSettlement;
  final VoidCallback? onOpenProducts;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/dashboard");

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
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: leaf.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(999)),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.circle, size: 6, color: paper),
                              SizedBox(width: 5),
                              Text("OPEN", style: TextStyle(color: paper, fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
                            ],
                          ),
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
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/orders");

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/orders"));
  }

  Future<void> move(String id, String status) async {
    await apiClient.post("/admin/orders/$id/status", {"status": status});
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text("Orders unavailable: ${snapshot.error}"));
        final orders = rows(snapshot.data ?? {}, "orders");
        if (orders.isEmpty) return const Center(child: Text("No preorders yet."));
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView.builder(
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final status = order["status"] as String? ?? "";
              final next = {"placed": "confirmed", "confirmed": "ready", "ready": "completed"}[status];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order["customerName"] as String? ?? "", style: const TextStyle(fontSize: 18)),
                      Text("${status.toUpperCase()} · ${formatPaise(order["totalPaise"] as int? ?? 0)}"),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (next != null) OutlinedButton(onPressed: () => move(order["id"] as String, next), child: Text("Mark $next")),
                          if (status == "placed" || status == "confirmed")
                            OutlinedButton(onPressed: () => move(order["id"] as String, "cancelled"), child: const Text("Cancel")),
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
  const AdminSettlementPage({super.key});

  @override
  State<AdminSettlementPage> createState() => _AdminSettlementPageState();
}

class _AdminSettlementPageState extends State<AdminSettlementPage> {
  late final Future<Map<String, dynamic>> _customers = apiClient.get("/admin/customers");
  String? _uid;
  String _mode = "full";
  String _method = "cash";
  final _paid = TextEditingController();
  bool _reauth = false;
  String? _message;
  Future<Map<String, dynamic>>? _previewFuture;

  void _refreshPreview() {
    if (_uid == null) { _previewFuture = null; return; }
    final paid = _mode == "partial" ? ((double.tryParse(_paid.text) ?? 0) * 100).round() : 0;
    _previewFuture = apiClient.get(
      "/admin/settlements/preview?userId=${Uri.encodeComponent(_uid!)}&mode=$_mode&paidPaise=$paid",
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _customers,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final customers = rows(snapshot.data ?? {}, "customers");
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(_uid),
              initialValue: _uid,
              decoration: const InputDecoration(labelText: "Customer"),
              items: [
                const DropdownMenuItem(value: null, child: Text("Choose a customer")),
                ...customers.map((customer) => DropdownMenuItem(
                      value: customer["uid"] as String,
                      child: Text("${customer["name"]} · ${formatPaise(customer["balancePaise"] as int? ?? 0)}"),
                    )),
              ],
              onChanged: (value) => setState(() { _uid = value; _refreshPreview(); }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(_mode),
              initialValue: _mode,
              decoration: const InputDecoration(labelText: "Mode"),
              items: const [
                DropdownMenuItem(value: "full", child: Text("Full (10% off)")),
                DropdownMenuItem(value: "partial", child: Text("Partial (no discount)")),
              ],
              onChanged: (value) => setState(() { _mode = value ?? "full"; _refreshPreview(); }),
            ),
            if (_mode == "partial")
              TextField(
                controller: _paid,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Amount received (₹)"),
                onChanged: (_) => setState(_refreshPreview),
              ),
            DropdownButtonFormField<String>(
              key: ValueKey(_method),
              initialValue: _method,
              decoration: const InputDecoration(labelText: "Method"),
              items: const [
                DropdownMenuItem(value: "cash", child: Text("Cash")),
                DropdownMenuItem(value: "upi", child: Text("UPI")),
              ],
              onChanged: (value) => setState(() => _method = value ?? "cash"),
            ),
            CheckboxListTile(
              value: _reauth,
              onChanged: (value) => setState(() => _reauth = value ?? false),
              title: const Text("Re-authenticated with the customer present"),
            ),
            FutureBuilder<Map<String, dynamic>>(
              future: _previewFuture,
              builder: (context, previewSnapshot) {
                final data = previewSnapshot.data;
                final preview = (data?["preview"] as Map?) ?? const {};
                final balance = data?["balancePaise"] as int? ?? 0;
                final discount = preview["discountPaise"] as int? ?? 0;
                final collect = preview["paidPaise"] as int? ?? 0;
                final after = preview["balanceAfterPaise"] as int? ?? balance;
                return Card(
                  color: maroon,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("SERVER MATH", style: TextStyle(color: marigold, fontSize: 11)),
                        if (previewSnapshot.connectionState == ConnectionState.waiting)
                          const LinearProgressIndicator(color: marigold),
                        Text(formatPaise(balance), style: const TextStyle(color: cream, fontSize: 30)),
                        Text("Discount ${formatPaise(discount)}", style: const TextStyle(color: cream)),
                        Text("Collect ${formatPaise(collect)}", style: const TextStyle(color: marigold, fontSize: 18)),
                        Text("Balance after ${formatPaise(after)}", style: const TextStyle(color: cream)),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _uid == null ? null : () async {
                if (!_reauth) { setState(() => _message = "Confirm re-authentication first."); return; }
                final body = <String, dynamic>{
                  "userId": _uid,
                  "mode": _mode,
                  "method": _method,
                  "note": "settled from Android",
                };
                if (_mode == "partial") body["paidPaise"] = (double.tryParse(_paid.text) ?? 0) * 100;
                final key = DateTime.now().microsecondsSinceEpoch.toString();
                try {
                  await apiClient.post("/settlements", body, idempotencyKey: key);
                  setState(() => _message = "Settlement recorded.");
                } catch (error) {
                  setState(() => _message = "$error");
                }
              },
              child: const Text("Confirm settlement"),
            ),
            if (_message != null) Text(_message!, style: const TextStyle(color: leaf)),
          ],
        );
      },
    );
  }
}

class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key});

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/products");
  final _name = TextEditingController();
  final _price = TextEditingController();

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/products"));
  }

  Future<void> create() async {
    await apiClient.post("/admin/products", {
      "id": "p-${DateTime.now().microsecondsSinceEpoch}",
      "slug": _name.text.toLowerCase().replaceAll(" ", "-"),
      "name": _name.text,
      "nameTa": "",
      "description": "",
      "descriptionTa": "",
      "categoryId": "sweets",
      "pricePaise": ((double.tryParse(_price.text) ?? 0) * 100).round(),
      "regularPricePaise": null,
      "imageUrl": "/images/mysore-pak.jpg",
      "isAvailable": true,
      "sortOrder": 99,
      "tags": const [],
      "isFeatured": false,
    });
    _name.clear();
    _price.clear();
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<Map<String, dynamic>>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final products = rows(snapshot.data ?? {}, "products");
          return ListView.builder(
            itemCount: products.length + 1,
            itemBuilder: (context, index) {
              if (index == products.length) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(controller: _name, decoration: const InputDecoration(labelText: "Product name")),
                      TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Price (₹)")),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: create, child: const Text("Add product")),
                    ],
                  ),
                );
              }
              final product = products[index];
              return ListTile(
                title: Text(product["name"] as String? ?? ""),
                subtitle: Text(product["isAvailable"] == true ? "Available" : "Sold out"),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(formatPaise(product["pricePaise"] as int? ?? 0), style: const TextStyle(color: brand)),
                    IconButton(
                      tooltip: "Delete product",
                      icon: const Icon(Icons.delete_outline_rounded, size: 19),
                      onPressed: () => confirmAction(context, "Delete this product?", () async {
                        await apiClient.delete("/admin/products/${product["id"]}");
                        await refresh();
                      }),
                    ),
                  ],
                ),
                onTap: () => confirmAction(context, "Toggle availability", () async {
                  await apiClient.post("/admin/products/${product["id"]}/availability", {});
                  await refresh();
                }),
              );
            },
          );
        },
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
  final _title = TextEditingController();
  String _audience = "public";

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/offers"));
  }

  Future<void> create() async {
    await apiClient.post("/admin/offers", {
      "id": "o-${DateTime.now().microsecondsSinceEpoch}",
      "title": _title.text,
      "titleTa": "",
      "description": "Created on the counter",
      "audience": _audience,
      "kind": "percent",
      "percentBps": 1000,
      "flatOffPaise": null,
      "productIds": const [],
      "startsAt": "2020-01-01T00:00:00+05:30",
      "endsAt": "2099-12-31T23:59:59+05:30",
      "isActive": true,
      "bannerImageUrl": "/images/hero-festive-sweets.jpg",
      "sortOrder": 99,
    });
    _title.clear();
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final offers = rows(snapshot.data ?? {}, "offers");
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...offers.map((offer) => ListTile(
                  title: Text(offer["title"] as String? ?? ""),
                  subtitle: Text(offer["audience"] as String? ?? ""),
                  trailing: Text("${(offer["percentBps"] as int? ?? 0) / 100}%"),
                )),
            const Divider(),
            TextField(controller: _title, decoration: const InputDecoration(labelText: "Offer title")),
            DropdownButtonFormField<String>(
              key: ValueKey(_audience),
              initialValue: _audience,
              decoration: const InputDecoration(labelText: "Audience"),
              items: const [
                DropdownMenuItem(value: "public", child: Text("Everyone")),
                DropdownMenuItem(value: "regular", child: Text("Regulars only")),
              ],
              onChanged: (value) => setState(() => _audience = value ?? "public"),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: create, child: const Text("Add offer")),
          ],
        );
      },
    );
  }
}

class AdminCustomersPage extends StatefulWidget {
  const AdminCustomersPage({super.key});

  @override
  State<AdminCustomersPage> createState() => _AdminCustomersPageState();
}

class _AdminCustomersPageState extends State<AdminCustomersPage> {
  late Future<Map<String, dynamic>> _data = apiClient.get("/admin/customers");

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/customers"));
  }

  Future<void> setStatus(String uid, bool approve) async {
    await confirmAction(context, approve ? "Approve this regular?" : "Revoke regular status?", () async {
      await apiClient.post("/admin/customers/$uid/${approve ? "approve" : "revoke"}", {});
      await refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final customers = rows(snapshot.data ?? {}, "customers");
        return ListView.builder(
          itemCount: customers.length,
          itemBuilder: (context, index) {
            final customer = customers[index];
            final approved = customer["isActive"] == true;
            return ListTile(
              title: Text(customer["name"] as String? ?? ""),
              subtitle: Text("${customer["phone"]} · ${formatPaise(customer["balancePaise"] as int? ?? 0)}"),
              trailing: OutlinedButton(
                onPressed: () => setStatus(customer["uid"] as String, !approved),
                child: Text(approved ? "Revoke" : "Approve"),
              ),
            );
          },
        );
      },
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

  Future<void> refresh() async {
    setState(() => _data = apiClient.get("/admin/campaigns"));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final campaigns = rows(snapshot.data ?? {}, "campaigns");
        return ListView.builder(
          itemCount: campaigns.length,
          itemBuilder: (context, index) {
            final campaign = campaigns[index];
            final published = campaign["status"] == "published";
            final action = published ? "unpublish" : "publish";
            return ListTile(
              title: Text(campaign["name"] as String? ?? ""),
              subtitle: Text("${campaign["status"]} · version ${campaign["version"]}"),
              trailing: FilledButton(
                onPressed: () async {
                  await confirmAction(context, "${action.toUpperCase()} this campaign?", () async {
                    await apiClient.post("/admin/campaigns/${campaign["id"]}/$action", {});
                    await refresh();
                  });
                },
                child: Text(published ? "Unpublish" : "Publish"),
              ),
            );
          },
        );
      },
    );
  }
}

class AdminAuditPage extends StatefulWidget {
  const AdminAuditPage({super.key});

  @override
  State<AdminAuditPage> createState() => _AdminAuditPageState();
}

class _AdminAuditPageState extends State<AdminAuditPage> {
  late final Future<Map<String, dynamic>> _data = apiClient.get("/admin/audit");

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final entries = rows(snapshot.data ?? {}, "entries");
        if (entries.isEmpty) return const Center(child: Text("No audit entries yet."));
        return ListView.builder(
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            return ListTile(
              title: Text(entry["action"] as String? ?? ""),
              subtitle: Text("${entry["summary"]} · ${entry["device"]}"),
            );
          },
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
  late final Future<Map<String, dynamic>> _data = apiClient.get("/admin/settings");
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();
  final _whatsapp = TextEditingController();
  final _rate = TextEditingController();
  String? _message;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final data = snapshot.data ?? {};
        _name.text = data["name"] as String? ?? "";
        _phone.text = data["phone"] as String? ?? "";
        _address.text = data["address"] as String? ?? "";
        _hours.text = data["hours"] as String? ?? "";
        _whatsapp.text = data["whatsappNumber"] as String? ?? "";
        _rate.text = "${data["discountRateBps"] ?? 1000}";
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: "Shop name")),
            TextField(controller: _phone, decoration: const InputDecoration(labelText: "Phone")),
            TextField(controller: _address, decoration: const InputDecoration(labelText: "Address")),
            TextField(controller: _hours, decoration: const InputDecoration(labelText: "Hours")),
            TextField(controller: _whatsapp, decoration: const InputDecoration(labelText: "WhatsApp number")),
            TextField(controller: _rate, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Discount rate (bps)")),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                try {
                  await apiClient.patch("/admin/settings/shop", {
                    ...data,
                    "name": _name.text,
                    "phone": _phone.text,
                    "address": _address.text,
                    "hours": _hours.text,
                    "whatsappNumber": _whatsapp.text,
                    "discountRateBps": int.tryParse(_rate.text) ?? 1000,
                  });
                  setState(() => _message = "Settings saved.");
                } catch (error) {
                  setState(() => _message = "$error");
                }
              },
              child: const Text("Save settings"),
            ),
            if (_message != null) Text(_message!),
          ],
        );
      },
    );
  }
}


