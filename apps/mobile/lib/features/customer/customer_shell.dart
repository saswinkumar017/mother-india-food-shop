import "package:flutter/material.dart";

import "card_page.dart";
import "home_page.dart";
import "menu_page.dart";
import "offers_page.dart";
import "orders_page.dart";
import "preorder_page.dart";
import "profile_page.dart";
import "visit_page.dart";

/// Customer chrome. Admin tools are never in this bar; an administrator gets a
/// separate shell with its own navigation.
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key, this.onAdminView});

  final VoidCallback? onAdminView;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _index = 0;

  void _select(int index) => setState(() => _index = index);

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

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        onOpenMenu: () => _select(1),
        onOpenCard: () => _select(2),
        onOpenOrders: () => _select(3),
        onOpenBasket: _openBasket,
        onOpenVisit: _openVisit,
        onOpenOffers: _openOffers,
        active: _index == 0,
      ),
      MenuPage(onOpenBasket: _openBasket),
      CardPage(active: _index == 2),
      OrdersPage(onOpenMenu: () => _select(1), active: _index == 3),
      ProfilePage(
        onOpenCard: () => _select(2),
        onOpenOrders: () => _select(3),
        onOpenOffers: _openOffers,
        onOpenVisit: _openVisit,
        onAdminView: widget.onAdminView,
      ),
    ];

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront_rounded), label: "Home"),
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: "Menu"),
            NavigationDestination(icon: Icon(Icons.credit_card_outlined), selectedIcon: Icon(Icons.credit_card_rounded), label: "Card"),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: "Orders"),
            NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: "Profile"),
          ],
        ),
      ),
    );
  }
}
