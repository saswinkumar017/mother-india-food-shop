import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/cart.dart";
import "../../core/contact.dart";
import "../../core/contact_actions.dart";
import "../../core/content_repository.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/preferences.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

class MenuPage extends ConsumerStatefulWidget {
  const MenuPage({super.key, required this.onOpenBasket, this.active = true});

  final VoidCallback onOpenBasket;

  /// The tab bar keeps every page mounted, so availability and price changes
  /// from the admin sheet or another device must be fetched on activation.
  final bool active;

  @override
  ConsumerState<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends ConsumerState<MenuPage> {
  final _search = TextEditingController();
  String _category = "all";
  String _query = "";
  Future<List<Object>>? _data;
  bool _started = false;
  String? _addedNotice;
  Timer? _addedNoticeTimer;

  @override
  void initState() {
    super.initState();
    publicContentRevision.addListener(_onPublicContentChanged);
    if (widget.active) _start();
  }

  /// The tab bar keeps Menu mounted even while hidden. Waiting until the first
  /// activation avoids fetching the catalogue and prices twice at startup.
  void _start() {
    if (_started) return;
    _started = true;
    _data = _load();
    // Show the cached counter immediately, then replace it with the live menu.
    // Without this, an availability change made in the admin console stays
    // invisible to the customer until a manual pull-to-refresh.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) unawaited(_revalidate());
    });
  }

  @override
  void didUpdateWidget(covariant MenuPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      if (!_started) {
        _start();
      } else {
        unawaited(_revalidate());
      }
    }
  }

  void _onPublicContentChanged() {
    if (!mounted || !widget.active || !_started) return;
    unawaited(_reloadFromRepository());
  }

  Future<void> _reloadFromRepository() async {
    try {
      final fresh = await _load();
      if (!mounted) return;
      setState(() {
        _data = Future.value(fresh);
      });
    } catch (_) {
      // Keep the counter on screen; pull-to-refresh can retry.
    }
  }

  Future<void> _revalidate() async {
    try {
      final fresh = await _load(refresh: true);
      if (!mounted) return;
      setState(() {
        _data = Future.value(fresh);
      });
    } catch (_) {
      // Keep the cached menu; pull-to-refresh can retry.
    }
  }

  Future<List<Object>> _load({bool refresh = false}) async {
    // Menu and prices travel together so the counter renders in one round-trip
    // instead of waiting for the catalogue before asking for prices.
    return Future.wait<Object>([
      contentRepository.menu(refresh: refresh),
      contentRepository.prices(refresh: refresh),
    ]);
  }

  Future<void> _refresh() async {
    final future = _load(refresh: true);
    setState(() {
      _data = future;
    });
    await future;
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentChanged);
    _addedNoticeTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cartCount =
        ref.watch(cartProvider).fold<int>(0, (sum, line) => sum + line.qty);
    return Scaffold(
      appBar: ShopTopBar(
        title: "The counter",
        subtitle: "MOTHER INDIA",
        actions: [
          IconButton(
            onPressed: widget.onOpenBasket,
            tooltip: "Basket",
            icon: Badge(
              isLabelVisible: cartCount > 0,
              backgroundColor: surfaceAccent(context),
              textColor: readableTextOn(surfaceAccent(context)),
              label: Text("$cartCount"),
              child: const Icon(Icons.shopping_basket_outlined),
            ),
          ),
        ],
      ),
      floatingActionButton: cartCount == 0
          ? null
          : Padding(
              // The outer shell extends its body under the floating nav pill,
              // so lift the basket button by the inset reserved for it.
              padding:
                  EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
              child: FloatingActionButton.extended(
                onPressed: widget.onOpenBasket,
                backgroundColor: surfaceAccent(context),
                foregroundColor: readableTextOn(surfaceAccent(context)),
                icon: const Icon(Icons.shopping_basket_rounded),
                label: Text("$cartCount · Basket"),
              ),
            ),
      body: Column(
        children: [
          if (_addedNotice != null)
            _AddedNotice(
              name: _addedNotice!,
              onOpenBasket: widget.onOpenBasket,
              onDismiss: () {
                _addedNoticeTimer?.cancel();
                setState(() => _addedNotice = null);
              },
            ),
          Expanded(
            child: _data == null
                ? const SizedBox.shrink()
                : FutureBuilder<List<Object>>(
                    future: _data,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return Center(
                            child: CircularProgressIndicator(
                                color: surfaceAccent(context)));
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.wifi_off_rounded,
                                    size: 40, color: surfaceMuted(context)),
                                const SizedBox(height: 12),
                                Text("The counter is out of reach right now.",
                                    style: TextStyle(
                                        color: surfaceMuted(context))),
                                const SizedBox(height: 16),
                                OutlinedButton(
                                    onPressed: _refresh,
                                    style: surfaceOutlinedButtonStyle(context),
                                    child: const Text("Try again")),
                              ],
                            ),
                          ),
                        );
                      }
                      final menu = snapshot.data![0] as MenuContent;
                      final prices = snapshot.data![1] as Map<String, int>;
                      final visible = menu.products.where((product) {
                        final matchesCategory = _category == "all" ||
                            product.categoryId == _category;
                        final haystack =
                            "${product.name} ${product.nameTa} ${product.tags.join(" ")}"
                                .toLowerCase();
                        final matchesQuery = _query.isEmpty ||
                            haystack.contains(_query.toLowerCase());
                        return matchesCategory && matchesQuery;
                      }).toList();

                      return RefreshIndicator(
                        color: surfaceAccent(context),
                        onRefresh: _refresh,
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            SliverToBoxAdapter(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 0),
                                child: ValueListenableBuilder<bool>(
                                  valueListenable: tamilEnabled,
                                  builder: (context, tamil, _) => Text(
                                    tamil
                                        ? "இனிப்பு, ஹல்வா, முறுக்கு, பேக்கரி"
                                        : "Sweets, halwa, savouries and hot bakery",
                                    style: TextStyle(
                                        color: surfaceMuted(context),
                                        fontSize: 13),
                                  ),
                                ),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 16, 20, 8),
                                child: TextField(
                                  controller: _search,
                                  onChanged: (value) =>
                                      setState(() => _query = value),
                                  textInputAction: TextInputAction.search,
                                  decoration: InputDecoration(
                                    hintText: "Search the counter",
                                    prefixIcon:
                                        const Icon(Icons.search_rounded),
                                    suffixIcon: _query.isEmpty
                                        ? null
                                        : IconButton(
                                            onPressed: () {
                                              _search.clear();
                                              setState(() => _query = "");
                                            },
                                            icon:
                                                const Icon(Icons.close_rounded),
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
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20),
                                  children: [
                                    _CategoryChip(
                                        label: "All",
                                        selected: _category == "all",
                                        onTap: () =>
                                            setState(() => _category = "all")),
                                    for (final category in menu.categories)
                                      _CategoryChip(
                                        label: category.name,
                                        selected: _category == category.id,
                                        onTap: () => setState(
                                            () => _category = category.id),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (visible.isEmpty)
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: Center(
                                    child: Text("Nothing matches that search.",
                                        style: TextStyle(
                                            color: surfaceMuted(context)))),
                              )
                            else
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                    20, 8, 20, floatingNavClearance(context)),
                                sliver: SliverGrid(
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 14,
                                    crossAxisSpacing: 14,
                                    childAspectRatio: 0.70,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final product = visible[index];
                                      final price = prices[product.id] ??
                                          product.pricePaise;
                                      return _ProductCard(
                                        product: product,
                                        price: price,
                                        onTap: product.isAvailable
                                            ? () => _openProduct(product, price)
                                            : null,
                                        onQuickAdd: product.isAvailable
                                            ? () => _quickAdd(product, price)
                                            : null,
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
          ),
        ],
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
      _showAddedToBasket(product.name);
    }
  }

  /// The small "+" on a product card adds one immediately instead of opening
  /// the detail sheet, matching what the control looks like.
  void _quickAdd(Product product, int price) {
    ref.read(cartProvider.notifier).update((state) {
      for (final line in state) {
        if (line.productId == product.id) {
          return state
              .map((item) => item.productId == product.id
                  ? item.copyWith(qty: item.qty + 1)
                  : item)
              .toList();
        }
      }
      return [
        ...state,
        CartLine(
            productId: product.id,
            name: product.name,
            pricePaise: price,
            imageUrl: product.imageUrl,
            qty: 1),
      ];
    });
    _showAddedToBasket(product.name);
  }

  void _showAddedToBasket(String name) {
    _addedNoticeTimer?.cancel();
    setState(() => _addedNotice = name);
    _addedNoticeTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      setState(() => _addedNotice = null);
    });
  }
}

/// Inline confirmation that pushes the grid down instead of layering a
/// snackbar over item cards and their names.
class _AddedNotice extends StatelessWidget {
  const _AddedNotice(
      {required this.name,
      required this.onOpenBasket,
      required this.onDismiss});

  final String name;
  final VoidCallback onOpenBasket;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final accent = surfaceAccent(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: accent, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenBasket,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Text(
                    "$name added to the basket",
                    style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        height: 1.3),
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: onOpenBasket,
              child: const Text("View basket"),
            ),
            IconButton(
              tooltip: "Dismiss",
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        labelStyle: TextStyle(
            fontFamily: Theme.of(context).textTheme.labelLarge?.fontFamily,
            color: selected ? Theme.of(context).colorScheme.onPrimary : c.ink,
            fontSize: 13,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(
      {required this.product,
      required this.price,
      required this.onTap,
      required this.onQuickAdd});

  final Product product;
  final int price;
  final VoidCallback? onTap;
  final VoidCallback? onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final available = product.isAvailable;
    return ValueListenableBuilder<bool>(
      valueListenable: tamilEnabled,
      builder: (context, tamil, _) {
        final label = product.label(tamil);
        return Semantics(
          button: available,
          label:
              "${product.label(tamilEnabled.value)}, ${formatPaise(price)}${available ? "" : ", ${product.availabilityLabel.toLowerCase()}"}",
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: c.midnight
                  ? const EdgeInsets.fromLTRB(8, 8, 8, 4)
                  : EdgeInsets.zero,
              decoration: c.midnight
                  ? BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.line),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Hero(
                          tag: "product-${product.id}",
                          child:
                              CounterImage(path: product.imageUrl, radius: 18),
                        ),
                        if (!available)
                          Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                  color: c.card,
                                  borderRadius: BorderRadius.circular(999)),
                              child: Text("SOLD OUT",
                                  style: TextStyle(
                                      color: c.brand,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: available
                            ? Theme.of(context).colorScheme.onSurface
                            : surfaceMuted(context, alpha: 0.6)),
                  ),
                  if (tamil && product.nameTa.isNotEmpty)
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: surfaceMuted(context), fontSize: 11.5),
                    ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatPaise(price),
                          style: TextStyle(
                              color: available
                                  ? surfaceAccent(context)
                                  : surfaceMuted(context, alpha: 0.6),
                              fontWeight: FontWeight.w700,
                              fontSize: 13),
                        ),
                      ),
                      if (available && onQuickAdd != null)
                        Semantics(
                          button: true,
                          label: "Add $label to the basket",
                          child: InkResponse(
                            onTap: onQuickAdd,
                            radius: 24,
                            // The visual circle stays compact, but the tap target
                            // meets the 48 dp Android minimum.
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                      color: surfaceAccent(context),
                                      shape: BoxShape.circle),
                                  child: Icon(Icons.add_rounded,
                                      color: readableTextOn(
                                          surfaceAccent(context)),
                                      size: 20),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
  late final Future<Shop> _shop = contentRepository.shop();

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final product = widget.product;
    final tamil = tamilEnabled.value;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(product.label(tamil),
                              style: Theme.of(context).textTheme.headlineSmall),
                          if (tamil && product.nameTa.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(product.name,
                                style: TextStyle(color: c.muted, fontSize: 13)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: "Close",
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Hero(
              tag: "product-${product.id}",
              child: SizedBox(
                height: 220,
                width: double.infinity,
                child: CounterImage(
                    path: product.imageUrl, radius: 0, scrim: false),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!product.isAvailable) ...[
                    const SizedBox(height: 8),
                    Text(product.availabilityNote,
                        style: TextStyle(
                            color: c.brand,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5)),
                  ],
                  const SizedBox(height: 12),
                  Text(product.description,
                      style: TextStyle(
                          color: c.muted, fontSize: 13.5, height: 1.5)),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text(formatPaise(widget.price),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                  color:
                                      Theme.of(context).colorScheme.primary)),
                      const Spacer(),
                      _Stepper(
                        qty: _qty,
                        onChanged: (value) =>
                            setState(() => _qty = value.clamp(1, 20)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: product.isAvailable
                        ? () {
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
                                  .map((line) => line.productId == product.id
                                      ? line.copyWith(qty: line.qty + _qty)
                                      : line)
                                  .toList();
                            });
                            Navigator.pop(context, true);
                          }
                        : null,
                    child: Text(product.isAvailable
                        ? "Add $_qty · ${formatPaise(widget.price * _qty)}"
                        : product.availabilityLabel),
                  ),
                  FutureBuilder<Shop>(
                    future: _shop,
                    builder: (context, snapshot) {
                      final number = snapshot.data?.whatsappNumber ?? "";
                      if (whatsappTargetDigits(number) == null) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: WhatsAppAction(
                          number: number,
                          message:
                              "Hi, I have a question about ${product.name}",
                          label: "Ask about this item on WhatsApp",
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                Theme.of(context).colorScheme.primary,
                            side: BorderSide(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.35)),
                          ),
                        ),
                      );
                    },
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
    final c = context.shop;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(999),
        color: c.card,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => onChanged(qty - 1),
            tooltip: "Decrease quantity",
            icon: const Icon(Icons.remove_rounded),
            iconSize: 18,
          ),
          Text("$qty", style: const TextStyle(fontWeight: FontWeight.w700)),
          IconButton(
            onPressed: () => onChanged(qty + 1),
            tooltip: "Increase quantity",
            icon: const Icon(Icons.add_rounded),
            iconSize: 18,
          ),
        ],
      ),
    );
  }
}
