import "package:flutter/material.dart";

import "../../core/app_update.dart";
import "../../core/auth_service.dart";
import "../../core/campaign_scope.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/new_year_campaign.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";
import "../chat/admin_chat_inbox_page.dart";
import "admin_notifications_page.dart";
import "admin_pages.dart";
import "admin_usage_page.dart";

/// Administration has its own chrome: a campaign-coloured command bar and a navigation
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

  static const _labels = ["Dashboard", "Orders", "Catalogue", "Chat", "More"];
  static const _icons = [
    Icons.space_dashboard_outlined,
    Icons.receipt_long_outlined,
    Icons.inventory_2_outlined,
    Icons.forum_outlined,
    Icons.grid_view_rounded,
  ];
  static const _selectedIcons = [
    Icons.space_dashboard_rounded,
    Icons.receipt_long_rounded,
    Icons.inventory_2_rounded,
    Icons.forum_rounded,
    Icons.grid_view_rounded,
  ];

  Future<void> _openTool(String title, Widget page) async {
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final chrome = NewYearCampaign.active ? newYearAdminTheme() : adminChromeThemeFor(palette);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Theme(
          data: chrome,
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
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final chrome = NewYearCampaign.active ? newYearAdminTheme() : adminChromeThemeFor(palette);
    final chromeText = chrome.appBarTheme.foregroundColor ?? paper;
    final ownerInk = NewYearCampaign.active
        ? newYearGold
        : readableTextOn(palette.primary, preferred: palette.accent);
    final pages = [
      AdminDashboardPage(
        onOpenOrders: () => setState(() => _index = 1),
        onOpenProducts: () => setState(() => _index = 2),
        onOpenCustomers: () => _openTool("Customers", const AdminCustomersPage()),
        active: _index == 0,
        refreshToken: _refreshToken,
      ),
      AdminOrdersPage(active: _index == 1, refreshToken: _refreshToken),
      AdminProductsPage(active: _index == 2, refreshToken: _refreshToken),
      AdminChatInboxPage(active: _index == 3, embedded: true),
      _AdminMore(
        onCustomerView: widget.onCustomerView,
        onOpenTool: _openTool,
        onSignOut: _signOut,
      ),
    ];

    return Theme(
      // Admin wears a darker command bar built from the same campaign palette,
      // so its chrome never falls back to a fixed maroon while a festival runs.
      data: chrome,
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _index != 0) setState(() => _index = 0);
        },
        child: Scaffold(
          extendBody: true,
          appBar: ShopTopBar(
            title: _labels[_index],
            subtitle: "ADMIN CONSOLE",
            accentSubtitle: true,
            actions: [
              if (user != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: ownerInk.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: ownerInk.withValues(alpha: 0.38)),
                      ),
                      child: Text(
                        user.isDeveloper ? "DEVELOPER" : "OWNER",
                        style: TextStyle(
                          color: ownerInk,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: "Sign out",
                onPressed: _signOut,
                icon: Icon(Icons.logout_rounded, color: chromeText),
              ),
            ],
          ),
          body: IndexedStack(index: _index, children: pages),
          bottomNavigationBar: FloatingNavBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: [
              for (var i = 0; i < _labels.length; i++)
                FloatingNavDestination(
                  label: _labels[i],
                  icon: _icons[i],
                  selectedIcon: _selectedIcons[i],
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
      appBar: ShopTopBar(title: title, subtitle: "ADMIN CONSOLE", accentSubtitle: true),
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
    // Same authoritative palette as the customer shell, so switching views
    // never changes the campaign identity.
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final festival = NewYearCampaign.active;
    final heroText = festival ? newYearCream : readableTextOn(palette.primary, preferred: paper);
    final heroAccent = festival ? newYearGold : palette.accent;
    final heroInk = readableTextOn(heroAccent, preferred: festival ? newYearWineDeep : palette.primary);
    final heroColors = festival
        ? const [newYearWine, newYearWineDeep]
        : [palette.primary, Color.lerp(palette.primary, palette.accent, 0.35)!];
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 6, 20, floatingNavClearance(context)),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: heroColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: festival ? Border.all(color: newYearGold.withValues(alpha: 0.3)) : null,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: heroAccent,
                child: Text(
                  initialsOf(user?.name ?? "Admin"),
                  style: TextStyle(color: heroInk, fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.name ?? "Administrator", style: TextStyle(color: heroText, fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(user?.email ?? "", maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: heroText.withValues(alpha: 0.7), fontSize: 11.5)),
                    if (festival) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: newYearGold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: newYearGold.withValues(alpha: 0.32)),
                        ),
                        child: Text(
                          "FESTIVAL PREVIEW · NEW YEAR 2027",
                          style: TextStyle(
                            color: newYearGoldBright,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.verified_user_rounded, color: heroAccent, size: 22),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const _Label("Shop tools"),
        _ToolTile(icon: Icons.local_offer_outlined, title: "Offers", subtitle: "What the shop is promoting", onTap: () => onOpenTool("Offers", const AdminOffersPage())),
        _ToolTile(icon: Icons.people_outline_rounded, title: "Customers", subtitle: "Manage customer accounts", onTap: () => onOpenTool("Customers", const AdminCustomersPage())),
        if (user?.isDeveloper == true)
          _ToolTile(
            icon: Icons.cloud_queue_rounded,
            title: "Cloudflare usage",
            subtitle: "Today's API requests and free-plan limits",
            onTap: () => onOpenTool("Cloudflare usage", const AdminCloudflareUsagePage()),
          ),
        _ToolTile(
            icon: Icons.notifications_active_outlined,
            title: "Notifications",
            subtitle: "Send in-app alerts and phone pushes",
            onTap: () => onOpenTool("Notifications", const AdminNotificationsPage())),
        _ToolTile(icon: Icons.campaign_outlined, title: "Campaigns", subtitle: "Festival pages and publishing", onTap: () => onOpenTool("Campaigns", const AdminCampaignsPage())),
        _ToolTile(
            icon: Icons.tune_rounded,
            title: "Shop settings",
            subtitle: "Hours, phone, address and shop details",
            onTap: () => onOpenTool("Shop settings", const AdminSettingsPage())),
        const SizedBox(height: 22),
        const _Label("Storefront"),
        _ToolTile(icon: Icons.storefront_outlined, title: "Open customer view", subtitle: "Browse the shop as a customer", onTap: onCustomerView),
        _ToolTile(icon: Icons.logout_rounded, title: "Sign out", subtitle: "End this admin session", onTap: onSignOut, danger: true),
        const SizedBox(height: 26),
        const _AdminVersionFooter(),
      ],
    );
  }
}

class _AdminVersionFooter extends StatefulWidget {
  const _AdminVersionFooter();

  @override
  State<_AdminVersionFooter> createState() => _AdminVersionFooterState();
}

class _AdminVersionFooterState extends State<_AdminVersionFooter> {
  late final Future<AppVersionInfo> _version = AndroidAppUpdateInstaller().installedVersion();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppVersionInfo>(
      future: _version,
      builder: (context, snapshot) {
        final version = snapshot.data?.versionName;
        final roleLabel = authService.current.value?.isDeveloper == true ? "Developer" : "Admin";
        final label = version == null || version.isEmpty ? roleLabel : "$roleLabel $version";
        return Text(
          "Mother India Food Shop · $label",
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 11),
        );
      },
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
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.68),
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
        ),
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
    final scheme = Theme.of(context).colorScheme;
    final accent = danger ? brand : scheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: accent, size: 20),
          ),
          // Cards stay on the cream paper, so their title is always dark ink;
          // only the danger action carries the red semantic colour.
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: danger ? brand : ink)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 11.5, color: muted)),
          trailing: const Icon(Icons.chevron_right_rounded, color: muted),
        ),
      ),
    );
  }
}
