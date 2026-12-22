import "dart:async";
import "dart:convert" show jsonEncode;

import "package:flutter/material.dart";

import "../../core/api_client.dart";
import "../../core/notifications.dart";
import "../../core/push_alerts_card.dart";
import "../../core/theme.dart";
import "admin_helpers.dart";

const _notificationKinds = <String, String>{
  "announcement": "Announcement",
  "offer": "Offer",
  "festival": "Festival",
};

const _linkScreens = <String, String>{
  "": "Notification center only",
  "notifications": "Notifications list",
  "offers": "Offers board",
  "orders": "My orders",
  "order": "One order",
  "offer": "One offer",
};

List<Map<String, dynamic>> _rows(Map<String, dynamic> data, String key) =>
    ((data[key] as List?) ?? const []).cast<Map<String, dynamic>>();

/// Builds the strict payload the API accepts. Optional fields are omitted
/// rather than sent as null, and customer targets only appear for one-customer
/// sends.
Map<String, dynamic> buildNotificationPayload({
  required String title,
  required String body,
  required String kind,
  required String audience,
  String? targetUserId,
  String? linkScreen,
  String? orderId,
  String? offerId,
}) {
  final screen = (linkScreen ?? "").trim();
  Map<String, dynamic>? link;
  if (screen.isNotEmpty) {
    link = <String, dynamic>{"screen": screen};
    if (screen == "order" && orderId != null && orderId.trim().isNotEmpty) {
      link["orderId"] = orderId.trim();
    }
    if (screen == "offer" && offerId != null && offerId.trim().isNotEmpty) {
      link["offerId"] = offerId.trim();
    }
  }
  return <String, dynamic>{
    "title": title.trim(),
    "body": body.trim(),
    "kind": kind,
    "audience": audience,
    if (audience == "customer" && targetUserId != null && targetUserId.isNotEmpty) "targetUserId": targetUserId,
    if (link != null) "link": link,
  };
}

/// Client-side validation mirroring the API limits so obvious mistakes are
/// explained before a request is sent.
String? validateNotificationDraft({
  required String title,
  required String body,
  required String audience,
  String? targetUserId,
  String? linkScreen,
  String? orderId,
  String? offerId,
}) {
  final trimmedTitle = title.trim();
  if (trimmedTitle.isEmpty) return "Add a title.";
  if (trimmedTitle.length > 120) return "Keep the title to 120 characters or fewer.";
  final trimmedBody = body.trim();
  if (trimmedBody.isEmpty) return "Add a message.";
  if (trimmedBody.length > 1000) return "Keep the message to 1000 characters or fewer.";
  if (audience == "customer" && (targetUserId == null || targetUserId.isEmpty)) {
    return "Choose the customer who should receive this.";
  }
  final screen = (linkScreen ?? "").trim();
  if (screen == "order") {
    final id = (orderId ?? "").trim();
    if (id.isEmpty) return "Enter the order id for the order link.";
    if (id.length > 128) return "Keep the order id to 128 characters or fewer.";
  }
  if (screen == "offer") {
    final id = (offerId ?? "").trim();
    if (id.isEmpty) return "Enter the offer id for the offer link.";
    if (id.length > 128) return "Keep the offer id to 128 characters or fewer.";
  }
  return null;
}

class AdminNotificationsPage extends StatefulWidget {
  const AdminNotificationsPage({super.key, this.controller});

  /// Override for widget tests; defaults to the app-wide controller.
  final NotificationsController? controller;

  @override
  State<AdminNotificationsPage> createState() => _AdminNotificationsPageState();
}

class _AdminNotificationsPageState extends State<AdminNotificationsPage> {
  NotificationsController get _notifications => widget.controller ?? notificationsController;

  final _title = TextEditingController();
  final _body = TextEditingController();
  final _orderId = TextEditingController();
  final _offerId = TextEditingController();

  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _sent = [];
  bool _loading = true;
  String? _loadError;

  String _kind = "announcement";
  String _audience = "customer";
  String? _targetUid;
  String _linkScreen = "";
  bool _sending = false;

  /// One key per distinct payload while a send is pending, so a retry after a
  /// lost response replays the stored notification instead of pushing twice.
  String? _pendingKey;
  String? _pendingSignature;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _orderId.dispose();
    _offerId.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = _customers.isEmpty && _sent.isEmpty;
        _loadError = null;
      });
    }
    try {
      final responses = await Future.wait([
        apiClient.get("/admin/customers"),
        apiClient.get("/admin/notifications"),
      ]);
      if (!mounted) return;
      setState(() {
        _customers = _rows(responses[0], "customers");
        _sent = _rows(responses[1], "notifications");
        _loading = false;
        if (_targetUid != null && !_customers.any((customer) => customer["uid"] == _targetUid)) {
          _targetUid = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = apiErrorMessage(error);
      });
    }
  }

  Future<void> _reloadSent() async {
    try {
      final response = await apiClient.get("/admin/notifications");
      if (!mounted) return;
      setState(() => _sent = _rows(response, "notifications"));
    } catch (_) {
      // The composer still reports the send result; pull down to refresh later.
    }
  }

  List<Map<String, dynamic>> get _customerChoices {
    final choices = _customers.where((customer) => customerRoleOf(customer) != "admin").toList();
    choices.sort((a, b) {
      final an = (a["name"] as String? ?? "").toLowerCase();
      final bn = (b["name"] as String? ?? "").toLowerCase();
      return an.compareTo(bn);
    });
    return choices;
  }

  String _customerName(String? uid) {
    if (uid == null || uid.isEmpty) return "Unknown customer";
    for (final customer in _customers) {
      if (customer["uid"] == uid) {
        final name = (customer["name"] as String? ?? "").trim();
        return name.isEmpty ? uid : name;
      }
    }
    return uid;
  }

  String _customerOptionLabel(Map<String, dynamic> customer) {
    final name = (customer["name"] as String? ?? "").trim();
    final phone = (customer["phone"] as String? ?? "").trim();
    final label = name.isEmpty ? "Unnamed customer" : name;
    return phone.isEmpty ? "$label · ${customerRoleLabel(customer)}" : "$label · ${customerRoleLabel(customer)} · $phone";
  }

  String _linkTargetLabel(Map<String, dynamic>? link) {
    if (link == null) return "";
    final screen = link["screen"] as String? ?? "notifications";
    final label = _linkScreens[screen] ?? screen;
    if (screen == "order" && link["orderId"] is String) return "$label (${link["orderId"]})";
    if (screen == "offer" && link["offerId"] is String) return "$label (${link["offerId"]})";
    return label;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _send() async {
    if (_sending) return;
    final problem = validateNotificationDraft(
      title: _title.text,
      body: _body.text,
      audience: _audience,
      targetUserId: _audience == "customer" ? _targetUid : null,
      linkScreen: _linkScreen,
      orderId: _orderId.text,
      offerId: _offerId.text,
    );
    if (problem != null) {
      _showMessage(problem);
      return;
    }
    if (_audience == "all") {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Notify every active customer?"),
          content: const Text("Everyone with a registered phone will receive this push, and it stays in every customer's notification center."),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Send to all")),
          ],
        ),
      );
      if (ok != true) return;
    }

    final payload = buildNotificationPayload(
      title: _title.text,
      body: _body.text,
      kind: _kind,
      audience: _audience,
      targetUserId: _audience == "customer" ? _targetUid : null,
      linkScreen: _linkScreen,
      orderId: _orderId.text,
      offerId: _offerId.text,
    );
    final signature = jsonEncode(payload);
    if (_pendingKey == null || _pendingSignature != signature) {
      _pendingSignature = signature;
      _pendingKey = newIdempotencyKey();
    }
    final key = _pendingKey!;

    setState(() => _sending = true);
    try {
      final response = await apiClient.post("/admin/notifications", payload, idempotencyKey: key);
      if (!mounted) return;
      final notification = (response["notification"] as Map?)?.cast<String, dynamic>();
      final delivered = (notification?["deliveredCount"] as num?)?.toInt() ?? 0;
      final failed = (notification?["failedCount"] as num?)?.toInt() ?? 0;
      final skipped = (notification?["skippedCount"] as num?)?.toInt() ?? 0;
      final total = (notification?["deliveryTotal"] as num?)?.toInt() ?? delivered + failed + skipped;
      final replayed = response["replayed"] == true;
      setState(() {
        _pendingKey = null;
        _pendingSignature = null;
        _title.clear();
        _body.clear();
        _orderId.clear();
        _offerId.clear();
        _linkScreen = "";
      });
      if (replayed) {
        _showMessage("Already sent earlier — no duplicate push.");
      } else if (total == 0) {
        _showMessage("Stored in-app. No registered devices to push yet.");
      } else if (failed > 0) {
        _showMessage("Stored in-app. Push: $delivered delivered, $failed failed, $skipped skipped.");
      } else {
        _showMessage("Stored and pushed: $delivered delivered${skipped > 0 ? ", $skipped skipped" : ""}.");
      }
      await _reloadSent();
    } catch (error) {
      if (mounted) _showMessage(apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _alertsCard() {
    return PushAlertsCard(
      controller: _notifications,
      padding: const EdgeInsets.only(bottom: 14),
      enableTitle: "Turn on shop alerts",
      enableDescription: "Get a banner on this phone when a customer sends a new chat message, even when the app is closed.",
      optedOutDescription: "Turn them back on to get customer chat alerts on this phone.",
      enabledDescription: "New customer chat messages can show a banner on this phone.",
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _sent.isEmpty && _customers.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _alertsCard(),
          const SizedBox(height: 120),
          Center(child: CircularProgressIndicator(color: surfaceAccent(context))),
        ],
      );
    }
    if (_loadError != null && _sent.isEmpty && _customers.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _alertsCard(),
          const SizedBox(height: 48),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_rounded, size: 44, color: surfaceMuted(context)),
                const SizedBox(height: 12),
                Text(
                  "Notifications unavailable",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(_loadError!, textAlign: TextAlign.center, style: TextStyle(color: surfaceMuted(context), fontSize: 13)),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: _load, style: surfaceOutlinedButtonStyle(context), child: const Text("Try again")),
              ],
            ),
          ),
        ],
      );
    }
    return RefreshIndicator(
      color: surfaceAccent(context),
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _alertsCard(),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_loadError!, style: TextStyle(color: surfaceError(context), fontSize: 12)),
            ),
          _composer(),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  "SENT NOTIFICATIONS",
                  style: TextStyle(color: surfaceMuted(context), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.4),
                ),
              ),
              IconButton(
                tooltip: "Refresh sent list",
                onPressed: _reloadSent,
                icon: Icon(Icons.refresh_rounded, color: surfaceAccent(context), size: 20),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (_sent.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
              child: const Text(
                "Nothing sent yet. Compose a notification above and it will appear here with per-device delivery counts.",
                style: TextStyle(color: muted, fontSize: 12.5, height: 1.4),
              ),
            )
          else
            for (final item in _sent) _sentCard(item),
        ],
      ),
    );
  }

  Widget _composer() {
    final choices = _customerChoices;
    final selectedName = _targetUid == null ? null : _customerName(_targetUid);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Send a notification", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 3),
            const Text(
              "Stored in the app first, then pushed to registered phones. A failed push never removes the in-app notice.",
              style: TextStyle(color: muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 14),
            const _FieldLabel("Kind"),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in _notificationKinds.entries)
                  ChoiceChip(
                    key: ValueKey("notify-kind-${entry.key}"),
                    label: Text(entry.value),
                    selected: _kind == entry.key,
                    onSelected: (_) => setState(() => _kind = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const _FieldLabel("Audience"),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const ValueKey("notify-audience-customer"),
                  label: const Text("One customer"),
                  selected: _audience == "customer",
                  onSelected: (_) => setState(() => _audience = "customer"),
                ),
                ChoiceChip(
                  key: const ValueKey("notify-audience-all"),
                  label: const Text("All customers"),
                  selected: _audience == "all",
                  onSelected: (_) => setState(() => _audience = "all"),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_audience == "customer") ...[
              if (choices.isEmpty)
                const Text(
                  "No customer accounts yet. Approve or wait for a customer first.",
                  style: TextStyle(color: muted, fontSize: 12.5),
                )
              else ...[
                DropdownButtonFormField<String>(
                  key: ValueKey("notify-target-${_targetUid ?? "none"}"),
                  initialValue: _targetUid,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: "Customer",
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  hint: const Text("Choose a customer"),
                  items: [
                    for (final customer in choices)
                      DropdownMenuItem(
                        value: customer["uid"] as String,
                        child: Text(
                          _customerOptionLabel(customer),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _targetUid = value),
                ),
                if (selectedName != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    "Only $selectedName receives this notice.",
                    key: const ValueKey("notify-target-summary"),
                    style: const TextStyle(color: leaf, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ] else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: marigold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: marigold.withValues(alpha: 0.4)),
                ),
                child: const Text(
                  "Sends to every active customer with a registered phone. Choose One customer for a targeted alert.",
                  style: TextStyle(color: ink, fontSize: 12, height: 1.4),
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey("notify-title"),
              controller: _title,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: "Title",
                hintText: "Fresh Mysore pak this evening",
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const ValueKey("notify-body"),
              controller: _body,
              maxLength: 1000,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: "Message",
                hintText: "Short update customers will see in the notification center.",
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 6),
            const _FieldLabel("Opens when tapped"),
            DropdownButtonFormField<String>(
              key: ValueKey("notify-link-screen-$_linkScreen"),
              initialValue: _linkScreen,
              isExpanded: true,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.open_in_new_rounded)),
              items: [
                for (final entry in _linkScreens.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) => setState(() => _linkScreen = value ?? ""),
            ),
            if (_linkScreen == "order") ...[
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey("notify-order-id"),
                controller: _orderId,
                maxLength: 128,
                decoration: const InputDecoration(labelText: "Order id", hintText: "Exact order id"),
              ),
            ],
            if (_linkScreen == "offer") ...[
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey("notify-offer-id"),
                controller: _offerId,
                maxLength: 128,
                decoration: const InputDecoration(labelText: "Offer id", hintText: "Exact offer id"),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              "Push notices only show what you type here and which app screen to open. Never include OTPs, sensitive account details or full phone numbers.",
              style: TextStyle(color: muted, fontSize: 11.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const ValueKey("notify-send"),
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                  : const Icon(Icons.send_rounded, size: 19),
              label: Text(_sending ? "Sending…" : (_audience == "all" ? "Send to all customers" : "Send notification")),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sentCard(Map<String, dynamic> item) {
    final id = item["id"] as String? ?? "";
    final title = (item["title"] as String? ?? "").trim();
    final body = (item["body"] as String? ?? "").trim();
    final kind = item["kind"] as String? ?? "announcement";
    final audience = item["audience"] as String? ?? "all";
    final target = item["targetUserId"] as String?;
    final link = item["link"] is Map ? (item["link"] as Map).cast<String, dynamic>() : null;
    final total = (item["deliveryTotal"] as num?)?.toInt() ?? 0;
    final delivered = (item["deliveredCount"] as num?)?.toInt() ?? 0;
    final failed = (item["failedCount"] as num?)?.toInt() ?? 0;
    final skipped = (item["skippedCount"] as num?)?.toInt() ?? 0;
    final created = adminDateLabel(item["createdAt"], pattern: "d MMM yyyy, h:mm a");
    final kindColor = switch (kind) {
      "offer" => leaf,
      "festival" => marigold,
      _ => brand,
    };
    return Card(
      key: ValueKey("sent-notification-$id"),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title.isEmpty ? "Untitled notification" : title,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: ink, height: 1.25),
                  ),
                ),
                const SizedBox(width: 8),
                _KindBadge(label: _notificationKinds[kind] ?? kind, color: kindColor),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              audience == "all" ? "All active customers" : "Only ${_customerName(target)}",
              style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(body, style: const TextStyle(color: ink, fontSize: 12.5, height: 1.4)),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (total == 0)
                  const _MetaPill(label: "Stored in-app · no devices yet", color: muted)
                else ...[
                  _MetaPill(label: "Delivered $delivered", color: leaf),
                  if (failed > 0) _MetaPill(label: "Failed $failed", color: brand),
                  if (skipped > 0) _MetaPill(label: "Skipped $skipped", color: muted),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(created, style: const TextStyle(color: muted, fontSize: 11)),
                if (link != null)
                  Text(
                    "Opens: ${_linkTargetLabel(link)}",
                    style: const TextStyle(color: maroon, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7, left: 1),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2),
      ),
    );
  }
}

class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textColor = color == marigold ? const Color(0xFF7A4E00) : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.7),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}
