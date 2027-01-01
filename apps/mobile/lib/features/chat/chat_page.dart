import "dart:async";

import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/auth_service.dart";
import "../../core/campaign_scope.dart";
import "../../core/chat.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

/// One private thread between a customer and the shop. Both sides open the
/// same server conversation; each device keeps its own partitioned local copy
/// and outbox via [ChatController].
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    this.admin = false,
    this.customerUid,
    this.customerName = "",
    this.customerNickname = "",
    this.backend,
    this.store,
    this.pollInterval = const Duration(seconds: 5),
    this.active = true,
    this.initialDraft,
  });

  final bool admin;
  final String? customerUid;
  final String customerName;

  /// Admin-only nickname for this customer, shown in the admin chat header.
  final String customerNickname;
  final ChatBackend? backend;
  final ChatStore? store;
  final Duration? pollInterval;

  /// Keeps a chat tab idle until the customer opens it, so background polling
  /// never marks replies as read while another tab is selected.
  final bool active;

  /// Optional text placed in the composer when the page opens, e.g. clear
  /// preorder details when a customer starts a chat from an order.
  final String? initialDraft;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  ChatController? _controller;
  final TextEditingController _draft = TextEditingController();
  final FocusNode _composerFocus = FocusNode();
  Timer? _poll;
  bool _signedOut = false;
  bool _openingOlder = false;
  String _nickname = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final draft = widget.initialDraft?.trim() ?? "";
    if (draft.isNotEmpty) _draft.text = draft;
    _draft.addListener(_onDraftChanged);
    _nickname = widget.customerNickname.trim();
    if (widget.active) unawaited(_init());
  }

  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.customerNickname.trim() != oldWidget.customerNickname.trim()) {
      _nickname = widget.customerNickname.trim();
    }
    if (widget.active == oldWidget.active) return;
    if (!widget.active) {
      _poll?.cancel();
      _poll = null;
      return;
    }
    final controller = _controller;
    if (controller == null) {
      unawaited(_init());
    } else {
      _startPolling();
      unawaited(controller.refresh());
    }
  }

  String get _customerLabel {
    final alias = _nickname.trim();
    if (alias.isNotEmpty) return alias;
    final real = widget.customerName.trim();
    return real.isEmpty ? "Customer" : real;
  }

  String get _threadTitle {
    if (!widget.admin) return "Chat with the shop";
    final alias = _nickname.trim();
    if (alias.isNotEmpty) return alias;
    final real = widget.customerName.trim();
    return real.isEmpty ? "Customer chat" : real;
  }

  Future<void> _editNickname() async {
    final uid = (widget.customerUid ?? "").trim();
    if (!widget.admin || uid.isEmpty) return;
    final value = await showCustomerNicknameDialog(
      context,
      customerName: widget.customerName,
      currentNickname: _nickname,
    );
    if (value == null || !mounted) return;
    try {
      final updated = await (widget.backend ?? chatBackend).updateNickname(
        customerUid: uid,
        nickname: value,
      );
      if (mounted) setState(() => _nickname = updated.nickname.trim());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(error))),
        );
      }
    }
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _init() async {
    final user = authService.current.value;
    if (user == null) {
      if (mounted) setState(() => _signedOut = true);
      return;
    }
    final role = widget.admin ? "admin" : "customer";
    final controller = ChatController(
      backend: widget.backend ?? chatBackend,
      store: widget.store ?? chatStore,
      accountUid: user.uid,
      viewerRole: role,
      conversationKey: widget.admin ? (widget.customerUid ?? "") : "self",
      customerUid: widget.admin ? widget.customerUid : null,
      customerName: widget.customerName,
    );
    controller.addListener(_onControllerChanged);
    if (mounted) setState(() => _controller = controller);
    await controller.start();
    if (!mounted || !widget.active) return;
    _startPolling();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _startPolling() {
    _poll?.cancel();
    if (!mounted || !widget.active) return;
    final interval = widget.pollInterval;
    if (interval == null || interval <= Duration.zero) return;
    _poll = Timer.periodic(interval, (_) {
      if (!mounted || !widget.active) return;
      final controller = _controller;
      if (controller != null && !controller.syncing && !controller.flushingOutbox) {
        unawaited(controller.refresh());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.active) {
      unawaited(_controller?.refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _draft.removeListener(_onDraftChanged);
    _draft.dispose();
    _composerFocus.dispose();
    _controller?.removeListener(_onControllerChanged);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.refresh();
  }

  Future<void> _send() async {
    final controller = _controller;
    if (controller == null) return;
    final text = _draft.text;
    if (text.trim().isEmpty) return;
    _draft.clear();
    await controller.send(text);
    if (!mounted) return;
    _composerFocus.requestFocus();
  }

  Future<void> _loadEarlier() async {
    final controller = _controller;
    if (controller == null || _openingOlder) return;
    setState(() => _openingOlder = true);
    await controller.loadEarlier();
    if (mounted) setState(() => _openingOlder = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final theme = widget.admin ? adminChromeThemeFor(palette) : Theme.of(context);
    return Theme(
      data: theme,
      child: Builder(builder: (context) => _buildScaffold(context)),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final controller = _controller;
    final title = _threadTitle;
    final subtitle = widget.admin ? "Private customer conversation" : "Private · Mother India Food Shop";
    final scheme = Theme.of(context).colorScheme;
    final barInk = Theme.of(context).appBarTheme.foregroundColor;

    return Scaffold(
      appBar: ShopTopBar(
        title: title,
        subtitle: controller != null && controller.offline ? "Offline · saved on this phone" : subtitle,
        uppercaseSubtitle: false,
        subtitleColor: barInk?.withValues(alpha: 0.78),
        accentSubtitle: widget.admin,
        actions: [
          if (widget.admin && controller != null)
            IconButton(
              key: const ValueKey("chat-nickname-edit"),
              tooltip: "Edit customer nickname",
              onPressed: _editNickname,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (controller != null && controller.unreadCount > 0)
            Center(
              child: Container(
                key: const ValueKey("chat-unread-chip"),
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.secondary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  "${controller.unreadCount} new",
                  style: TextStyle(
                    color: readableTextOn(scheme.secondary, preferred: scheme.primary),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: "Refresh messages",
            onPressed: _refresh,
            icon: controller != null && (controller.syncing || controller.flushingOutbox)
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: barInk,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(child: _buildBody(context, controller)),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Composer(
                controller: _draft,
                focusNode: _composerFocus,
                enabled: controller != null,
                onSend: _send,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ChatController? controller) {
    if (_signedOut) {
      return const _ChatStateCard(
        icon: Icons.lock_outline_rounded,
        title: "Sign in to view messages",
        body: "Private chats are only available to the signed-in customer or shop admin.",
      );
    }
    if (controller == null || !controller.loadedLocal) {
      return const Center(child: CircularProgressIndicator());
    }

    final messages = controller.messages;
    if (messages.isEmpty) {
      if (controller.syncing) {
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text("Checking for messages…", style: TextStyle(fontSize: 12.5, color: muted)),
            ],
          ),
        );
      }
      if (controller.offline) {
        return _ChatStateCard(
          icon: Icons.cloud_off_rounded,
          title: "Messages are offline",
          body: controller.lastError ?? "The shop is out of reach. Your drafts stay on this phone.",
          action: OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text("Try again"),
          ),
        );
      }
      return _ChatStateCard(
        icon: Icons.forum_outlined,
        title: widget.admin ? "Start the conversation" : "Say hello to the shop",
        body: widget.admin
            ? "Send ${_nickname.trim().isNotEmpty ? _nickname.trim() : (widget.customerName.trim().isEmpty ? "this customer" : widget.customerName.trim())} a private message. They will see it in their app."
            : "Ask about today's menu, a preorder or pickup. Only you and Mother India Food Shop can read this thread.",
      );
    }

    final items = _buildItems(context, controller);
    return Column(
      children: [
        if (controller.offline)
          _OfflineBanner(
            hasSavedMessages: true,
            message: controller.lastError,
            onRetry: _refresh,
          ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: items.reversed.toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildItems(BuildContext context, ChatController controller) {
    final items = <Widget>[];
    final messages = controller.messages;
    if (controller.hasEarlier) {
      items.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Center(
            child: TextButton.icon(
              key: const ValueKey("chat-load-earlier"),
              onPressed: _openingOlder || controller.loadingEarlier ? null : _loadEarlier,
              icon: _openingOlder || controller.loadingEarlier
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.history_rounded, size: 17),
              label: const Text("Load earlier messages"),
            ),
          ),
        ),
      );
    }
    DateTime? lastDay;
    for (final message in messages) {
      final local = message.createdAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (lastDay == null || day != lastDay) {
        items.add(_DaySeparator(day: day));
        lastDay = day;
      }
      items.add(
        _MessageBubble(
          message: message,
          viewerRole: controller.viewerRole,
          otherName: widget.admin ? _customerLabel : "Mother India Food Shop",
          onRetry: message.failed
              ? () {
                  unawaited(controller.retryOutbox());
                }
              : null,
        ),
      );
    }
    return items;
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final Future<void> Function() onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: paper,
        border: Border(top: BorderSide(color: line.withValues(alpha: 0.9))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey("chat-input"),
                    controller: controller,
                    focusNode: focusNode,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 4000,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    style: const TextStyle(color: ink, fontSize: 14.5),
                    decoration: InputDecoration(
                      counterText: "",
                      hintText: "Write a message…",
                      hintStyle: const TextStyle(color: muted, fontSize: 14),
                      filled: true,
                      fillColor: cream,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: const BorderSide(color: line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: const BorderSide(color: line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(color: scheme.primary, width: 1.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final canSend = enabled && value.text.trim().isNotEmpty;
                    return IconButton.filled(
                      key: const ValueKey("chat-send"),
                      tooltip: "Send message",
                      onPressed: canSend ? onSend : null,
                      style: IconButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        disabledBackgroundColor: line,
                        disabledForegroundColor: muted,
                        minimumSize: const Size(44, 44),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 19),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.viewerRole,
    required this.otherName,
    this.onRetry,
  });

  final ChatMessage message;
  final String viewerRole;
  final String otherName;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final own = message.senderRole == viewerRole;
    final bubbleColor = own ? scheme.primary : paper;
    final textColor = own ? scheme.onPrimary : ink;
    final secondary = own ? scheme.onPrimary.withValues(alpha: 0.78) : muted;
    final local = message.createdAt.toLocal();
    final time = DateFormat("h:mm a").format(local);
    final status = own
        ? message.pending
            ? (message.failed ? "Not sent" : "Sending…")
            : message.readAt != null
                ? "Read"
                : "Sent"
        : message.readAt == null
            ? "New"
            : "";
    final secondaryStyle = TextStyle(color: secondary, fontSize: 10.5, fontWeight: FontWeight.w600);
    final radius = BorderRadius.only(
      topLeft: Radius.circular(own ? 18 : 5),
      topRight: Radius.circular(own ? 5 : 18),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );

    final meta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(time, style: secondaryStyle),
        if (status.isNotEmpty) ...[
          Text(" · ", style: secondaryStyle),
          if (message.failed && onRetry != null)
            GestureDetector(
              key: ValueKey("chat-retry-${message.id}"),
              onTap: onRetry,
              child: Text(
                "Not sent · Tap to retry",
                style: TextStyle(
                  color: own ? scheme.onPrimary : surfaceError(context),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  decoration: TextDecoration.underline,
                ),
              ),
            )
          else
            Text(status, style: secondaryStyle),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: own ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!own)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(otherName, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ),
          Row(
            mainAxisAlignment: own ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Flexible(
                child: Container(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                  padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: radius,
                    border: own ? null : Border.all(color: line),
                    boxShadow: [
                      BoxShadow(
                        color: ink.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(message.body, style: TextStyle(color: textColor, fontSize: 14.5, height: 1.35)),
                      const SizedBox(height: 4),
                      meta,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.day});

  final DateTime day;

  String _label() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return "Today";
    if (diff == 1) return "Yesterday";
    return DateFormat("d MMM yyyy").format(day);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: paper.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: line),
          ),
          child: Text(_label(), style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.hasSavedMessages, required this.onRetry, this.message});

  final bool hasSavedMessages;
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey("chat-offline-banner"),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      color: scheme.secondary.withValues(alpha: 0.18),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 17, color: scheme.onSurface),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hasSavedMessages ? (message == null || message!.isEmpty ? "Offline. Showing messages saved on this phone." : "Offline. Showing saved messages.") : "Offline.",
              style: TextStyle(color: scheme.onSurface, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: surfaceAccent(context), minimumSize: const Size(0, 36)),
            child: const Text("Retry"),
          ),
        ],
      ),
    );
  }
}

class _ChatStateCard extends StatelessWidget {
  const _ChatStateCard({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final accent = surfaceAccent(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(22), border: Border.all(color: line)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(icon, color: accent, size: 26),
                ),
                const SizedBox(height: 14),
                Text(title, textAlign: TextAlign.center, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(body, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12.5, height: 1.45)),
                if (action != null) ...[const SizedBox(height: 16), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks the admin for a private nickname for this customer. Returns null when
/// cancelled, or the trimmed text (an empty string removes the nickname).
Future<String?> showCustomerNicknameDialog(
  BuildContext context, {
  required String customerName,
  String currentNickname = "",
}) {
  var value = currentNickname;
  final real = customerName.trim();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text("Customer nickname"),
      content: TextFormField(
        key: const ValueKey("chat-nickname-field"),
        initialValue: currentNickname,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        onChanged: (text) => value = text,
        onFieldSubmitted: (_) => Navigator.of(context).pop(value.trim()),
        decoration: InputDecoration(
          labelText: "Nickname",
          hintText: real.isEmpty ? "e.g. Anand" : real,
          helperText: "Only admins see this. Leave blank to remove it.",
          helperMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey("chat-nickname-cancel"),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text("Cancel"),
        ),
        FilledButton(
          key: const ValueKey("chat-nickname-save"),
          onPressed: () => Navigator.of(context).pop(value.trim()),
          child: const Text("Save"),
        ),
      ],
    ),
  );
}
