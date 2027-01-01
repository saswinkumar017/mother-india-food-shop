import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/auth_service.dart";
import "../../core/cart.dart";
import "../../core/contact_actions.dart";
import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";
import "pickup_slots.dart";

class PreorderPage extends ConsumerStatefulWidget {
  const PreorderPage({super.key, this.onBrowse});

  /// Lets the empty basket send the customer back to the menu tab.
  final VoidCallback? onBrowse;

  @override
  ConsumerState<PreorderPage> createState() => _PreorderPageState();
}

String _availabilityLabel(String status) => switch (status) {
      "sold_out" => "Sold out",
      "temporarily_unavailable" => "Temporarily unavailable",
      "removed" => "No longer on the menu",
      _ => "Unavailable",
    };

String _availabilityPhrase(String status) => switch (status) {
      "sold_out" => "sold out",
      "temporarily_unavailable" => "temporarily unavailable",
      "removed" => "no longer on the menu",
      _ => "unavailable",
    };

class _PreorderPageState extends ConsumerState<PreorderPage> with WidgetsBindingObserver {
  DateTime _pickup = nextPickupSlot(DateTime.now());
  final _note = TextEditingController();
  bool _sending = false;
  String? _error;
  Map<String, dynamic>? _placed;

  /// Product ids whose live status blocks checkout, mapped to the server
  /// status (`sold_out`, `temporarily_unavailable`, `removed`). Lines stay in
  /// the basket so the customer can see what changed and remove only those.
  Map<String, String> _lineStatus = const {};

  /// One key per submission intent. Retrying the same basket after a timeout
  /// reuses it, so the server can return the order it already committed. Any
  /// change to the payload starts a new intent and a new key.
  String? _submitKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Check the live menu when the basket opens so a line that sold out while
    // the basket was closed is explained before checkout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshAvailability());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) unawaited(_refreshAvailability());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _note.dispose();
    super.dispose();
  }

  Future<bool> _refreshAvailability() async {
    try {
      final menu = await contentRepository.menu(refresh: true, requireLive: true);
      if (!mounted) return false;
      final statuses = _statusesFor(menu, ref.read(cartProvider));
      setState(() {
        _lineStatus = statuses;
      });
      return true;
    } catch (_) {
      // Offline keeps the last check; the server still rejects stale items.
      return false;
    }
  }

  Map<String, String> _statusesFor(MenuContent menu, List<CartLine> lines) {
    final byId = {for (final product in menu.products) product.id: product};
    final statuses = <String, String>{};
    for (final line in lines) {
      final product = byId[line.productId];
      if (product == null) {
        statuses[line.productId] = "removed";
      } else if (!product.isAvailable || product.availability != "available") {
        statuses[line.productId] = product.availability == "available" ? "sold_out" : product.availability;
      }
    }
    return statuses;
  }

  String _blockedMessage(List<CartLine> blocked) {
    if (blocked.length == 1) {
      final line = blocked.single;
      final phrase = _availabilityPhrase(_lineStatus[line.productId] ?? "unavailable");
      return "${line.name} is $phrase. Remove it to place the rest of your basket.";
    }
    final parts = blocked
        .map((line) => "${line.name} (${_availabilityPhrase(_lineStatus[line.productId] ?? "unavailable")})")
        .toList();
    return "${blocked.length} items in your basket are unavailable: ${parts.join(", ")}. Remove them to place the rest of your basket.";
  }

  Future<void> _checkAvailability() async {
    final ok = await _refreshAvailability();
    if (!mounted) return;
    final blocked = ref.read(cartProvider).where((line) => _lineStatus.containsKey(line.productId)).toList();
    if (!ok && blocked.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Could not check the live menu. Check the connection and try again.")),
      );
    } else if (blocked.isEmpty && _error != null) {
      setState(() => _error = null);
    }
  }

  void _setQty(CartLine line, int qty) {
    _submitKey = null;
    ref.read(cartProvider.notifier).update((state) {
      if (qty <= 0) return state.where((item) => item.productId != line.productId).toList();
      return state.map((item) => item.productId == line.productId ? item.copyWith(qty: qty) : item).toList();
    });
    if (_error != null) setState(() => _error = null);
  }

  void _remove(CartLine line) {
    _submitKey = null;
    final index = ref.read(cartProvider).indexWhere((item) => item.productId == line.productId);
    ref.read(cartProvider.notifier).update((state) => state.where((item) => item.productId != line.productId).toList());
    if (_error != null) setState(() => _error = null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("${line.name} removed"),
          action: SnackBarAction(
            label: "Undo",
            textColor: readableTextOn(Theme.of(context).colorScheme.primary,
                preferred: Theme.of(context).colorScheme.secondary),
            onPressed: () {
              final next = [...ref.read(cartProvider)];
              next.insert(index.clamp(0, next.length), line);
              ref.read(cartProvider.notifier).state = next;
            },
          ),
        ),
      );
  }

  /// Removes only the unavailable lines; every other basket line and its
  /// quantity stay untouched so the customer can check out the rest.
  void _removeUnavailable() {
    final blocked = ref.read(cartProvider).where((line) => _lineStatus.containsKey(line.productId)).toList();
    if (blocked.isEmpty) return;
    _submitKey = null;
    final ids = blocked.map((line) => line.productId).toSet();
    ref.read(cartProvider.notifier).update((state) => state.where((line) => !ids.contains(line.productId)).toList());
    setState(() {
      _error = null;
      _lineStatus = Map<String, String>.from(_lineStatus)..removeWhere((key, _) => ids.contains(key));
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            blocked.length == 1
                ? "${blocked.single.name} removed. The rest of your basket is ready."
                : "${blocked.length} unavailable items removed. The rest of your basket is ready.",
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

  Future<void> _place() async {
    if (_sending) return;
    final user = authService.current.value;
    if (user == null) {
      setState(() => _error = "Your session expired. Sign in again to place the order.");
      return;
    }
    if (_pickup.isBefore(DateTime.now().add(const Duration(minutes: 30)))) {
      setState(() => _error = "Choose a pickup slot at least 30 minutes from now.");
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // The API authorizes the order against the customer id from /me, which
      // is not the Firebase identity id. Resolve it if the session lookup at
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
        if (mounted) setState(() => _error = "Your session expired. Sign in again to place the order.");
        return;
      }

      // Check the live menu before sending so a stale line is explained and
      // the rest of the basket stays intact. If this check is offline, the
      // server still authorizes and rejects stale lines authoritatively.
      await _refreshAvailability();
      if (!mounted) return;
      final current = ref.read(cartProvider);
      if (current.isEmpty) return;
      final blocked = current.where((line) => _lineStatus.containsKey(line.productId)).toList();
      if (blocked.isNotEmpty) return;

      _submitKey ??= newIdempotencyKey();
      final response = await apiClient.post(
        "/orders",
        {
          "userId": apiUid,
          "items": current.map((line) => {"productId": line.productId, "qty": line.qty}).toList(),
          "pickupAt": _pickup.toUtc().toIso8601String(),
          "note": _note.text.trim(),
        },
        idempotencyKey: _submitKey,
      );
      _submitKey = null;
      ref.read(cartProvider.notifier).state = const [];
      if (!mounted) return;
      setState(() {
        _lineStatus = const {};
        _placed = (response["order"] as Map?)?.cast<String, dynamic>() ?? const {};
      });
    } catch (error) {
      if (!mounted) return;
      final details = productUnavailableDetails(error);
      final productId = details?["productId"];
      if (productId is String && productId.isNotEmpty) {
        final availability = details?["availability"] is String ? details!["availability"] as String : "unavailable";
        setState(() {
          _lineStatus = {..._lineStatus, productId: availability};
        });
        // A stale cart can also hold other lines that changed; refresh the rest.
        unawaited(_refreshAvailability());
      } else {
        setState(() => _error = apiErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(cartProvider);
    final scheme = Theme.of(context).colorScheme;
    if (_placed != null) return _Placed(order: _placed!, pickup: _pickup);
    if (lines.isEmpty) {
      return Scaffold(
        appBar: const ShopTopBar(title: "Your basket", subtitle: "MOTHER INDIA"),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(color: scheme.secondary.withValues(alpha: 0.18), shape: BoxShape.circle),
                  child: Icon(Icons.shopping_basket_outlined, color: surfaceAccent(context), size: 34),
                ),
                const SizedBox(height: 18),
                Text("Your basket is empty",
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
                const SizedBox(height: 8),
                Text(
                  "Pick a sweet or a hot bun from the counter and it will wait here for you.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72),
                      fontSize: 13,
                      height: 1.5),
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: widget.onBrowse ?? () => Navigator.pop(context),
                  style: surfaceFilledButtonStyle(context),
                  child: const Text("Browse the menu"),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final blocked = lines.where((line) => _lineStatus.containsKey(line.productId)).toList();
    final hasBlocked = blocked.isNotEmpty;
    final total = cartTotal(
      lines.where((line) => !_lineStatus.containsKey(line.productId)).toList(),
    );
    final count = lines.fold<int>(0, (sum, line) => sum + line.qty);
    return Scaffold(
      appBar: ShopTopBar(
        title: "Your basket",
        subtitle: "MOTHER INDIA",
        actions: [
          IconButton(
            key: const Key("refresh-basket-availability"),
            tooltip: "Check availability",
            onPressed: _sending ? null : () => unawaited(_checkAvailability()),
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text("$count ${count == 1 ? "item" : "items"}",
                  style: TextStyle(color: surfaceMuted(context), fontSize: 12.5)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: surfaceAccent(context),
        onRefresh: _checkAvailability,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
          children: [
            if (hasBlocked) ...[
              _AvailabilityNotice(
                message: _blockedMessage(blocked),
                onRemove: _removeUnavailable,
              ),
              const SizedBox(height: 12),
            ],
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
                  issue: _lineStatus[line.productId],
                  onMinus: () => _setQty(line, line.qty - 1),
                  onPlus: () => _setQty(line, line.qty + 1),
                  onRemove: () => _remove(line),
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onBrowse ?? () => Navigator.pop(context),
                style: surfaceTextButtonStyle(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text("Add something else"),
              ),
            ),
            const SizedBox(height: 14),
            Text("Pickup",
                style:
                    Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _pickSlot,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                          color: scheme.secondary.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(13)),
                      child: Icon(Icons.schedule_rounded, color: scheme.primary, size: 21),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Ready for pickup",
                              style: TextStyle(
                                  color: muted, fontSize: 10.5, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
                          const SizedBox(height: 3),
                          Text(DateFormat("EEE, dd MMM · hh:mm a").format(_pickup),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                        ],
                      ),
                    ),
                    Icon(Icons.edit_calendar_rounded, color: scheme.primary, size: 20),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text("A note for the counter",
                style:
                    Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.onSurface)),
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
                color: scheme.primary,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  _SummaryRow(label: "Subtotal", value: formatPaise(total)),
                  const SizedBox(height: 10),
                  const _SummaryRow(label: "Payment", value: "At the counter", highlight: true),
                  const SizedBox(height: 6),
                  Text(
                    "Pay at the counter when you collect your preorder. No payment is taken in the app.",
                    style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.72), fontSize: 11, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration:
                          BoxDecoration(color: brand.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                      child: Text(_error!, style: const TextStyle(color: cream, fontSize: 12.5, height: 1.4)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton(
                    key: const Key("place-preorder"),
                    onPressed: _sending || hasBlocked ? null : _place,
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.secondary,
                      foregroundColor: readableTextOn(scheme.secondary, preferred: scheme.primary),
                      minimumSize: const Size.fromHeight(54),
                    ),
                    child: _sending
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: readableTextOn(scheme.secondary, preferred: scheme.primary)))
                        : Text(
                            hasBlocked
                                ? "Remove unavailable items to continue"
                                : "Place preorder · ${formatPaise(total)}",
                            style: const TextStyle(fontWeight: FontWeight.w700),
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

class _AvailabilityNotice extends StatelessWidget {
  const _AvailabilityNotice({required this.message, required this.onRemove});

  final String message;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key("basket-availability-notice"),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: brand.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: brand.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline_rounded, color: brand, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  key: const Key("basket-availability-message"),
                  style: const TextStyle(color: ink, fontSize: 12.5, height: 1.4),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key("remove-unavailable-items"),
              onPressed: onRemove,
              style: TextButton.styleFrom(foregroundColor: brand),
              child: const Text("Remove unavailable items"),
            ),
          ),
        ],
      ),
    );
  }
}

class _BasketLine extends StatelessWidget {
  const _BasketLine({
    required this.item,
    required this.onMinus,
    required this.onPlus,
    this.issue,
    this.onRemove,
  });

  final CartLine item;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final String? issue;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final unavailable = issue != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: unavailable ? brand.withValues(alpha: 0.4) : line),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: unavailable ? 0.45 : 1,
            child: SizedBox(
              width: 62,
              height: 62,
              child: CounterImage(path: item.imageUrl, radius: 13),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    height: 1.25,
                    color: unavailable ? muted : null,
                  ),
                ),
                const SizedBox(height: 4),
                if (unavailable)
                  Text(
                    _availabilityLabel(issue!),
                    key: ValueKey("basket-unavailable-${item.productId}"),
                    style: const TextStyle(color: brand, fontWeight: FontWeight.w700, fontSize: 12),
                  )
                else if (item.qty > 1)
                  Text("${formatPaise(item.pricePaise)} each", style: const TextStyle(color: muted, fontSize: 12)),
                if (unavailable) ...[
                  const SizedBox(height: 2),
                  Text(formatPaise(item.pricePaise), style: const TextStyle(color: muted, fontSize: 11.5)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (unavailable)
            TextButton(
              key: ValueKey("basket-remove-${item.productId}"),
              onPressed: onRemove,
              style: TextButton.styleFrom(foregroundColor: brand),
              child: const Text("Remove"),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(formatPaise(item.pricePaise * item.qty),
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700, fontSize: 13)),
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
      decoration:
          BoxDecoration(color: cream, borderRadius: BorderRadius.circular(999), border: Border.all(color: line)),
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
                child: Icon(qty == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
                    size: 17, color: Theme.of(context).colorScheme.primary),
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
              child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.add_rounded, size: 17, color: Theme.of(context).colorScheme.primary)),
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
    final scheme = Theme.of(context).colorScheme;
    final onCard = scheme.onPrimary;
    final accentOnCard = readableTextOn(scheme.primary, preferred: scheme.secondary);
    return Row(
      children: [
        Text(label, style: TextStyle(color: onCard.withValues(alpha: 0.72), fontSize: 12)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
              color: highlight ? accentOnCard : onCard, fontWeight: FontWeight.w700, fontSize: highlight ? 13 : 15),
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
    final scheme = Theme.of(context).colorScheme;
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
          Text("Choose a day and a counter slot.", style: const TextStyle(color: muted, fontSize: 12.5)),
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
                        color: _day == offset ? scheme.primary : paper,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: _day == offset ? scheme.primary : line),
                      ),
                      child: Text(
                        _dayLabel(offset),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _day == offset ? scheme.onPrimary : ink,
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
                  labelStyle: TextStyle(
                      color: _hour == hour ? Theme.of(context).colorScheme.onPrimary : ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _valid ? () => Navigator.pop(context, _date) : null,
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

class _Placed extends StatefulWidget {
  const _Placed({required this.order, required this.pickup});

  final Map<String, dynamic> order;
  final DateTime pickup;

  @override
  State<_Placed> createState() => _PlacedState();
}

class _PlacedState extends State<_Placed> {
  late Future<Shop> _shop = contentRepository.shop();

  @override
  void initState() {
    super.initState();
    publicContentRevision.addListener(_onPublicContentChanged);
    unawaited(_refreshShop());
  }

  @override
  void dispose() {
    publicContentRevision.removeListener(_onPublicContentChanged);
    super.dispose();
  }

  void _onPublicContentChanged() {
    if (!mounted) return;
    setState(() {
      _shop = contentRepository.shop();
    });
  }

  Future<void> _refreshShop() async {
    final fresh = await contentRepository.shop(refresh: true);
    if (!mounted) return;
    setState(() {
      _shop = Future.value(fresh);
    });
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final pickup = widget.pickup;
    final orderId = order["id"] as String? ?? "";
    final number = orderId.split("-").last.toUpperCase();
    final totalPaise = (order["totalPaise"] as num?)?.toInt() ?? 0;
    final items =
        ((order["items"] as List?) ?? const []).whereType<Map>().map((item) => item.cast<String, dynamic>()).toList();
    final pickupLabel = DateFormat("EEE d MMM yyyy · hh:mm a").format(pickup);
    final accent = surfaceAccent(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          children: [
            Center(
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: 0.24), width: 2),
                ),
                child: Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, color: paper, size: 40),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              "Preorder confirmed",
              textAlign: TextAlign.center,
              style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              "With the counter.",
              style:
                  Theme.of(context).textTheme.displayMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              "Your preorder is placed. Pay at the counter when you collect it.",
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72), fontSize: 14, height: 1.55),
            ),
            const SizedBox(height: 22),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: line),
                boxShadow: [
                  BoxShadow(color: ink.withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, 6)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(11)),
                        child: Icon(Icons.schedule_rounded, color: primary, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Pickup",
                                style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(pickupLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  if (number.isNotEmpty) _PlacedRow(label: "Order", value: "#$number"),
                  _PlacedRow(label: "Pickup", value: DateFormat("d MMM yyyy · hh:mm a").format(pickup)),
                  const _PlacedRow(label: "Payment", value: "At the counter"),
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    const Text("Items", style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 5),
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                "${item["name"] ?? ""} × ${item["qty"] ?? 1}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatPaise((item["lineTotalPaise"] as num?)?.toInt() ?? 0),
                              style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.only(top: 11, bottom: 2),
                      child: Row(
                        children: [
                          const Text("Total", style: TextStyle(color: muted, fontSize: 12.5)),
                          const Spacer(),
                          Text(formatPaise(totalPaise),
                              style: TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 17)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            FutureBuilder<Shop>(
              future: _shop,
              builder: (context, snapshot) {
                final shop = snapshot.data;
                final upiId = shop?.upiId ?? "";
                if (upiId.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    UpiPayAction(
                      upiId: upiId,
                      payeeName: shop?.name ?? "Mother India Food Shop",
                      note: number.isEmpty ? "Preorder" : "Preorder #$number",
                      amountPaise: totalPaise,
                      reference: orderId,
                    ),
                    const SizedBox(height: 10),
                  ],
                );
              },
            ),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.18)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.storefront_outlined, size: 18, color: accent),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      number.isEmpty
                          ? "Show this screen at the counter when you collect your preorder."
                          : "Show this screen or mention order #$number at the counter when you collect.",
                      style: const TextStyle(color: muted, fontSize: 12, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: surfaceFilledButtonStyle(context),
              child: const Text("Back to the shop"),
            ),
          ],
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
