import "package:flutter/material.dart";

import "../../core/api_client.dart";
import "../../core/theme.dart";

/// One selectable stock state. Colour + icon + label always travel together so
/// the three states stay distinguishable without relying on colour alone.
class StockStatus {
  const StockStatus(this.key, this.label, this.icon, this.color);

  final String key;
  final String label;
  final IconData icon;
  final Color color;
}

const stockStatuses = [
  StockStatus("available", "Available", Icons.check_circle_outline_rounded, leaf),
  StockStatus("sold_out", "Sold out", Icons.block_rounded, brand),
  StockStatus("temporarily_unavailable", "Temporarily unavailable", Icons.pause_circle_outline_rounded, marigold),
];

String normaliseStockStatus(Object? value) =>
    stockStatuses.any((status) => status.key == value) ? value as String : "available";

/// One-tap stock control with an optimistic update.
///
/// The selected chip changes immediately; if [onSet] throws, the widget rolls
/// back to the previous state and shows the reason inline. No dialog and no
/// page reload for a routine stock change.
class StockStatusPicker extends StatefulWidget {
  const StockStatusPicker({super.key, required this.initialStatus, required this.onSet});

  final String initialStatus;
  final Future<void> Function(String status) onSet;

  @override
  State<StockStatusPicker> createState() => _StockStatusPickerState();
}

class _StockStatusPickerState extends State<StockStatusPicker> {
  late String _status = normaliseStockStatus(widget.initialStatus);
  String? _pending;
  String? _error;

  String get _shown => _pending ?? _status;

  @override
  void didUpdateWidget(covariant StockStatusPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pending == null && widget.initialStatus != oldWidget.initialStatus) {
      _status = normaliseStockStatus(widget.initialStatus);
    }
  }

  Future<void> _select(StockStatus option) async {
    if (_pending != null || option.key == _shown) return;
    setState(() {
      _pending = option.key;
      _error = null;
    });
    try {
      await widget.onSet(option.key);
      if (!mounted) return;
      setState(() {
        _status = option.key;
        _pending = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = null;
        _error = apiErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final option in stockStatuses)
              StockStatusChip(
                key: ValueKey("stock-${option.key}"),
                option: option,
                selected: _shown == option.key,
                busy: _pending == option.key,
                onTap: _pending == null ? () => _select(option) : null,
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: const TextStyle(color: brand, fontSize: 11.5, height: 1.4, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

class StockStatusChip extends StatelessWidget {
  const StockStatusChip({super.key, required this.option, required this.selected, required this.onTap, this.busy = false});

  final StockStatus option;
  final bool selected;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? option.color : muted;
    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: Material(
        color: selected ? option.color.withValues(alpha: 0.14) : paper,
        shape: StadiumBorder(side: BorderSide(color: selected ? option.color : line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Reserve the same slot for the icon and the spinner so the
                  // label never shifts sideways while a change is saving.
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: Center(
                      child: busy
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: option.color),
                            )
                          : Icon(option.icon, size: 16, color: foreground),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        option.label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
