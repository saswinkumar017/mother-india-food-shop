import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/cart.dart";
import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/preferences.dart";
import "../../core/theme.dart";

class MenuPage extends ConsumerStatefulWidget {
  const MenuPage({super.key, required this.onOpenBasket});

  final VoidCallback onOpenBasket;

  @override
  ConsumerState<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends ConsumerState<MenuPage> {
  final _search = TextEditingController();
  String _category = "all";
  String _query = "";
  late Future<List<Object>> _data = _load();

  Future<List<Object>> _load({bool refresh = false}) async {
    final menu = await contentRepository.menu(refresh: refresh);
    final prices = await contentRepository.prices(refresh: refresh);
    return [menu, prices];
  }

  Future<void> _refresh() async {
    setState(() => _data = _load(refresh: true));
    await _data;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = ref.watch(cartProvider).fold<int>(0, (sum, line) => sum + line.qty);
    return Scaffold(
      appBar: AppBar(
        title: const Text("The counter"),
        actions: [
          IconButton(
            onPressed: widget.onOpenBasket,
            tooltip: "Basket",
            icon: Badge(
              isLabelVisible: cartCount > 0,
              backgroundColor: brand,
              label: Text("$cartCount"),
              child: const Icon(Icons.shopping_basket_outlined),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: cartCount == 0
          ? null
          : FloatingActionButton.extended(
              onPressed: widget.onOpenBasket,
              backgroundColor: maroon,
              foregroundColor: paper,
              icon: const Icon(Icons.shopping_basket_rounded),
              label: Text("$cartCount · Basket"),
            ),
      body: FutureBuilder<List<Object>>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: brand));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off_rounded, size: 40, color: muted),
                    const SizedBox(height: 12),
                    const Text("The counter is out of reach right now.", style: TextStyle(color: muted)),
                    const SizedBox(height: 16),
                    OutlinedButton(onPressed: _refresh, child: const Text("Try again")),
                  ],
                ),
              ),
            );
          }
          final menu = snapshot.data![0] as MenuContent;
          final prices = snapshot.data![1] as Map<String, int>;
          final visible = menu.products.where((product) {
            final matchesCategory = _category == "all" || product.categoryId == _category;
            final haystack = "${product.name} ${product.nameTa} ${product.tags.join(" ")}".toLowerCase();
            final matchesQuery = _query.isEmpty || haystack.contains(_query.toLowerCase());
            return matchesCategory && matchesQuery;
          }).toList();

          return RefreshIndicator(
            color: brand,
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: ValueListenableBuilder<bool>(
                      valueListenable: tamilEnabled,
                      builder: (context, tamil, _) => Text(
                        tamil ? "இனிப்பு, ஹல்வா, முறுக்கு, பேக்கரி" : "Sweets, halwa, savouries and hot bakery",
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: "Search the counter",
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = "");
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _CategoryChip(label: "All", selected: _category == "all", onTap: () => setState(() => _category = "all")),
                        for (final category in menu.categories)
                          _CategoryChip(
                            label: category.name,
                            selected: _category == category.id,
                            onTap: () => setState(() => _category = category.id),
                          ),
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text("Nothing matches that search.", style: TextStyle(color: muted))),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.70,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final product = visible[index];
                          return _ProductCard(
                            product: product,
                            price: prices[product.id] ?? product.pricePaise,
                            onTap: () => _openProduct(product, prices[product.id] ?? product.pricePaise),
                          );
                        },
                        childCount: visible.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openProduct(Product product, int price) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _ProductSheet(product: product, price: price),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("${product.name} added to the basket")));
    }
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        labelStyle: TextStyle(color: selected ? paper : ink, fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.price, required this.onTap});

  final Product product;
  final int price;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: tamilEnabled,
      builder: (context, tamil, _) => GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Hero(
                tag: "product-${product.id}",
                child: CounterImage(path: product.imageUrl, radius: 18),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              product.label(tamil),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatPaise(price),
                    style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(color: maroon, shape: BoxShape.circle),
                  child: const Icon(Icons.add_rounded, color: paper, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductSheet extends ConsumerStatefulWidget {
  const _ProductSheet({required this.product, required this.price});

  final Product product;
  final int price;

  @override
  ConsumerState<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends ConsumerState<_ProductSheet> {
  int _qty = 1;

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Hero(
                  tag: "product-${product.id}",
                  child: SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: CounterImage(path: product.imageUrl, radius: 0, scrim: false),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: paper,
                    shape: const CircleBorder(),
                    child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.label(true), style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(product.name, style: const TextStyle(color: muted, fontSize: 13)),
                  const SizedBox(height: 12),
                  Text(product.description, style: const TextStyle(color: muted, fontSize: 13.5, height: 1.5)),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text(formatPaise(widget.price), style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: brand)),
                      const Spacer(),
                      _Stepper(
                        qty: _qty,
                        onChanged: (value) => setState(() => _qty = value.clamp(1, 20)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () {
                      ref.read(cartProvider.notifier).update((state) {
                        CartLine? existing;
                        for (final line in state) {
                          if (line.productId == product.id) {
                            existing = line;
                            break;
                          }
                        }
                        if (existing == null) {
                          return [
                            ...state,
                            CartLine(
                              productId: product.id,
                              name: product.name,
                              pricePaise: widget.price,
                              imageUrl: product.imageUrl,
                              qty: _qty,
                            ),
                          ];
                        }
                        return state
                            .map((line) => line.productId == product.id ? line.copyWith(qty: line.qty + _qty) : line)
                            .toList();
                      });
                      Navigator.pop(context, true);
                    },
                    child: Text("Add $_qty · ${formatPaise(widget.price * _qty)}"),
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

class _Stepper extends StatelessWidget {
  const _Stepper({required this.qty, required this.onChanged});

  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(999),
        color: paper,
      ),
      child: Row(
        children: [
          IconButton(onPressed: () => onChanged(qty - 1), icon: const Icon(Icons.remove_rounded), iconSize: 18),
          Text("$qty", style: const TextStyle(fontWeight: FontWeight.w700)),
          IconButton(onPressed: () => onChanged(qty + 1), icon: const Icon(Icons.add_rounded), iconSize: 18),
        ],
      ),
    );
  }
}
