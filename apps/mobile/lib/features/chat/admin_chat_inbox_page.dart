import "dart:async";

import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/chat.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/theme.dart";
import "chat_page.dart";

/// Admin inbox: one row per customer conversation with the latest message
/// preview and unread count. Starting a brand new conversation happens from
/// Customers → select a customer → Chat.
class AdminChatInboxPage extends StatefulWidget {
  const AdminChatInboxPage({
    super.key,
    this.backend,
    this.store,
    this.embedded = false,
    this.active = true,
  });

  final ChatBackend? backend;
  final ChatStore? store;

  /// True when hosted inside the admin shell's tab stack; skips the nested
  /// Scaffold so the shell keeps one command bar and floating navigation.
  final bool embedded;

  /// False while another admin destination is selected, so a hidden inbox
  /// does not poll until the Chat tab is opened.
  final bool active;

  @override
  State<AdminChatInboxPage> createState() => _AdminChatInboxPageState();
}

class _AdminChatInboxPageState extends State<AdminChatInboxPage> {
  List<ChatConversationSummary> _conversations = const [];
  bool _loading = true;
  String? _error;
  Timer? _poll;

  ChatBackend get _backend => widget.backend ?? chatBackend;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _load();
      _startPolling();
    }
  }

  @override
  void didUpdateWidget(covariant AdminChatInboxPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      _load(silent: _conversations.isNotEmpty);
      _startPolling();
    } else {
      _poll?.cancel();
      _poll = null;
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && widget.active && !_loading) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!widget.active) return;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await _backend.fetchInbox();
      if (!mounted) return;
      setState(() {
        _conversations = rows;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _open(ChatConversationSummary conversation) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          admin: true,
          customerUid: conversation.customerUid,
          customerName: conversation.customerName,
          customerNickname: conversation.nickname,
          backend: widget.backend,
          store: widget.store,
        ),
      ),
    );
    if (mounted) await _load(silent: true);
  }

  Future<void> _editNickname(ChatConversationSummary conversation) async {
    final value = await showCustomerNicknameDialog(
      context,
      customerName: conversation.customerName,
      currentNickname: conversation.nickname,
    );
    if (value == null || !mounted) return;
    try {
      final updated = await _backend.updateNickname(
        customerUid: conversation.customerUid,
        nickname: value,
      );
      if (!mounted) return;
      setState(() {
        _conversations = [
          for (final row in _conversations)
            if (row.customerUid == updated.customerUid) updated else row,
        ];
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = surfaceAccent(context);
    final body = _buildBody(context, accent);
    if (widget.embedded) return body;
    return Scaffold(body: body);
  }

  Widget _buildBody(BuildContext context, Color accent) {
    if (_loading && _conversations.isEmpty) {
      return Center(child: CircularProgressIndicator(color: accent));
    }
    if (_error != null && _conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_rounded, color: accent, size: 32),
                  const SizedBox(height: 10),
                  const Text("Messages unavailable", style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(_error ?? "Could not load conversations.", textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12.5)),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () => _load(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text("Try again"),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (_conversations.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(24, 24, 24, widget.embedded ? floatingNavClearance(context) : 24),
          children: [
            const SizedBox(height: 60),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                        child: Icon(Icons.forum_outlined, color: accent, size: 26),
                      ),
                      const SizedBox(height: 12),
                      const Text("No conversations yet", style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      const Text(
                        "Open Customers, choose any registered customer and tap Chat to start a private conversation. Customer messages also appear here.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 12.5, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 10, 16, widget.embedded ? floatingNavClearance(context) : 28),
            itemCount: _conversations.length + (_error != null ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == 0 && _error != null) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text("Could not refresh. Showing saved list.", style: TextStyle(color: surfaceError(context), fontSize: 11.5)),
                );
              }
              final conversation = _conversations[index - (_error != null ? 1 : 0)];
              return _ConversationTile(
                conversation: conversation,
                onTap: () => _open(conversation),
                onEditNickname: () => _editNickname(conversation),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.onTap,
    required this.onEditNickname,
  });

  final ChatConversationSummary conversation;
  final VoidCallback onTap;
  final VoidCallback onEditNickname;

  String _timeLabel() {
    final at = conversation.lastMessageAt;
    if (at == null) return "";
    final now = DateTime.now();
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    return DateFormat(sameDay ? "h:mm a" : "d MMM").format(at);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final realName = conversation.customerName.trim().isEmpty ? "Unnamed customer" : conversation.customerName.trim();
    final nickname = conversation.nickname.trim();
    final name = nickname.isEmpty ? realName : nickname;
    final unread = conversation.unreadCount;
    final preview = conversation.lastMessage.trim().isEmpty ? "No messages yet" : conversation.lastMessage.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: unread > 0 ? scheme.primary.withValues(alpha: 0.4) : line)),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          key: ValueKey("chat-inbox-${conversation.customerUid}"),
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          leading: Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: scheme.primary.withValues(alpha: 0.12),
                child: Text(
                  initialsOf(name),
                  style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
              if (!conversation.customerActive)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: marigold, shape: BoxShape.circle, border: Border.all(color: paper, width: 1.5)),
                  ),
                ),
            ],
          ),
          title: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    if (nickname.isNotEmpty)
                      Text(
                        realName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
              if (unread > 0)
                Container(
                  key: ValueKey("chat-inbox-unread-${conversation.customerUid}"),
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    unread > 99 ? "99+" : "$unread",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onPrimary, fontSize: 10, fontWeight: FontWeight.w800, height: 1.2),
                  ),
                )
              else
                Text(_timeLabel(), style: const TextStyle(color: muted, fontSize: 10.5)),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: unread > 0 ? ink : muted,
                      fontSize: 12,
                      fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (unread > 0 && _timeLabel().isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(_timeLabel(), style: const TextStyle(color: muted, fontSize: 10.5)),
                ],
              ],
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: ValueKey("chat-inbox-nickname-${conversation.customerUid}"),
                tooltip: nickname.isEmpty ? "Add customer nickname" : "Edit customer nickname",
                onPressed: onEditNickname,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 19, color: muted),
              ),
              const Icon(Icons.chevron_right_rounded, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
