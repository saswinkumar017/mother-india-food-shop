import "dart:async";

import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/campaign_scope.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/new_year_campaign.dart";
import "../../core/notification_navigation.dart";
import "../../core/theme.dart";
import "campaign_popup.dart";
import "../chat/chat_page.dart";
import "home_page.dart";
import "menu_page.dart";
import "notifications_page.dart";
import "offers_page.dart";
import "orders_page.dart";
import "preorder_page.dart";
import "profile_page.dart";
import "visit_page.dart";

/// Customer chrome. Admin tools are never in this bar; an administrator gets a
/// separate shell with its own navigation.
class CustomerShell extends StatefulWidget {
  const CustomerShell({
    super.key,
    this.onAdminView,
    this.allowCampaignPopup = false,
    this.onCampaignPopupHandled,
  });

  final VoidCallback? onAdminView;

  /// True on a fresh app entry after the startup update check has settled.
  /// The shell consumes it once so the popup is never replayed on rebuids,
  /// resumes or returning from the admin view.
  final bool allowCampaignPopup;
  final VoidCallback? onCampaignPopupHandled;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> with WidgetsBindingObserver {
  static const int _chatDestination = 3;
  static const int _profileDestination = 4;

  int _index = 0;
  bool _campaignPopupScheduled = false;

  // The shell keeps four embedded pages; the nav still shows five destinations.
  int get _selectedDestination => _index == 3 ? _profileDestination : _index;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshShop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshShop());
  }

  /// Revalidates the public shop details (including the UPI ID) whenever the
  /// customer enters the shell or returns to the app, then lets open pages
  /// reload from the repository instead of keeping the copy cached at launch.
  Future<void> _refreshShop() async {
    await contentRepository.shop(refresh: true);
    if (!mounted) return;
    bumpPublicContentRevision();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeOfferCampaignPopup();
  }

  @override
  void didUpdateWidget(covariant CustomerShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeOfferCampaignPopup();
  }

  void _maybeOfferCampaignPopup() {
    if (!widget.allowCampaignPopup || _campaignPopupScheduled || !mounted) return;
    final scope = CampaignScope.maybeOf(context);
    if (scope == null || !scope.ready) return;
    _campaignPopupScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final campaign = scope.campaign;
      widget.onCampaignPopupHandled?.call();
      if (campaign == null || !campaign.hasOfferPopup) return;
      final eligibility = await claimCampaignPopupView(campaign.id);
      if (!eligibility.show || !mounted) return;
      final result = await showDialog<CampaignPopupResult>(
        context: context,
        useSafeArea: true,
        builder: (_) => CampaignPopupDialog(
          campaign: campaign,
          showDontShowAgain: eligibility.showDontShowAgain,
          hasAction: _campaignActionFor(campaign.hero.ctaHref) != null,
        ),
      );
      if (!mounted) return;
      if (result == CampaignPopupResult.dontShowAgain) {
        await dismissCampaignPopupForever(campaign.id);
      } else if (result == CampaignPopupResult.open) {
        _campaignActionFor(campaign.hero.ctaHref)?.call();
      }
    });
  }

  VoidCallback? _campaignActionFor(String href) => switch (href.trim()) {
        "/menu" => () => _select(1),
        "/offers" => () => unawaited(_openOffers()),
        "/visit" => () => unawaited(_openVisit()),
        _ => null,
      };

  void _select(int index) => setState(() => _index = index);

  void _onDestinationSelected(int destination) {
    if (destination == _chatDestination) {
      unawaited(_openChat());
      return;
    }
    _select(destination == _profileDestination ? 3 : destination);
  }

  /// Chat opens as a private full-screen route: no bottom nav, its own back
  /// button, and a controller that lives only while the conversation is open.
  Future<void> _openChat() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ChatPage()),
      );

  Future<void> _openBasket() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PreorderPage(
            onBrowse: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
              _select(1);
            },
          ),
        ),
      );

  Future<void> _openVisit() => Navigator.push(context, MaterialPageRoute(builder: (_) => const VisitPage()));

  Future<void> _openOffers() => Navigator.push(context, MaterialPageRoute(builder: (_) => const OffersPage()));

  Future<void> _openNotifications() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NotificationsPage(onOpenLink: (link) => openNotificationRoute(link)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        active: _index == 0,
        onOpenMenu: () => _select(1),
        onOpenOrders: () => _select(2),
        onOpenBasket: _openBasket,
        onOpenVisit: _openVisit,
        onOpenOffers: _openOffers,
        onOpenNotifications: _openNotifications,
      ),
      MenuPage(active: _index == 1, onOpenBasket: _openBasket),
      OrdersPage(onOpenMenu: () => _select(1), active: _index == 2),
      ProfilePage(
        onOpenOrders: () => _select(2),
        onOpenOffers: _openOffers,
        onOpenVisit: _openVisit,
        onAdminView: widget.onAdminView,
      ),
    ];

    // New Year Midnight paints every customer tab wine-dark, so all tabs want
    // light status icons; Home lets its hero run under the bar.
    final midnight = NewYearCampaign.active;
    final tabStyle = midnight
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: ShopColors.midnightPalette.page,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemStatusBarContrastEnforced: false,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: cream,
            systemStatusBarContrastEnforced: false,
          );
    final homeStyle = midnight
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemStatusBarContrastEnforced: false,
          )
        : SystemUiOverlayStyle.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Home's hero runs under the status bar, so its icons float over the
      // campaign art. The other tabs are flat surfaces: give the bar their
      // surface colour, otherwise the platform's contrast scrim paints a grey
      // band above the page.
      value: _index == 0 ? homeStyle : tabStyle,
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _index != 0) _select(0);
        },
        child: Scaffold(
          extendBody: true,
          body: IndexedStack(index: _index, children: pages),
          bottomNavigationBar: FloatingNavBar(
            selectedIndex: _selectedDestination,
            onDestinationSelected: _onDestinationSelected,
            destinations: const [
              FloatingNavDestination(label: "Home", icon: Icons.storefront_outlined, selectedIcon: Icons.storefront_rounded),
              FloatingNavDestination(label: "Menu", icon: Icons.grid_view_outlined, selectedIcon: Icons.grid_view_rounded),
              FloatingNavDestination(label: "Orders", icon: Icons.receipt_long_outlined, selectedIcon: Icons.receipt_long_rounded),
              FloatingNavDestination(label: "Chat", icon: Icons.forum_outlined, selectedIcon: Icons.forum_rounded),
              FloatingNavDestination(label: "Profile", icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
