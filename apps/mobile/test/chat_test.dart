import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/chat.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/chat/admin_chat_inbox_page.dart";
import "package:mother_india_mobile/features/chat/chat_page.dart";
import "package:shared_preferences/shared_preferences.dart";

ChatMessage _message(
  String id,
  String body, {
  String role = "customer",
  String conversationId = "self",
  String senderUid = "customer-a",
  DateTime? createdAt,
  DateTime? readAt,
}) {
  return ChatMessage(
    id: id,
    conversationId: conversationId,
    senderUid: senderUid,
    senderRole: role,
    body: body,
    createdAt: (createdAt ?? DateTime.utc(2026, 12, 20, 10)).toUtc(),
    readAt: readAt?.toUtc(),
  );
}

class FakeChatBackend implements ChatBackend {
  FakeChatBackend({this.store});

  final ChatStore? store;
  final Map<String, ChatMessage> server = {};
  final List<String> sendAttempts = [];
  final List<String> acknowledged = [];
  int fetchCalls = 0;
  int markReadCalls = 0;
  bool fetchFail = false;
  bool sendFail = false;
  bool Function(List<String> ids)? onAck;
  final List<ChatConversationSummary> inbox = [];

  @override
  Future<ChatThreadPage> fetchThread({
    required String role,
    String? customerUid,
    String? after,
    String? before,
    int limit = 50,
  }) async {
    fetchCalls += 1;
    if (fetchFail) throw Exception("offline");
    final sorted = server.values.toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    var rows = sorted;
    if (after != null) {
      final index = sorted.indexWhere((m) => m.id == after);
      rows = index == -1 ? sorted : sorted.sublist(index + 1);
    }
    return ChatThreadPage(
      messages: rows,
      nextCursor: null,
      syncCursor: rows.isEmpty ? null : rows.last.id,
      hasMore: false,
    );
  }

  @override
  Future<ChatMessage> sendMessage({
    required String role,
    String? customerUid,
    required String id,
    required String body,
  }) async {
    sendAttempts.add(id);
    if (sendFail) throw Exception("offline");
    final existing = server[id];
    if (existing != null) return existing;
    final message = ChatMessage(
      id: id,
      conversationId: role == "admin" ? (customerUid ?? "") : "self",
      senderUid: role == "admin" ? "admin-uid" : "customer-a",
      senderRole: role,
      body: body.trim(),
      createdAt: DateTime.utc(2026, 12, 20, 11).add(Duration(milliseconds: server.length)),
    );
    server[id] = message;
    return message;
  }

  @override
  Future<int> acknowledge({required String role, String? customerUid, required List<String> ids}) async {
    var present = 0;
    if (store != null) {
      final thread = await store!.load(accountUid: "account-a", role: role, conversationId: "self");
      present = thread.messages.where((m) => ids.contains(m.id)).length;
    } else {
      present = ids.length;
    }
    onAck?.call(ids);
    if (present != ids.length) throw StateError("acked before local save");
    acknowledged.addAll(ids);
    return ids.length;
  }

  @override
  Future<int> markRead({required String role, String? customerUid}) async {
    markReadCalls += 1;
    return 1;
  }

  @override
  Future<List<ChatConversationSummary>> fetchInbox() async {
    if (fetchFail) throw Exception("offline");
    return List.of(inbox);
  }

  @override
  Future<ChatConversationSummary> updateNickname({
    required String customerUid,
    required String nickname,
  }) async {
    if (fetchFail) throw Exception("offline");
    final index = inbox.indexWhere((row) => row.customerUid == customerUid);
    if (index < 0) throw StateError("No conversation for $customerUid");
    final old = inbox[index];
    final updated = ChatConversationSummary(
      customerUid: old.customerUid,
      customerName: old.customerName,
      customerPhone: old.customerPhone,
      nickname: nickname.trim(),
      unreadCount: old.unreadCount,
      lastMessage: old.lastMessage,
      lastMessageAt: old.lastMessageAt,
      updatedAt: old.updatedAt,
      customerActive: old.customerActive,
    );
    inbox[index] = updated;
    return updated;
  }
}

AuthUser _user() => const AuthUser(
      uid: "account-a",
      email: "a@example.test",
      name: "Anand",
      token: "token",
      role: "regular",
      apiUid: "customer-a",
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    authService.current.value = _user();
  });

  tearDown(() {
    authService.current.value = null;
  });

  test("ChatStore partitions history by account, role and conversation and clears all", () async {
    final store = ChatStore();
    final thread = LocalChatThread(
      messages: [_message("msg-1", "Private hello")],
      outbox: [
        ChatOutboxEntry(id: "msg-2", body: "Pending", createdAt: DateTime.utc(2026, 12, 20, 10, 1)),
      ],
      syncCursor: "msg-1",
      nextCursor: "older-cursor",
      pendingAckIds: const ["msg-1"],
    );
    await store.save(accountUid: "account-a", role: "customer", conversationId: "self", thread: thread);

    final loaded = await store.load(accountUid: "account-a", role: "customer", conversationId: "self");
    expect(loaded.messages.single.body, "Private hello");
    expect(loaded.outbox.single.id, "msg-2");
    expect(loaded.syncCursor, "msg-1");
    expect(loaded.nextCursor, "older-cursor");
    expect(loaded.pendingAckIds, ["msg-1"]);

    expect((await store.load(accountUid: "account-b", role: "customer", conversationId: "self")).messages, isEmpty);
    expect((await store.load(accountUid: "account-a", role: "admin", conversationId: "self")).messages, isEmpty);
    expect((await store.load(accountUid: "account-a", role: "customer", conversationId: "customer-b")).messages, isEmpty);

    await store.clearAll();
    expect((await store.load(accountUid: "account-a", role: "customer", conversationId: "self")).messages, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((key) => key.startsWith(ChatStore.prefix)), isEmpty);
  });

  test("loads local history first, saves before acknowledging, and marks incoming read", () async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    backend.server["msg-in"] = _message("msg-in", "Your order is ready", role: "admin", senderUid: "admin-uid");

    final controller = ChatController(
      backend: backend,
      store: store,
      accountUid: "account-a",
      viewerRole: "customer",
      conversationKey: "self",
    );
    await controller.start();

    expect(controller.messages.single.body, "Your order is ready");
    expect(backend.acknowledged, ["msg-in"]);
    expect(controller.messages.single.readAt, isNotNull);
    expect(controller.unreadCount, 0);
    expect(backend.markReadCalls, 1);
    final stored = await store.load(accountUid: "account-a", role: "customer", conversationId: "self");
    expect(stored.messages.single.readAt, isNotNull);
    controller.dispose();

    // A new controller loads the same saved history immediately even offline.
    backend.fetchFail = true;
    final offline = ChatController(
      backend: backend,
      store: store,
      accountUid: "account-a",
      viewerRole: "customer",
      conversationKey: "self",
    );
    await offline.start();
    expect(offline.messages.single.body, "Your order is ready");
    expect(offline.offline, isTrue);
    offline.dispose();
  });

  test("queues an offline send in the outbox, retries the same stable id, and survives restart", () async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store)..sendFail = true;
    final controller = ChatController(
      backend: backend,
      store: store,
      accountUid: "account-a",
      viewerRole: "customer",
      conversationKey: "self",
    );
    await controller.start();
    await controller.send("  Is plum cake available?  ");

    expect(controller.messages.length, 1);
    final pending = controller.messages.single;
    expect(pending.body, "Is plum cake available?");
    expect(pending.pending, isTrue);
    expect(pending.failed, isTrue);
    expect(controller.outbox.length, 1);
    expect(controller.outbox.single.id, pending.id);
    final storedPending = await store.load(accountUid: "account-a", role: "customer", conversationId: "self");
    expect(storedPending.outbox.single.id, pending.id);
    expect(storedPending.messages.single.body, "Is plum cake available?");
    controller.dispose();

    // Restart with the same storage and network back: retry reuses the id.
    backend.sendFail = false;
    final resumed = ChatController(
      backend: backend,
      store: store,
      accountUid: "account-a",
      viewerRole: "customer",
      conversationKey: "self",
    );
    await resumed.start();
    await resumed.flushOutbox();
    expect(resumed.outbox, isEmpty);
    expect(resumed.messages.single.id, pending.id);
    expect(resumed.messages.single.pending, isFalse);
    expect(resumed.messages.single.failed, isFalse);
    expect(backend.sendAttempts.every((id) => id == pending.id), isTrue);
    expect(backend.sendAttempts.length, 2);
    expect(backend.server.keys, [pending.id]);

    // Another retry/refresh cannot duplicate it.
    await resumed.retryOutbox();
    await resumed.refresh();
    expect(resumed.messages.length, 1);
    expect(backend.server.length, 1);
    resumed.dispose();
  });

  testWidgets("ChatPage shows empty state, sends a message, and recovers from offline", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store)..fetchFail = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: ChatPage(backend: backend, store: store, pollInterval: null),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Messages are offline"), findsOneWidget);
    expect(find.text("Try again"), findsOneWidget);

    backend.fetchFail = false;
    await tester.tap(find.text("Try again"));
    await tester.pumpAndSettle();
    expect(find.text("Say hello to the shop"), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey("chat-input")), "Do you have murukku today?");
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey("chat-send")));
    await tester.pumpAndSettle();
    expect(find.text("Do you have murukku today?"), findsOneWidget);
    expect(backend.server.length, 1);
  });

  testWidgets("ChatPage prefills an order draft in the composer so it is ready to send", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    const draft = "Hi, I have a question about preorder #12345.\nItems: Coconut Bun ×1\nPickup: 26 Dec 2026 · 03:30 PM\nTotal: ₹65.00";
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: ChatPage(backend: backend, store: store, pollInterval: null, initialDraft: draft),
      ),
    );
    await tester.pumpAndSettle();

    final input = tester.widget<TextField>(find.byKey(const ValueKey("chat-input")));
    expect(input.controller?.text, draft);
    expect(find.text(draft), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("chat-send")));
    await tester.pumpAndSettle();
    expect(backend.server.values.single.body, draft);
  });

  testWidgets("ChatPage displays saved history immediately when the API is offline", (tester) async {
    final store = ChatStore();
    await store.save(
      accountUid: "account-a",
      role: "customer",
      conversationId: "self",
      thread: LocalChatThread(messages: [_message("msg-saved", "Saved local message")]),
    );
    final backend = FakeChatBackend(store: store)..fetchFail = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: ChatPage(backend: backend, store: store, pollInterval: null),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Saved local message"), findsOneWidget);
    expect(find.byKey(const ValueKey("chat-offline-banner")), findsOneWidget);
  });

  testWidgets("Admin chat opens a customer thread and marks new messages read", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    backend.server["msg-a"] = _message("msg-a", "Is the shop open today?", conversationId: "customer-a");
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: ChatPage(
          admin: true,
          customerUid: "customer-a",
          customerName: "Anand",
          backend: backend,
          store: store,
          pollInterval: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Anand"), findsWidgets);
    expect(find.text("Is the shop open today?"), findsOneWidget);
    expect(backend.markReadCalls, 1);
    // Admin partition is separate from the customer partition.
    final customerPartition = await store.load(accountUid: "account-a", role: "customer", conversationId: "self");
    expect(customerPartition.messages, isEmpty);
  });

  testWidgets("ChatPage stays idle until its nav destination is active and refreshes when opened", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    backend.server["msg-in"] = _message("msg-in", "Your order is ready", role: "admin", senderUid: "admin-uid");

    Widget page(bool active) => MaterialApp(
          theme: campaignThemeFor(CampaignPalette.base),
          home: ChatPage(active: active, backend: backend, store: store, pollInterval: null),
        );

    await tester.pumpWidget(page(false));
    // The idle tab shows its placeholder spinner, so pump fixed frames rather
    // than settling an indefinite animation.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(backend.fetchCalls, 0);
    expect(backend.markReadCalls, 0);

    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(backend.fetchCalls, 1);
    expect(backend.markReadCalls, 1);
    expect(find.text("Your order is ready"), findsOneWidget);

    // Leaving and returning to the tab refreshes without re-marking read rows.
    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(backend.fetchCalls, 2);
    expect(backend.markReadCalls, 1);
  });

  testWidgets("Admin chat inbox relies on the admin tool app bar and does not duplicate its title", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    backend.inbox.add(
      const ChatConversationSummary(
        customerUid: "customer-a",
        customerName: "Anand",
        customerPhone: "",
        unreadCount: 1,
        lastMessage: "Hello",
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: Scaffold(
          appBar: AppBar(title: const Text("Customer messages")),
          body: AdminChatInboxPage(backend: backend, store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text("Customer messages"), findsOneWidget);
    expect(find.byKey(const ValueKey("chat-inbox-customer-a")), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("Admin inbox lets an admin set and clear a customer nickname", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    backend.inbox.add(
      const ChatConversationSummary(
        customerUid: "customer-a",
        customerName: "Anand",
        customerPhone: "",
        unreadCount: 0,
        lastMessage: "No messages yet",
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: AdminChatInboxPage(backend: backend, store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Anand"), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("chat-inbox-nickname-customer-a")));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("chat-nickname-field")), "Anand Bakery");
    await tester.tap(find.byKey(const ValueKey("chat-nickname-save")));
    await tester.pumpAndSettle();
    expect(backend.inbox.single.nickname, "Anand Bakery");
    expect(find.text("Anand Bakery"), findsOneWidget);
    expect(find.text("Anand"), findsOneWidget);
    expect(find.byType(ChatPage), findsNothing);

    await tester.tap(find.byKey(const ValueKey("chat-inbox-nickname-customer-a")));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("chat-nickname-field")), "");
    await tester.tap(find.byKey(const ValueKey("chat-nickname-save")));
    await tester.pumpAndSettle();
    expect(backend.inbox.single.nickname, "");
    expect(find.text("Anand Bakery"), findsNothing);
    expect(find.text("Anand"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("Admin chat thread shows the nickname and edits it", (tester) async {
    final store = ChatStore();
    final backend = FakeChatBackend(store: store);
    backend.inbox.add(
      const ChatConversationSummary(
        customerUid: "customer-a",
        customerName: "Anand",
        customerPhone: "",
        unreadCount: 0,
        lastMessage: "",
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: campaignThemeFor(CampaignPalette.base),
        home: ChatPage(
          admin: true,
          customerUid: "customer-a",
          customerName: "Anand",
          backend: backend,
          store: store,
          pollInterval: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("chat-nickname-edit")), findsOneWidget);
    expect(find.text("Anand"), findsWidgets);

    await tester.tap(find.byKey(const ValueKey("chat-nickname-edit")));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("chat-nickname-field")), "Anand Bakery");
    await tester.tap(find.byKey(const ValueKey("chat-nickname-save")));
    await tester.pumpAndSettle();
    expect(backend.inbox.single.nickname, "Anand Bakery");
    expect(find.text("Anand Bakery"), findsWidgets);
    expect(find.byKey(const ValueKey("chat-nickname-edit")), findsOneWidget);
  });
}
