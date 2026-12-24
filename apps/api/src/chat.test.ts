import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";

const BASE = "https://api.local";
type Json = Record<string, any>;

async function request(
  path: string,
  options: { method?: string; body?: unknown; uid?: string } = {},
): Promise<{ status: number; body: Json }> {
  const headers: Record<string, string> = {};
  if (options.body !== undefined) headers["content-type"] = "application/json";
  if (options.uid) headers["x-dev-uid"] = options.uid;
  const response = await app.request(
    BASE + path,
    {
      method: options.method ?? "GET",
      headers,
      body: options.body === undefined ? undefined : JSON.stringify(options.body),
    },
    env as Env,
  );
  const text = await response.text();
  return { status: response.status, body: text ? (JSON.parse(text) as Json) : {} };
}

async function send(uid: string, id: string, body: string) {
  return request("/api/v1/chat/messages", { method: "POST", uid, body: { id, body } });
}

async function adminSend(targetUid: string, id: string, body: string, adminUid = "dev-admin") {
  return request(`/api/v1/admin/chat/${targetUid}/messages`, {
    method: "POST",
    uid: adminUid,
    body: { id, body },
  });
}

async function row(sql: string, ...params: unknown[]): Promise<Json | null> {
  return env.DB.prepare(sql)
    .bind(...params)
    .first<Json>();
}

describe("Private chat API", () => {
  it("requires authentication and admin role for admin chat routes", async () => {
    expect((await request("/api/v1/chat")).status).toBe(401);
    expect((await send("", "msg-anon-0001", "hello")).status).toBe(401);
    expect((await request("/api/v1/admin/chat", { uid: "dev-regular-a" })).status).toBe(403);
    expect((await request("/api/v1/admin/chat/dev-regular-a", { uid: "dev-regular-a" })).status).toBe(403);
    expect((await adminSend("dev-regular-a", "msg-forged-001", "hi", "dev-regular-a")).status).toBe(403);
    expect((await request("/api/v1/admin/chat/dev-ghost", { uid: "dev-admin" })).status).toBe(404);
  });

  it("lets an admin set and clear a customer nickname without exposing it to the customer", async () => {
    expect(
      (await request("/api/v1/admin/chat/dev-regular-a/nickname", {
        method: "PATCH",
        body: { nickname: "Anand Bakery" },
      })).status,
    ).toBe(401);
    expect(
      (await request("/api/v1/admin/chat/dev-regular-a/nickname", {
        method: "PATCH",
        uid: "dev-regular-a",
        body: { nickname: "Anand Bakery" },
      })).status,
    ).toBe(403);
    expect(
      (await request("/api/v1/admin/chat/dev-ghost/nickname", {
        method: "PATCH",
        uid: "dev-admin",
        body: { nickname: "Ghost" },
      })).status,
    ).toBe(404);
    expect(
      (await request("/api/v1/admin/chat/dev-regular-a/nickname", {
        method: "PATCH",
        uid: "dev-admin",
        body: { nickname: "x".repeat(41) },
      })).status,
    ).toBe(400);
    expect(
      (await request("/api/v1/admin/chat/dev-regular-a/nickname", {
        method: "PATCH",
        uid: "dev-admin",
        body: { nickname: 123 },
      })).status,
    ).toBe(400);
    expect(
      (await request("/api/v1/admin/chat/dev-regular-a/nickname", {
        method: "PATCH",
        uid: "dev-admin",
        body: { nickname: "Anand", extra: true },
      })).status,
    ).toBe(400);

    const saved = await request("/api/v1/admin/chat/dev-regular-a/nickname", {
      method: "PATCH",
      uid: "dev-admin",
      body: { nickname: "  Anand Bakery  " },
    });
    expect(saved.status, JSON.stringify(saved.body)).toBe(200);
    expect(saved.body.conversation.nickname).toBe("Anand Bakery");

    const adminThread = await request("/api/v1/admin/chat/dev-regular-a", { uid: "dev-admin" });
    expect(adminThread.body.conversation.nickname).toBe("Anand Bakery");
    const inbox = await request("/api/v1/admin/chat", { uid: "dev-admin" });
    expect(
      inbox.body.conversations.find((row: Json) => row.customerUid === "dev-regular-a")?.nickname,
    ).toBe("Anand Bakery");
    const customerThread = await request("/api/v1/chat", { uid: "dev-regular-a" });
    expect(customerThread.body.conversation.nickname).toBeUndefined();

    const cleared = await request("/api/v1/admin/chat/dev-regular-a/nickname", {
      method: "PATCH",
      uid: "dev-admin",
      body: { nickname: "   " },
    });
    expect(cleared.status).toBe(200);
    expect(cleared.body.conversation.nickname).toBe("");
  });

  it("shares one thread across admin-first and customer-first conversations", async () => {
    const first = await send("dev-regular-a", "msg-a-0001", "  Hello shop  ");
    expect(first.status, JSON.stringify(first.body)).toBe(201);
    expect(first.body.message.body).toBe("Hello shop");
    expect(first.body.message.senderRole).toBe("customer");
    expect(first.body.message.conversationId).toBe("dev-regular-a");
    expect(first.body.replayed).toBe(false);

    const replay = await send("dev-regular-a", "msg-a-0001", "Hello shop");
    expect(replay.status).toBe(200);
    expect(replay.body.replayed).toBe(true);
    expect(replay.body.message.id).toBe("msg-a-0001");
    expect(
      await row("SELECT COUNT(*) AS n FROM chat_messages WHERE id = ?", "msg-a-0001"),
    ).toEqual({ n: 1 });

    const conflict = await send("dev-regular-a", "msg-a-0001", "Different text");
    expect(conflict.status).toBe(409);
    expect(conflict.body.error).toBe("chat_message_conflict");

    const adminThread = await request("/api/v1/admin/chat/dev-regular-a", { uid: "dev-admin" });
    expect(adminThread.status).toBe(200);
    expect(adminThread.body.conversation.customerName).toBe("Anand");
    expect(adminThread.body.messages.map((m: Json) => m.id)).toEqual(["msg-a-0001"]);

    const reply = await adminSend("dev-regular-a", "msg-adm-0001", "Hello Anand");
    expect(reply.status).toBe(201);
    expect(reply.body.message.senderRole).toBe("admin");

    const customerThread = await request("/api/v1/chat", { uid: "dev-regular-a" });
    expect(customerThread.body.conversation.id).toBe("dev-regular-a");
    expect(customerThread.body.messages.map((m: Json) => m.id)).toEqual(["msg-a-0001", "msg-adm-0001"]);
    expect(customerThread.body.messages.map((m: Json) => m.senderRole)).toEqual(["customer", "admin"]);

    // Admin can start a conversation with a second customer before they write.
    const started = await adminSend("dev-regular-b", "msg-adm-0002", "Welcome Bhavani");
    expect(started.status).toBe(201);
    const bThread = await request("/api/v1/chat", { uid: "dev-regular-b" });
    expect(bThread.body.messages.map((m: Json) => m.body)).toEqual(["Welcome Bhavani"]);
    expect(bThread.body.messages[0].senderRole).toBe("admin");
  });

  it("keeps customer B out of customer A's conversation and read state", async () => {
    await send("dev-regular-a", "msg-a-secret-1", "A private message");
    expect((await adminSend("dev-regular-a", "msg-a-secret-2", "Admin reply to A")).status).toBe(201);

    const bThread = await request("/api/v1/chat", { uid: "dev-regular-b" });
    expect(bThread.status).toBe(200);
    expect(bThread.body.messages).toEqual([]);
    expect(bThread.body.conversation.id).toBe("dev-regular-b");

    // Even with A's message id in the body, B writes into B's own thread only.
    const bSend = await send("dev-regular-b", "msg-b-0001", "B hello");
    expect(bSend.status).toBe(201);
    expect(bSend.body.message.conversationId).toBe("dev-regular-b");
    expect((await row("SELECT COUNT(*) AS n FROM chat_messages WHERE customer_uid = 'dev-regular-a'"))).toEqual({ n: 2 });
    expect((await row("SELECT COUNT(*) AS n FROM chat_messages WHERE customer_uid = 'dev-regular-b'"))).toEqual({ n: 1 });

    // B cannot mark A's conversation read or acknowledge A's messages.
    const bRead = await request("/api/v1/chat/read", { method: "POST", uid: "dev-regular-b" });
    expect(bRead.status).toBe(200);
    const aRow = await row("SELECT customer_read_at, admin_read_at FROM chat_messages WHERE id = 'msg-a-secret-2'");
    expect(aRow).toEqual({ customer_read_at: null, admin_read_at: null });
    const bAck = await request("/api/v1/chat/ack", {
      method: "POST",
      uid: "dev-regular-b",
      body: { ids: ["msg-a-secret-1", "msg-a-secret-2"] },
    });
    expect(bAck.body.acknowledged).toBe(0);
    const aAck = await row("SELECT customer_ack_at, admin_ack_at FROM chat_messages WHERE id = 'msg-a-secret-1'");
    expect(aAck?.admin_ack_at).toBeNull();
    expect(aAck?.customer_ack_at).not.toBeNull(); // only A's own sender ack at insert
  });

  it("tracks unread counts and read receipts per side", async () => {
    await send("dev-regular-a", "msg-unread-1", "First question");
    const inbox = await request("/api/v1/admin/chat", { uid: "dev-admin" });
    const convA = inbox.body.conversations.find((c: Json) => c.customerUid === "dev-regular-a");
    expect(convA.unreadCount).toBe(1);
    expect(convA.lastMessage).toBe("First question");

    // Opening the thread without marking read keeps the unread count.
    await request("/api/v1/admin/chat/dev-regular-a", { uid: "dev-admin" });
    const beforeRead = await request("/api/v1/admin/chat", { uid: "dev-admin" });
    expect(beforeRead.body.conversations.find((c: Json) => c.customerUid === "dev-regular-a").unreadCount).toBe(1);

    const markedAdmin = await request("/api/v1/admin/chat/dev-regular-a/read", {
      method: "POST",
      uid: "dev-admin",
    });
    expect(markedAdmin.body.marked).toBe(1);
    const afterRead = await request("/api/v1/admin/chat", { uid: "dev-admin" });
    expect(afterRead.body.conversations.find((c: Json) => c.customerUid === "dev-regular-a").unreadCount).toBe(0);

    expect((await adminSend("dev-regular-a", "msg-unread-2", "Shop answer")).status).toBe(201);
    const customerUnread = await request("/api/v1/chat", { uid: "dev-regular-a" });
    expect(customerUnread.body.conversation.unreadCount).toBe(1);

    // Customer B cannot mark or acknowledge A's messages.
    await request("/api/v1/chat/read", { method: "POST", uid: "dev-regular-b" });
    const bAck = await request("/api/v1/chat/ack", {
      method: "POST",
      uid: "dev-regular-b",
      body: { ids: ["msg-unread-2"] },
    });
    expect(bAck.body.acknowledged).toBe(0);
    const stillUnread = await request("/api/v1/chat", { uid: "dev-regular-a" });
    expect(stillUnread.body.conversation.unreadCount).toBe(1);

    // Ack after durable local save marks this side's acknowledgement; read
    // still has to be requested separately.
    const ack = await request("/api/v1/chat/ack", {
      method: "POST",
      uid: "dev-regular-a",
      body: { ids: ["msg-unread-2"] },
    });
    expect(ack.body.acknowledged).toBe(1);
    const acked = await row(
      "SELECT customer_ack_at, admin_ack_at, customer_read_at FROM chat_messages WHERE id = 'msg-unread-2'",
    );
    expect(acked?.customer_ack_at).not.toBeNull();
    expect(acked?.admin_ack_at).not.toBeNull();
    expect(acked?.customer_read_at).toBeNull();

    const markedCustomer = await request("/api/v1/chat/read", { method: "POST", uid: "dev-regular-a" });
    expect(markedCustomer.body.marked).toBe(1);
    const customerRead = await request("/api/v1/chat", { uid: "dev-regular-a" });
    expect(customerRead.body.conversation.unreadCount).toBe(0);
    const stored = await row(
      "SELECT customer_ack_at, admin_ack_at, customer_read_at, admin_read_at FROM chat_messages WHERE id = 'msg-unread-2'",
    );
    expect(stored?.customer_ack_at).not.toBeNull();
    expect(stored?.customer_read_at).not.toBeNull();
    expect(stored?.admin_ack_at).not.toBeNull();
  });

  it("pages older history and syncs only messages after the cursor", async () => {
    for (let i = 1; i <= 5; i += 1) {
      const res = await send("dev-regular-a", `msg-page-000${i}`, `Message ${i}`);
      expect(res.status, JSON.stringify(res.body)).toBe(201);
    }
    const latest = await request("/api/v1/chat?limit=2", { uid: "dev-regular-a" });
    expect(latest.body.messages.map((m: Json) => m.body)).toEqual(["Message 4", "Message 5"]);
    expect(latest.body.nextCursor).toBeTruthy();
    expect(latest.body.syncCursor).toBeTruthy();

    const older = await request(
      `/api/v1/chat?limit=2&before=${encodeURIComponent(latest.body.nextCursor)}`,
      { uid: "dev-regular-a" },
    );
    expect(older.body.messages.map((m: Json) => m.body)).toEqual(["Message 2", "Message 3"]);
    expect(older.body.nextCursor).toBeTruthy();

    const oldest = await request(
      `/api/v1/chat?limit=2&before=${encodeURIComponent(older.body.nextCursor)}`,
      { uid: "dev-regular-a" },
    );
    expect(oldest.body.messages.map((m: Json) => m.body)).toEqual(["Message 1"]);
    expect(oldest.body.nextCursor).toBeNull();

    // The timestamp order is strictly increasing even for rapid inserts.
    const times = await env.DB.prepare(
      "SELECT created_at FROM chat_messages WHERE customer_uid = 'dev-regular-a' ORDER BY created_at, id",
    ).all<{ created_at: number }>();
    for (let i = 1; i < times.results.length; i += 1) {
      expect(times.results[i]!.created_at).toBeGreaterThan(times.results[i - 1]!.created_at);
    }

    expect((await adminSend("dev-regular-a", "msg-page-0006", "Message 6")).status).toBe(201);
    const delta = await request(`/api/v1/chat?after=${encodeURIComponent(latest.body.syncCursor)}`, {
      uid: "dev-regular-a",
    });
    expect(delta.body.messages.map((m: Json) => m.body)).toEqual(["Message 6"]);
    expect(delta.body.hasMore).toBe(false);
    const nothingNew = await request(`/api/v1/chat?after=${encodeURIComponent(delta.body.syncCursor)}`, {
      uid: "dev-regular-a",
    });
    expect(nothingNew.body.messages).toEqual([]);
  });

  it("prunes only fully acknowledged messages past the retention window", async () => {
    await send("dev-regular-a", "msg-prune-0001", "Acked long ago");
    await send("dev-regular-a", "msg-prune-0002", "Still pending on admin");

    // Simulate customer ack on both; only the first also has admin ack.
    await env.DB.prepare(
      "UPDATE chat_messages SET customer_ack_at = 1, admin_ack_at = NULL WHERE customer_uid = 'dev-regular-a'",
    ).run();
    await env.DB.prepare("UPDATE chat_messages SET admin_ack_at = 1 WHERE id = 'msg-prune-0001'").run();

    await request("/api/v1/admin/chat", { uid: "dev-admin" });
    const remaining = await env.DB.prepare(
      "SELECT id FROM chat_messages WHERE customer_uid = 'dev-regular-a'",
    ).all<{ id: string }>();
    expect(remaining.results.map((r) => r.id)).toEqual(["msg-prune-0002"]);
  });
});
