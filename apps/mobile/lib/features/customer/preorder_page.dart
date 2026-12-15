import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/auth_service.dart";
import "../../core/cart.dart";
import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/theme.dart";
import "pickup_slots.dart";

class PreorderPage extends ConsumerStatefulWidget {
  const PreorderPage({super.key, this.onBrowse});

  /// Lets the empty basket send the customer back to the menu tab.
  final VoidCallback? onBrowse;

  @override
  ConsumerState<PreorderPage> createState() => _PreorderPageState();
}

class _PreorderPageState extends ConsumerState<PreorderPage> {
  DateTime _pickup = nextPickupSlot(DateTime.now());
  final _note = TextEditingController();
  bool _sending = false;
  String? _error;
  Map<String, dynamic>? _placed;
  int _discountBps = 0;

  /// One key per submission intent. Retrying the same basket after a timeout
  /// reuses it, so the server can return the order it already committed. Any
  /// change to the payload starts a new intent and a new key.
  String? _submitKey;

  @override
  void initState() {
    super.initState();
    // The settlement rate is shop data. Until it loads, the copy does not
    // claim a percentage.
    contentRepository.shop().then((shop) {
      if (mounted && shop.discountRateBps > 0) setState(() => _discountBps = shop.discountRateBps);
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _setQty(CartLine line, int qty) {
    _submitKey = null;
    ref.read(cartProvider.notifier).update((state) {
      if (qty <= 0) return state.where((item) => item.productId != line.productId).toList();
      return state.map((item) => item.productId == line.productId ? item.copyWith(qty: qty) : item).toList();
    });
  }

  void _remove(CartLine line) {
    _submitKey = null;
    final index = ref.read(cartProvider).indexWhere((item) => item.productId == line.productId);
    ref.read(cartProvider.notifier).update((state) => state.where((item) => item.productId != line.productId).toList());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("${line.name} removed"),
          action: SnackBarAction(
            label: "Undo",
            textColor: marigold,
            onPressed: () {
              final next = [...ref.read(cartProvider)];
              next.insert(index.clamp(0, next.length), line);
              ref.read(cartProvider.notifier).state = next;
            },
          ),
        ),
      );
  }

  Future<void> _pickSlot() async {
    final slot = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _PickupSheet(initial: _pickup),
    );
    if (slot != null && slot != _pickup) {
      _submitKey = null;
      setState(() => _pickup = slot);
    }
  }

  Future<void> _place(List<CartLine> lines) async {
    final user = authService.current.value;
    if (user == null) {
      setState(() => _error = "Your session expired. Sign in again to place the order.");
      return;
    }
    if (_pickup.isBefore(DateTime.now().add(const Duration(minutes: 30)))) {
      setState(() => _error = "Choose a pickup slot at least 30 minutes from now.");
      return;
    }
    // The API authorizes the order against the customer id from /me, which is
    // not the Supabase identity id. Resolve it if the session lookup at
    // sign-in did not succeed.
    var apiUid = user.apiUid;
    if (apiUid == null) {
      try {
        final me = await apiClient.get("/me");
        apiUid = (me["session"] as Map?)?["uid"] as String?;
      } catch (_) {
        apiUid = null;
      }
    }
    if (apiUid == null) {
      setState(() => _error = "Your session expired. Sign in again to place the order.");
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    _submitKey ??= newIdempotencyKey();
    try {
      final response = await apiClient.post(
        "/orders",
        {
          "userId": apiUid,
          "items": lines.map((line) => {"productId": line.productId, "qty": line.qty}).toList(),
          "pickupAt": _pickup.toUtc().toIso8601String(),
          "note": _note.text.trim(),
        },
        idempotencyKey: _submitKey,
      );
      _submitKey = null;
      ref.read(cartProvider.notifier).state = const [];
      if (mounted) setState(() => _placed = (response["order"] as Map?)?.cast<String, dynamic>() ?? const {});
    } catch (error) {
      setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(cartProvider);
    if (_placed != null) return _Placed(order: _placed!, pickup: _pickup);
    if (lines.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text("Your basket")),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(color: marigold.withValues(alpha: 0.18), shape: BoxShape.circle),
                  child: const Icon(Icons.shopping_basket_outlined, color: brand, size: 34),
                ),
                const SizedBox(height: 18),
                Text("Your basket is empty", style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text(
                  "Pick a sweet or a hot bun from the counter and it will wait here for you.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: widget.onBrowse ?? () => Navigator.pop(context),
                  child: const Text("Browse the menu"),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final total = cartTotal(lines);
    final count = lines.fold<int>(0, (sum, line) => sum + line.qty);
    return Scaffold(
      appBar: AppBar(
        title: const Text("Your basket"),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text("$count ${count == 1 ? "item" : "items"}", style: const TextStyle(color: muted, fontSize: 12.5)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        children: [
          for (final line in lines)
            Dismissible(
              key: ValueKey(line.productId),
              direction: DismissDirection.endToStart,
              background: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.only(right: 22),
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(18)),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.delete_outline_rounded, color: paper),
                    SizedBox(width: 6),
                    Text("Remove", style: TextStyle(color: paper, fontWeight: FontWeight.w600, fontSize: 12)),
                  ],
                ),
              ),
              onDismissed: (_) => _remove(line),
              child: _BasketLine(
                item: line,
                onMinus: () => _setQty(line, line.qty - 1),
                onPlus: () => _setQty(line, line.qty + 1),
              ),
            ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.onBrowse ?? () => Navigator.pop(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text("Add something else"),
            ),
          ),
          const SizedBox(height: 14),
          Text("Pickup", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: _pickSlot,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: marigold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.schedule_rounded, color: brand, size: 21),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Ready for pickup", style: TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
                        const SizedBox(height: 3),
                        Text(DateFormat("EEE, dd MMM · hh:mm a").format(_pickup), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_calendar_rounded, color: brand, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text("A note for the counter", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLines: 2,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _submitKey = null,
            decoration: const InputDecoration(
              hintText: "Less sugar, extra packing, a name on the box…",
              counterText: "",
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: maroon,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                _SummaryRow(label: "Subtotal", value: formatPaise(total)),
                const SizedBox(height: 10),
                const _SummaryRow(label: "Charged now", value: "₹0.00", highlight: true),
                const SizedBox(height: 6),
                Text(
                  _discountBps > 0
                      ? "The counter adds this order to your card when you collect it. Settle the full card at the shop to receive the "
                          "${(_discountBps / 100).toStringAsFixed(_discountBps % 100 == 0 ? 0 : 1)}% discount."
                      : "The counter adds this order to your card when you collect it. The settlement discount is calculated at the counter.",
                  style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 11, height: 1.5),
                ),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: brand.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                    child: Text(_error!, style: const TextStyle(color: cream, fontSize: 12.5, height: 1.4)),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _sending ? null : () => _place(lines),
                  style: FilledButton.styleFrom(
                    backgroundColor: marigold,
                    foregroundColor: maroon,
                    minimumSize: const Size.fromHeight(54),
                  ),
                  child: _sending
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: maroon))
                      : Text("Place preorder · ${formatPaise(total)}", style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BasketLine extends StatelessWidget {
  const _BasketLine({required this.item, required this.onMinus, required this.onPlus});

  final CartLine item;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: CounterImage(path: item.imageUrl, radius: 13),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.25)),
                const SizedBox(height: 4),
                Text(formatPaise(item.pricePaise), style: const TextStyle(color: muted, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatPaise(item.pricePaise * item.qty), style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              _QtyStepper(qty: item.qty, onMinus: onMinus, onPlus: onPlus),
            ],
          ),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({required this.qty, required this.onMinus, required this.onPlus});

  final int qty;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(999), border: Border.all(color: line)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: qty == 1 ? "Remove item" : "Decrease quantity",
            child: InkWell(
              onTap: onMinus,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(999)),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(qty == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, size: 17, color: maroon),
              ),
            ),
          ),
          Text("$qty", style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
          Semantics(
            button: true,
            label: "Increase quantity",
            child: InkWell(
              onTap: onPlus,
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(999)),
              child: const SizedBox(width: 48, height: 48, child: Icon(Icons.add_rounded, size: 17, color: maroon)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value, this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 12)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(color: highlight ? marigold : cream, fontWeight: FontWeight.w700, fontSize: highlight ? 13 : 15),
        ),
      ],
    );
  }
}

class _PickupSheet extends StatefulWidget {
  const _PickupSheet({required this.initial});

  final DateTime initial;

  @override
  State<_PickupSheet> createState() => _PickupSheetState();
}

class _PickupSheetState extends State<_PickupSheet> {
  late int _day = 0;
  late int _hour = widget.initial.hour;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = pickupDayOffset(widget.initial, now);
    final available = pickupSlotsFor(_day, now);
    if (available.isNotEmpty && !available.contains(_hour)) {
      _hour = available.reduce((a, b) => (a - _hour).abs() <= (b - _hour).abs() ? a : b);
    }
  }

  /// Counter slots that still leave 30 minutes to prepare. Past slots are not
  /// offered for today; later days keep the full counter schedule.
  List<int> _slotsFor(int day) => pickupSlotsFor(day, DateTime.now());

  DateTime get _date {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + _day, _hour);
  }

  bool get _valid => isPickupSlotValid(_date, DateTime.now());

  String _dayLabel(int offset) {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day + offset);
    if (offset == 0) return "Today";
    if (offset == 1) return "Tomorrow";
    return DateFormat("EEE dd").format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 10, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(999)),
            ),
          ),
          const SizedBox(height: 18),
          Text("When should it be ready?", style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          const Text("Choose a day and a counter slot.", style: TextStyle(color: muted, fontSize: 12.5)),
          const SizedBox(height: 18),
          Row(
            children: [
              for (var offset = 0; offset < 4; offset++) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _day = offset;
                      final available = _slotsFor(offset);
                      if (available.isNotEmpty && !available.contains(_hour)) _hour = available.first;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _day == offset ? maroon : paper,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: _day == offset ? maroon : line),
                      ),
                      child: Text(
                        _dayLabel(offset),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _day == offset ? paper : ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                if (offset < 3) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hour in _slotsFor(_day))
                ChoiceChip(
                  label: Text(DateFormat("hh:mm a").format(DateTime(2020, 1, 1, hour))),
                  selected: _hour == hour,
                  onSelected: (_) => setState(() => _hour = hour),
                  showCheckmark: false,
                  labelStyle: TextStyle(color: _hour == hour ? paper : ink, fontSize: 12, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _valid
                ? () => Navigator.pop(context, _date)
                : null,
            child: Text(_valid ? "Use ${DateFormat("EEE, dd MMM · hh:mm a").format(_date)}" : "Choose a later slot"),
          ),
          if (!_valid) ...[
            const SizedBox(height: 10),
            const Text(
              "Pickups need at least 30 minutes to prepare.",
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _Placed extends StatelessWidget {
  const _Placed({required this.order, required this.pickup});

  final Map<String, dynamic> order;
  final DateTime pickup;

  @override
  Widget build(BuildContext context) {
    final number = (order["id"] as String? ?? "").split("-").last.toUpperCase();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: leaf.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: leaf, size: 46),
              ),
              const SizedBox(height: 24),
              Text("With the counter.", style: Theme.of(context).textTheme.displayMedium, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              const Text(
                "Your preorder is placed. Pay when you collect it — the counter adds it to your card.",
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 14, height: 1.55),
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                child: Column(
                  children: [
                    if (number.isNotEmpty) _PlacedRow(label: "Order", value: "#$number"),
                    _PlacedRow(label: "Pickup", value: DateFormat("EEE, dd MMM · hh:mm a").format(pickup)),
                    const _PlacedRow(label: "Payment", value: "At settlement"),
                  ],
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Back to the shop"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlacedRow extends StatelessWidget {
  const _PlacedRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: muted, fontSize: 12.5)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}
