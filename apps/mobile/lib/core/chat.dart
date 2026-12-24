import "dart:async";
import "dart:convert";
import "dart:math";

import "package:flutter/foundation.dart";
import "package:shared_preferences/shared_preferences.dart";

import "api_client.dart";

/// One private chat message. `pending` / `failed` are local-only delivery
/// state; server payloads never carry them.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderUid,
    required this.senderRole,
    required this.body,
    required this.createdAt,
    this.readAt,
    this.pending = false,
    this.failed = false,
  });

  final String id;
  final String conversationId;
  final String senderUid;

  /// `customer` or `admin`, always assigned by the server for synced rows.
  final String senderRole;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;

  /// Still sitting in the local outbox waiting for the server to accept it.
  final bool pending;

  /// At least one outbox delivery attempt failed; retry stays available.
  final bool failed;

  bool get fromAdmin => senderRole == "admin";

  static String? _string(Object? value) => value is String && value.isNotEmpty ? value : null;
  static DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value) : null;

  factory ChatMessage.fromMap(Map<String, dynamic> map, {String fallbackConversationId = ""}) {
    final createdAt = _date(map["createdAt"]) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return ChatMessage(
      id: _string(map["id"]) ?? "",
      conversationId: _string(map["conversationId"]) ?? fallbackConversationId,
      senderUid: _string(map["senderUid"]) ?? "",
      senderRole: map["senderRole"] == "admin" ? "admin" : "customer",
      body: map["body"] as String? ?? "",
      createdAt: createdAt.toUtc(),
      readAt: _date(map["readAt"])?.toUtc(),
      pending: map["pending"] == true,
      failed: map["failed"] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        "id": id,
        "conversationId": conversationId,
        "senderUid": senderUid,
        "senderRole": senderRole,
        "body": body,
        "createdAt": createdAt.toUtc().toIso8601String(),
        "readAt": readAt?.toUtc().toIso8601String(),
        if (pending) "pending": true,
        if (failed) "failed": true,
      };

  ChatMessage copyWith({
    DateTime? readAt,
    bool clearReadAt = false,
    bool? pending,
    bool? failed,
    String? senderRole,
    DateTime? createdAt,
  }) =>
      ChatMessage(
        id: id,
        conversationId: conversationId,
        senderUid: senderUid,
        senderRole: senderRole ?? this.senderRole,
        body: body,
        createdAt: createdAt ?? this.createdAt,
        readAt: clearReadAt ? null : (readAt ?? this.readAt),
        pending: pending ?? this.pending,
        failed: failed ?? this.failed,
      );
}

class ChatOutboxEntry {
  const ChatOutboxEntry({
    required this.id,
    required this.body,
    required this.createdAt,
    this.attempts = 0,
    this.lastError = "",
  });

  final String id;
  final String body;
  final DateTime createdAt;
  final int attempts;
  final String lastError;

  factory ChatOutboxEntry.fromMap(Map<String, dynamic> map) => ChatOutboxEntry(
        id: map["id"] as String? ?? "",
        body: map["body"] as String? ?? "",
        createdAt: DateTime.tryParse(map["createdAt"] as String? ?? "")?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        attempts: (map["attempts"] as num?)?.toInt() ?? 0,
        lastError: map["lastError"] as String? ?? "",
      );

  Map<String, dynamic> toMap() => {
        "id": id,
        "body": body,
        "createdAt": createdAt.toUtc().toIso8601String(),
        "attempts": attempts,
        "lastError": lastError,
      };

  ChatOutboxEntry copyWith({int? attempts, String? lastError}) => ChatOutboxEntry(
        id: id,
        body: body,
        createdAt: createdAt,
        attempts: attempts ?? this.attempts,
        lastError: lastError ?? this.lastError,
      );
}

class ChatConversationSummary {
  const ChatConversationSummary({
    required this.customerUid,
    required this.customerName,
    required this.customerPhone,
    required this.unreadCount,
    required this.lastMessage,
    this.nickname = "",
    this.lastMessageAt,
    this.updatedAt,
    this.customerActive = true,
  });

  final String customerUid;
  final String customerName;
  final String customerPhone;
  final int unreadCount;
  final String lastMessage;

  /// Admin-only label for this customer, shared by the admin inbox and thread.
  final String nickname;
  final DateTime? lastMessageAt;
  final DateTime? updatedAt;
  final bool customerActive;

  /// The nickname when an admin has set one, otherwise the real customer name.
  String get displayName {
    final alias = nickname.trim();
    if (alias.isNotEmpty) return alias;
    final real = customerName.trim();
    return real.isEmpty ? "Unnamed customer" : real;
  }

  factory ChatConversationSummary.fromMap(Map<String, dynamic> map) => ChatConversationSummary(
        customerUid: map["customerUid"] as String? ?? map["id"] as String? ?? "",
        customerName: map["customerName"] as String? ?? "",
        customerPhone: map["customerPhone"] as String? ?? "",
        unreadCount: (map["unreadCount"] as num?)?.toInt() ?? 0,
        lastMessage: map["lastMessage"] as String? ?? "",
        nickname: (map["nickname"] as String? ?? "").trim(),
        lastMessageAt: DateTime.tryParse(map["lastMessageAt"] as String? ?? "")?.toLocal(),
        updatedAt: DateTime.tryParse(map["updatedAt"] as String? ?? "")?.toLocal(),
        customerActive: map["customerActive"] as bool? ?? true,
      );
}

class ChatThreadPage {
  const ChatThreadPage({
    required this.messages,
    required this.nextCursor,
    required this.syncCursor,
    required this.hasMore,
    this.conversation,
  });

  final List<ChatMessage> messages;
  final String? nextCursor;
  final String? syncCursor;
  final bool hasMore;
  final ChatConversationSummary? conversation;
}

/// Backend boundary for chat. Widget tests substitute an in-memory fake; the
/// production implementation talks only to the authenticated API.
abstract class ChatBackend {
  Future<ChatThreadPage> fetchThread({
    required String role,
    String? customerUid,
    String? after,
    String? before,
    int limit = 50,
  });

  Future<ChatMessage> sendMessage({
    required String role,
    String? customerUid,
    required String id,
    required String body,
  });

  Future<int> acknowledge({required String role, String? customerUid, required List<String> ids});

  Future<int> markRead({required String role, String? customerUid});

  Future<List<ChatConversationSummary>> fetchInbox();

  Future<ChatConversationSummary> updateNickname({
    required String customerUid,
    required String nickname,
  });
}

class ApiChatBackend implements ChatBackend {
  String _base(String role, String? customerUid) {
    if (role == "admin") {
      final uid = (customerUid ?? "").trim();
      if (uid.isEmpty) throw ArgumentError("customerUid is required for admin chat");
      return "/admin/chat/${Uri.encodeComponent(uid)}";
    }
    return "/chat";
  }

  @override
  Future<ChatThreadPage> fetchThread({
    required String role,
    String? customerUid,
    String? after,
    String? before,
    int limit = 50,
  }) async {
    final base = _base(role, customerUid);
    final params = <String>["limit=$limit"];
    if (after != null && after.isNotEmpty) params.add("after=${Uri.encodeQueryComponent(after)}");
    if (before != null && before.isNotEmpty) params.add("before=${Uri.encodeQueryComponent(before)}");
    final response = await apiClient.get("$base?${params.join("&")}");
    final conversation = response["conversation"];
    final conversationId = conversation is Map ? (conversation["customerUid"] as String? ?? conversation["id"] as String? ?? "") : "";
    final messages = ((response["messages"] as List?) ?? const [])
        .whereType<Map>()
        .map((row) => ChatMessage.fromMap(row.cast<String, dynamic>(), fallbackConversationId: conversationId))
        .toList();
    return ChatThreadPage(
      messages: messages,
      nextCursor: response["nextCursor"] is String && (response["nextCursor"] as String).isNotEmpty ? response["nextCursor"] as String : null,
      syncCursor: response["syncCursor"] is String && (response["syncCursor"] as String).isNotEmpty ? response["syncCursor"] as String : null,
      hasMore: response["hasMore"] == true,
      conversation: conversation is Map ? ChatConversationSummary.fromMap(conversation.cast<String, dynamic>()) : null,
    );
  }

  @override
  Future<ChatMessage> sendMessage({
    required String role,
    String? customerUid,
    required String id,
    required String body,
  }) async {
    final base = _base(role, customerUid);
    final response = await apiClient.post("$base/messages", {"id": id, "body": body});
    final message = response["message"];
    if (message is! Map) throw StateError("Invalid chat message response");
    return ChatMessage.fromMap(message.cast<String, dynamic>(), fallbackConversationId: customerUid ?? "");
  }

  @override
  Future<int> acknowledge({required String role, String? customerUid, required List<String> ids}) async {
    if (ids.isEmpty) return 0;
    final base = _base(role, customerUid);
    final response = await apiClient.post("$base/ack", {"ids": ids});
    return (response["acknowledged"] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> markRead({required String role, String? customerUid}) async {
    final base = _base(role, customerUid);
    final response = await apiClient.post("$base/read", {});
    return (response["marked"] as num?)?.toInt() ?? 0;
  }

  @override
  Future<List<ChatConversationSummary>> fetchInbox() async {
    final response = await apiClient.get("/admin/chat");
    return ((response["conversations"] as List?) ?? const [])
        .whereType<Map>()
        .map((row) => ChatConversationSummary.fromMap(row.cast<String, dynamic>()))
        .where((row) => row.customerUid.isNotEmpty)
        .toList();
  }

  @override
  Future<ChatConversationSummary> updateNickname({
    required String customerUid,
    required String nickname,
  }) async {
    final uid = customerUid.trim();
    if (uid.isEmpty) throw ArgumentError("customerUid is required for admin chat");
    final response = await apiClient.patch(
      "/admin/chat/${Uri.encodeComponent(uid)}/nickname",
      {"nickname": nickname.trim()},
    );
    final conversation = response["conversation"];
    if (conversation is! Map) throw StateError("Invalid chat conversation response");
    return ChatConversationSummary.fromMap(conversation.cast<String, dynamic>());
  }
}

final chatBackend = ApiChatBackend();
final chatStore = ChatStore();

/// App-private durable chat storage keyed by signed-in account, role and
/// conversation. It lives in SharedPreferences (Android app sandbox) so no
/// message body is ever written to logs. Sign-out and account/role changes
/// purge every chat key.
class ChatStore {
  static const prefix = "mi.chat.v1.";

  String keyFor({required String accountUid, required String role, required String conversationId}) {
    final account = Uri.encodeComponent(accountUid);
    final safeRole = role == "admin" ? "admin" : "customer";
    final conversation = Uri.encodeComponent(conversationId);
    return "$prefix$account.$safeRole.$conversation";
  }

  Future<LocalChatThread> load({
    required String accountUid,
    required String role,
    required String conversationId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(keyFor(accountUid: accountUid, role: role, conversationId: conversationId));
      if (raw == null || raw.isEmpty) return LocalChatThread.empty();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return LocalChatThread.empty();
      return LocalChatThread.fromMap(decoded.cast<String, dynamic>());
    } catch (_) {
      // Corrupt or unreadable local state starts clean; the server relay still
      // has undelivered history. Never surface raw stored data.
      return LocalChatThread.empty();
    }
  }

  Future<void> save({
    required String accountUid,
    required String role,
    required String conversationId,
    required LocalChatThread thread,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      keyFor(accountUid: accountUid, role: role, conversationId: conversationId),
      jsonEncode(thread.toMap()),
    );
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((key) => key.startsWith(prefix)).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }
}

class LocalChatThread {
  const LocalChatThread({
    this.messages = const [],
    this.outbox = const [],
    this.syncCursor,
    this.nextCursor,
    this.pendingAckIds = const [],
  });

  final List<ChatMessage> messages;
  final List<ChatOutboxEntry> outbox;
  final String? syncCursor;
  final String? nextCursor;
  final List<String> pendingAckIds;

  static LocalChatThread empty() => const LocalChatThread();

  factory LocalChatThread.fromMap(Map<String, dynamic> map) => LocalChatThread(
        messages: ((map["messages"] as List?) ?? const [])
            .whereType<Map>()
            .map((row) => ChatMessage.fromMap(row.cast<String, dynamic>()))
            .where((message) => message.id.isNotEmpty)
            .toList(),
        outbox: ((map["outbox"] as List?) ?? const [])
            .whereType<Map>()
            .map((row) => ChatOutboxEntry.fromMap(row.cast<String, dynamic>()))
            .where((entry) => entry.id.isNotEmpty)
            .toList(),
        syncCursor: map["syncCursor"] is String && (map["syncCursor"] as String).isNotEmpty ? map["syncCursor"] as String : null,
        nextCursor: map["nextCursor"] is String && (map["nextCursor"] as String).isNotEmpty ? map["nextCursor"] as String : null,
        pendingAckIds: ((map["pendingAckIds"] as List?) ?? const []).whereType<String>().toList(),
      );

  Map<String, dynamic> toMap() => {
        "messages": messages.map((message) => message.toMap()).toList(),
        "outbox": outbox.map((entry) => entry.toMap()).toList(),
        "syncCursor": syncCursor,
        "nextCursor": nextCursor,
        "pendingAckIds": pendingAckIds,
      };
}

String newChatMessageId() {
  final random = Random.secure();
  final buffer = StringBuffer("msg-");
  for (var i = 0; i < 16; i += 1) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, "0"));
  }
  return buffer.toString();
}

/// State holder for one thread. Local history loads before any network call;
/// every server row is saved locally before it is acknowledged; the outbox
/// retries the same stable message id so a retry can never duplicate a message.
class ChatController extends ChangeNotifier {
  ChatController({
    required this.backend,
    required this.store,
    required this.accountUid,
    required this.viewerRole,
    required this.conversationKey,
    this.customerUid,
    this.customerName = "",
  });

  final ChatBackend backend;
  final ChatStore store;

  /// Authenticated identity (Firebase uid) used to partition local storage.
  final String accountUid;

  /// `customer` or `admin`.
  final String viewerRole;

  /// Local storage partition: `self` for a customer's own thread, or the
  /// customer's D1 uid for an admin-opened thread.
  final String conversationKey;
  final String? customerUid;
  final String customerName;

  final List<ChatMessage> _messages = [];
  final List<ChatOutboxEntry> _outbox = [];
  final List<String> _pendingAckIds = [];
  String? _syncCursor;
  String? _nextCursor;

  bool _loadedLocal = false;
  bool _syncing = false;
  bool _flushingOutbox = false;
  bool _loadingEarlier = false;
  bool _offline = false;
  bool _disposed = false;
  String? _lastError;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<ChatOutboxEntry> get outbox => List.unmodifiable(_outbox);
  bool get loadedLocal => _loadedLocal;
  bool get syncing => _syncing;
  bool get flushingOutbox => _flushingOutbox;
  bool get loadingEarlier => _loadingEarlier;
  bool get offline => _offline;
  String? get lastError => _lastError;
  String? get nextCursor => _nextCursor;

  int get pendingCount => _outbox.length;
  bool get hasEarlier => _nextCursor != null;

  /// Incoming messages the shop/customer hasn't read yet on this device.
  int get unreadCount => _messages.where((m) => m.senderRole != viewerRole && !m.pending && m.readAt == null).length;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String _errorText(Object error) => apiErrorMessage(error);

  Future<void> start() async {
    await _loadLocal();
    await refresh();
  }

  Future<void> _loadLocal() async {
    final stored = await store.load(accountUid: accountUid, role: viewerRole, conversationId: conversationKey);
    _messages
      ..clear()
      ..addAll(stored.messages);
    _outbox
      ..clear()
      ..addAll(stored.outbox);
    _pendingAckIds
      ..clear()
      ..addAll(stored.pendingAckIds);
    _syncCursor = stored.syncCursor;
    _nextCursor = stored.nextCursor;
    _reconcileOutbox();
    _sortMessages();
    _loadedLocal = true;
    _notify();
  }

  void _reconcileOutbox() {
    final outboxIds = _outbox.map((entry) => entry.id).toSet();
    for (var i = 0; i < _messages.length; i += 1) {
      final message = _messages[i];
      final pending = outboxIds.contains(message.id);
      final entry = pending ? _outbox.firstWhere((candidate) => candidate.id == message.id) : null;
      final failed = entry != null && entry.attempts > 0 && entry.lastError.isNotEmpty;
      if (message.pending != pending || message.failed != failed) {
        _messages[i] = message.copyWith(pending: pending, failed: failed);
      }
    }
  }

  void _sortMessages() {
    _messages.sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      if (byTime != 0) return byTime;
      return a.id.compareTo(b.id);
    });
  }

  LocalChatThread _snapshot() => LocalChatThread(
        messages: List<ChatMessage>.of(_messages),
        outbox: List<ChatOutboxEntry>.of(_outbox),
        syncCursor: _syncCursor,
        nextCursor: _nextCursor,
        pendingAckIds: List<String>.of(_pendingAckIds),
      );

  Future<void> _persist() async {
    await store.save(
      accountUid: accountUid,
      role: viewerRole,
      conversationId: conversationKey,
      thread: _snapshot(),
    );
  }

  Future<void> refresh() async {
    await sync();
    await flushOutbox();
    _notify();
  }

  Future<void> sync() async {
    if (_syncing) return;
    _syncing = true;
    _notify();
    try {
      var cursor = _syncCursor;
      var loop = 0;
      while (loop < 10) {
        loop += 1;
        final page = await backend.fetchThread(
          role: viewerRole,
          customerUid: viewerRole == "admin" ? customerUid : null,
          after: cursor,
          limit: 50,
        );
        for (final message in page.messages) {
          final known = _messages.any((existing) => existing.id == message.id);
          _mergeServerMessage(message);
          // Acknowledge only rows this device did not already have saved.
          if (!known && !_pendingAckIds.contains(message.id)) _pendingAckIds.add(message.id);
        }
        if (page.nextCursor != null) _nextCursor = page.nextCursor;
        if (page.syncCursor != null) cursor = page.syncCursor;
        _syncCursor = cursor;
        // Save local history before acknowledging delivery to the server.
        _sortMessages();
        _reconcileOutbox();
        await _persist();
        _offline = false;
        _lastError = null;
        _notify();
        if (!page.hasMore || cursor == null) break;
      }
      await _sendPendingAcks();
      await _markReadIfNeeded();
    } catch (error) {
      _offline = true;
      _lastError = _errorText(error);
      _notify();
    } finally {
      _syncing = false;
      _notify();
    }
  }

  void _mergeServerMessage(ChatMessage incoming) {
    final index = _messages.indexWhere((message) => message.id == incoming.id);
    if (index == -1) {
      _messages.add(incoming.copyWith(pending: false, failed: false));
    } else {
      final existing = _messages[index];
      _messages[index] = incoming.copyWith(
        readAt: incoming.readAt ?? existing.readAt,
        pending: false,
        failed: false,
      );
    }
    _outbox.removeWhere((entry) => entry.id == incoming.id);
    _pendingAckIds.remove(incoming.id);
  }

  Future<void> _sendPendingAcks() async {
    if (_pendingAckIds.isEmpty) return;
    final ids = List<String>.of(_pendingAckIds);
    try {
      await backend.acknowledge(
        role: viewerRole,
        customerUid: viewerRole == "admin" ? customerUid : null,
        ids: ids,
      );
      _pendingAckIds.removeWhere(ids.contains);
      await _persist();
    } catch (_) {
      // Keep the ids for the next sync; the local copy is already durable.
    }
  }

  Future<void> _markReadIfNeeded() async {
    final unreadIndexes = <int>[];
    for (var i = 0; i < _messages.length; i += 1) {
      final message = _messages[i];
      if (message.senderRole != viewerRole && !message.pending && message.readAt == null) {
        unreadIndexes.add(i);
      }
    }
    if (unreadIndexes.isEmpty) {
      // Also retry acknowledging already-read messages after an earlier ack
      // failure without requiring new incoming messages.
      return;
    }
    final markedAt = DateTime.now().toUtc();
    try {
      await backend.markRead(role: viewerRole, customerUid: viewerRole == "admin" ? customerUid : null);
      for (final index in unreadIndexes) {
        if (index < _messages.length) {
          _messages[index] = _messages[index].copyWith(readAt: markedAt);
        }
      }
      await _persist();
      _notify();
    } catch (_) {
      // Leave unread so the next open/refresh retries; never fake read state.
    }
  }

  Future<void> loadEarlier() async {
    if (_loadingEarlier || _nextCursor == null) return;
    _loadingEarlier = true;
    _notify();
    try {
      final page = await backend.fetchThread(
        role: viewerRole,
        customerUid: viewerRole == "admin" ? customerUid : null,
        before: _nextCursor,
        limit: 50,
      );
      for (final message in page.messages) {
        final known = _messages.any((existing) => existing.id == message.id);
        _mergeServerMessage(message);
        if (!known && !_pendingAckIds.contains(message.id)) _pendingAckIds.add(message.id);
      }
      _nextCursor = page.nextCursor;
      _sortMessages();
      _reconcileOutbox();
      await _persist();
      await _sendPendingAcks();
      _offline = false;
      _lastError = null;
    } catch (error) {
      _offline = true;
      _lastError = _errorText(error);
    } finally {
      _loadingEarlier = false;
      _notify();
    }
  }

  /// Queue a message durably, then try to deliver it. Returns false only for
  /// an empty draft; delivery failures stay in the outbox for retry.
  Future<bool> send(String raw) async {
    final body = raw.trim();
    if (body.isEmpty) return false;
    final now = DateTime.now().toUtc();
    final id = newChatMessageId();
    final pending = ChatMessage(
      id: id,
      conversationId: conversationKey,
      senderUid: accountUid,
      senderRole: viewerRole,
      body: body,
      createdAt: now,
      pending: true,
    );
    _messages.add(pending);
    _outbox.add(ChatOutboxEntry(id: id, body: body, createdAt: now));
    _sortMessages();
    _notify();
    // Durable local write completes before any network delivery attempt.
    await _persist();
    await flushOutbox();
    return true;
  }

  Future<void> retryOutbox() => flushOutbox();

  Future<void> flushOutbox() async {
    if (_flushingOutbox || _outbox.isEmpty) return;
    _flushingOutbox = true;
    _notify();
    try {
      while (_outbox.isNotEmpty && !_disposed) {
        final entry = _outbox.first;
        try {
          final saved = await backend.sendMessage(
            role: viewerRole,
            customerUid: viewerRole == "admin" ? customerUid : null,
            id: entry.id,
            body: entry.body,
          );
          _outbox.removeWhere((item) => item.id == entry.id);
          _mergeServerMessage(saved);
          _sortMessages();
          _reconcileOutbox();
          await _persist();
          _offline = false;
          _lastError = null;
          _notify();
        } catch (error) {
          final index = _outbox.indexWhere((item) => item.id == entry.id);
          if (index != -1) {
            _outbox[index] = entry.copyWith(attempts: entry.attempts + 1, lastError: _errorText(error));
          }
          _reconcileOutbox();
          await _persist();
          _offline = true;
          _lastError = _errorText(error);
          _notify();
          break;
        }
      }
    } finally {
      _flushingOutbox = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
