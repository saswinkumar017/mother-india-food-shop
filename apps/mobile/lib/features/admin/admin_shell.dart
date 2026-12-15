import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/theme.dart";
import "admin_pages.dart";

/// Administration has its own chrome: a maroon command bar and a navigation
/// bar that only contains shop-operations destinations. Customer browsing is a
/// separate shell, reachable from the "More" tab.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.onCustomerView});

  final VoidCallback onCustomerView;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  /// Bumped when a pushed tool closes, so lists that stayed mounted behind it
  /// reload instead of showing pre-edit data.
  int _refreshToken = 0;

  static const _labels = ["Dashboard", "Orders", "Settlement", "Catalogue", "More"];
  static const _icons = [
    Icons.space_dashboard_outlined,
    Icons.receipt_long_outlined,
    Icons.payments_outlined,
    Icons.inventory_2_outlined,
    Icons.grid_view_rounded,
  ];
  static const _selectedIcons = [
    Icons.space_dashboard_rounded,
    Icons.receipt_long_rounded,
    Icons.payments_rounded,
    Icons.inventory_2_rounded,
    Icons.grid_view_rounded,
  ];

  Future<void> _openTool(String title, Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Theme(
          data: adminTheme,
          child: _ToolScaffold(title: title, child: page),
        ),
      ),
    );
    if (mounted) setState(() => _refreshToken++);
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Sign out of admin?"),
        content: const Text("The customer app stays available after you sign back in."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Stay")),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Sign out")),
        ],
      ),
    );
    if (ok == true) await authService.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = authService.current.value;
    final pages = [
      AdminDashboardPage(
        onOpenOrders: () => setState(() => _index = 1),
        onOpenSettlement: () => setState(() => _index = 2),
        onOpenProducts: () => setState(() => _index = 3),
        onOpenCustomers: () => _openTool("Customers", const AdminCustomersPage()),
        active: _index == 0,
        refreshToken: _refreshToken,
      ),
      AdminOrdersPage(active: _index == 1, refreshToken: _refreshToken),
      AdminSettlementPage(active: _index == 2, refreshToken: _refreshToken),
      AdminProductsPage(active: _index == 3, refreshToken: _refreshToken),
      _AdminMore(
        onCustomerView: widget.onCustomerView,
        onOpenTool: _openTool,
        onSignOut: _signOut,
      ),
    ];

    return Theme(
      data: adminTheme,
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _index != 0) setState(() => _index = 0);
        },
        child: Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(color: cream, shape: BoxShape.circle),
                  child: Image.asset("assets/logo.png", fit: BoxFit.contain),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_labels[_index], style: const TextStyle(fontSize: 18, color: paper)),
                    const Text(
                      "ADMIN CONSOLE",
                      style: TextStyle(fontSize: 8.5, color: marigold, fontWeight: FontWeight.w700, letterSpacing: 2),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              if (user != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: marigold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: marigold.withValues(alpha: 0.35)),
                      ),
                      child: const Text(
                        "OWNER",
                        style: TextStyle(color: marigold, fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 1.1),
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: "Sign out",
                onPressed: _signOut,
                icon: const Icon(Icons.logout_rounded, color: cream),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: IndexedStack(index: _index, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: [
              for (var i = 0; i < _labels.length; i++)
                NavigationDestination(
                  icon: Icon(_icons[i]),
                  selectedIcon: Icon(_selectedIcons[i]),
                  label: _labels[i],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolScaffold extends StatelessWidget {
  const _ToolScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: child,
    );
  }
}

class _AdminMore extends StatelessWidget {
  const _AdminMore({required this.onCustomerView, required this.onOpenTool, required this.onSignOut});

  final VoidCallback onCustomerView;
  final void Function(String title, Widget page) onOpenTool;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final user = authService.current.value;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [maroon, Color(0xFF7A101C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: marigold,
                child: Text(
                  initialsOf(user?.name ?? "Admin"),
                  style: const TextStyle(color: maroon, fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.name ?? "Administrator", style: const TextStyle(color: cream, fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(user?.email ?? "", maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 11.5)),
                  ],
                ),
              ),
              const Icon(Icons.verified_user_rounded, color: marigold, size: 22),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const _Label("Shop tools"),
        _ToolTile(icon: Icons.local_offer_outlined, title: "Offers", subtitle: "Public and regulars-only offers", onTap: () => onOpenTool("Offers", const AdminOffersPage())),
        _ToolTile(icon: Icons.people_outline_rounded, title: "Customers", subtitle: "Approve regulars, review balances", onTap: () => onOpenTool("Customers", const AdminCustomersPage())),
        _ToolTile(icon: Icons.campaign_outlined, title: "Campaigns", subtitle: "Festival pages and publishing", onTap: () => onOpenTool("Campaigns", const AdminCampaignsPage())),
        _ToolTile(icon: Icons.history_rounded, title: "Audit trail", subtitle: "Every administrative write", onTap: () => onOpenTool("Audit trail", const AdminAuditPage())),
        _ToolTile(icon: Icons.tune_rounded, title: "Shop settings", subtitle: "Hours, phone, address, discount", onTap: () => onOpenTool("Shop settings", const AdminSettingsPage())),
        const SizedBox(height: 22),
        const _Label("Storefront"),
        _ToolTile(icon: Icons.storefront_outlined, title: "Open customer view", subtitle: "Browse the shop as a customer", onTap: onCustomerView),
        _ToolTile(icon: Icons.logout_rounded, title: "Sign out", subtitle: "End this admin session", onTap: onSignOut, danger: true),
        const SizedBox(height: 26),
        const Text(
          "Mother India Food Shop · Admin 0.1.0",
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 11),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.4),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.icon, required this.title, required this.subtitle, required this.onTap, this.danger = false});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final accent = danger ? brand : maroon;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: accent, size: 20),
        ),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: danger ? brand : ink)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11.5)),
        trailing: const Icon(Icons.chevron_right_rounded, color: muted),
      ),
    );
  }
}
