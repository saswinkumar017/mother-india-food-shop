import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";
import {
  chatPushCopy,
  chatPushRetryDelayMs,
  processChatPushOutbox,
  type ChatPushSender,
} from "./chat_push";
import { buildFcmMessage, type FcmPushPayload, type FcmResult } from "./fcm";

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

function registerDevice(uid: string, deviceId: string, token: string, platform = "android") {
  return request("/api/v1/devices", {
    method: "POST",
    uid,
    body: { deviceId, token, platform },
  });
}

async function count(sql: string, ...params: unknown[]): Promise<number> {
  const row = await env.DB.prepare(sql)
    .bind(...params)
    .first<{ n: number }>();
  return Number(row?.n ?? 0);
}

async function row(sql: string, ...params: unknown[]): Promise<Json | null> {
  return env.DB.prepare(sql)
    .bind(...params)
    .first<Json>();
}

interface SentPush {
  token: string;
  payload: FcmPushPayload;
  atMs: number;
}

function fakeSender(
  result: (token: string, payload: FcmPushPayload) => FcmResult = () => ({ ok: true }),
): { sent: SentPush[]; sender: ChatPushSender } {
  const sent: SentPush[] = [];
  const sender: ChatPushSender = async (_env, token, payload, atMs) => {
    sent.push({ token, payload, atMs });
    return result(token, payload);
  };
  return { sent, sender };
}

describe("Chat push notifications", () => {
  it("queues a customer message for active admin devices only and delivers once", async () => {
    expect((await registerDevice("dev-admin", "admin-phone", "admin-token-1")).status).toBe(201);
    expect((await registerDevice("dev-admin-2", "admin2-phone", "admin-token-2")).status).toBe(201);
    expect((await registerDevice("dev-regular-a", "a-phone", "customer-token-a")).status).toBe(201);

    const created = await send("dev-regular-a", "msg-push-cust-0001", "  Hi   shop,\nare you open?  ");
    expect(created.status, JSON.stringify(created.body)).toBe(201);
    expect(created.body.replayed).toBe(false);

    const outbox = await row("SELECT * FROM chat_push_outbox WHERE message_id = ?", "msg-push-cust-0001");
    expect(outbox).toMatchObject({
      message_id: "msg-push-cust-0001",
      customer_uid: "dev-regular-a",
      sender_role: "customer",
      title: "New message from Anand",
      body: "Hi shop, are you open?",
      status: "pending",
      attempts: 0,
    });
    expect(JSON.parse(outbox!.link_payload)).toEqual({ screen: "chat", customerUid: "dev-regular-a" });

    const { sent, sender } = fakeSender();
    const now = Date.now() + 1_000;
    const summary = await processChatPushOutbox(env as Env, now, sender);
    expect(summary).toEqual({ processed: 1, delivered: 2, skipped: 0, retried: 0, failed: 0 });
    expect(sent.map((push) => push.token).sort()).toEqual(["admin-token-1", "admin-token-2"]);
    for (const push of sent) {
      expect(push.payload).toEqual({
        notificationId: "msg-push-cust-0001",
        title: "New message from Anand",
        body: "Hi shop, are you open?",
        kind: "chat",
        link: { screen: "chat", customerUid: "dev-regular-a" },
      });
    }

    const fcm = buildFcmMessage("admin-token-1", sent[0]!.payload);
    expect(fcm.message.data).toEqual({
      notificationId: "msg-push-cust-0001",
      kind: "chat",
      screen: "chat",
      customerUid: "dev-regular-a",
    });
    expect(JSON.stringify(fcm)).not.toContain("9000000003");

    expect(await row("SELECT status, attempts, processed_at FROM chat_push_outbox WHERE message_id = ?", "msg-push-cust-0001")).toMatchObject({
      status: "done",
      attempts: 1,
    });
    expect(await count("SELECT COUNT(*) AS n FROM chat_push_deliveries WHERE outbox_id = ? AND status = 'delivered'", outbox!.id)).toBe(2);
    const deliveries = await env.DB.prepare(
      "SELECT user_id, device_id FROM chat_push_deliveries WHERE outbox_id = ? ORDER BY user_id",
    )
      .bind(outbox!.id)
      .all<{ user_id: string; device_id: string }>();
    expect(deliveries.results).toEqual([
      { user_id: "dev-admin", device_id: "admin-phone" },
      { user_id: "dev-admin-2", device_id: "admin2-phone" },
    ]);

    // Chat pushes do not leak into the broadcast notification history/center.
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(0);
    expect((await request("/api/v1/admin/notifications", { uid: "dev-admin" })).body.notifications).toEqual([]);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(0);

    // Replaying the same send never creates a second outbox row or push.
    const replay = await send("dev-regular-a", "msg-push-cust-0001", "Hi   shop,\nare you open?");
    expect(replay.status).toBe(200);
    expect(replay.body.replayed).toBe(true);
    expect(await count("SELECT COUNT(*) AS n FROM chat_push_outbox")).toBe(1);
    const again = await processChatPushOutbox(env as Env, now + 1_000, sender);
    expect(again.processed).toBe(0);
    expect(sent).toHaveLength(2);

    // A conflicting reuse of the message id never creates another push.
    const conflict = await send("dev-regular-a", "msg-push-cust-0001", "Different message");
    expect(conflict.status).toBe(409);
    expect(await count("SELECT COUNT(*) AS n FROM chat_push_outbox")).toBe(1);
  });

  it("queues an admin reply only for that customer and links to their chat", async () => {
    expect((await registerDevice("dev-admin", "admin-phone", "admin-token-1")).status).toBe(201);
    expect((await registerDevice("dev-regular-a", "a-phone", "customer-token-a")).status).toBe(201);
    expect((await registerDevice("dev-regular-b", "b-phone", "customer-token-b")).status).toBe(201);

    const reply = await adminSend("dev-regular-a", "msg-push-adm-0001", "Hello Anand, your order is ready.");
    expect(reply.status, JSON.stringify(reply.body)).toBe(201);

    const outbox = await row("SELECT * FROM chat_push_outbox WHERE message_id = ?", "msg-push-adm-0001");
    expect(outbox).toMatchObject({
      customer_uid: "dev-regular-a",
      sender_role: "admin",
      title: "New message from Mother India Food Shop",
      body: "Hello Anand, your order is ready.",
      status: "pending",
    });
    expect(JSON.parse(outbox!.link_payload)).toEqual({ screen: "chat" });

    const { sent, sender } = fakeSender();
    const summary = await processChatPushOutbox(env as Env, Date.now() + 1_000, sender);
    expect(summary).toEqual({ processed: 1, delivered: 1, skipped: 0, retried: 0, failed: 0 });
    expect(sent).toHaveLength(1);
    expect(sent[0]).toMatchObject({
      token: "customer-token-a",
      payload: {
        notificationId: "msg-push-adm-0001",
        kind: "chat",
        title: "New message from Mother India Food Shop",
        body: "Hello Anand, your order is ready.",
        link: { screen: "chat" },
      },
    });
    const fcm = buildFcmMessage("customer-token-a", sent[0]!.payload);
    expect(fcm.message.data).toEqual({
      notificationId: "msg-push-adm-0001",
      kind: "chat",
      screen: "chat",
    });
  });

  it("marks rejected tokens stale, retries only failed devices, then completes", async () => {
    expect((await registerDevice("dev-admin", "admin-bad", "admin-bad-token")).status).toBe(201);
    expect((await registerDevice("dev-admin", "admin-ok", "admin-ok-token")).status).toBe(201);

    expect((await send("dev-regular-a", "msg-push-retry-0001", "Retry me")).status).toBe(201);
    const outbox = await row("SELECT * FROM chat_push_outbox WHERE message_id = ?", "msg-push-retry-0001");
    const now = Date.now() + 1_000;

    const { sent, sender } = fakeSender((token) =>
      token === "admin-bad-token"
        ? { ok: false, errorCode: "token_unregistered", stale: true }
        : { ok: true },
    );
    const first = await processChatPushOutbox(env as Env, now, sender, { maxAttempts: 3 });
    expect(first).toEqual({ processed: 0, delivered: 1, skipped: 0, retried: 1, failed: 1 });
    expect(sent.map((push) => push.token).sort()).toEqual(["admin-bad-token", "admin-ok-token"]);

    const pending = await row("SELECT status, attempts, available_at, last_error FROM chat_push_outbox WHERE id = ?", outbox!.id);
    expect(pending).toMatchObject({ status: "pending", attempts: 1, last_error: "push_failed" });
    expect(pending!.available_at).toBe(now + chatPushRetryDelayMs(1));

    const badToken = await row("SELECT status, stale_at, last_error FROM device_tokens WHERE id = (SELECT id FROM device_tokens WHERE token = 'admin-bad-token')");
    expect(badToken).toMatchObject({ status: "stale", last_error: "token_unregistered" });

    // Retry at the scheduled time: delivered device is not pushed again and
    // the already-stale token is skipped without contacting the sender.
    const second = await processChatPushOutbox(env as Env, now + chatPushRetryDelayMs(1), sender, { maxAttempts: 3 });
    expect(second).toEqual({ processed: 1, delivered: 0, skipped: 1, retried: 0, failed: 0 });
    expect(sent).toHaveLength(2);
    expect(await row("SELECT status, attempts FROM chat_push_outbox WHERE id = ?", outbox!.id)).toMatchObject({
      status: "done",
      attempts: 2,
    });
    const skipped = await row(
      "SELECT status, error_code FROM chat_push_deliveries WHERE outbox_id = ? AND device_id = 'admin-bad'",
      outbox!.id,
    );
    expect(skipped).toMatchObject({ status: "skipped", error_code: "token_stale" });
  });

  it("completes with no targets and respects the retry limit for persistent failures", async () => {
    expect((await send("dev-regular-a", "msg-push-none-0001", "Nobody has a phone")).status).toBe(201);
    const { sent, sender } = fakeSender();
    const empty = await processChatPushOutbox(env as Env, Date.now() + 1_000, sender);
    expect(empty).toEqual({ processed: 1, delivered: 0, skipped: 0, retried: 0, failed: 0 });
    expect(sent).toHaveLength(0);
    expect(await row("SELECT status, attempts FROM chat_push_outbox WHERE message_id = ?", "msg-push-none-0001")).toMatchObject({
      status: "done",
      attempts: 1,
    });

    expect((await registerDevice("dev-regular-b", "b-phone", "customer-token-b")).status).toBe(201);
    expect((await adminSend("dev-regular-b", "msg-push-fail-0001", "Will fail")).status).toBe(201);
    const failing = fakeSender(() => ({ ok: false, errorCode: "fcm_unavailable" }));
    const start = Date.now() + 5_000;
    const first = await processChatPushOutbox(env as Env, start, failing.sender, { maxAttempts: 2 });
    expect(first).toEqual({ processed: 0, delivered: 0, skipped: 0, retried: 1, failed: 1 });
    const second = await processChatPushOutbox(env as Env, start + chatPushRetryDelayMs(1), failing.sender, {
      maxAttempts: 2,
    });
    expect(second).toEqual({ processed: 1, delivered: 0, skipped: 0, retried: 0, failed: 1 });
    expect(await row("SELECT status, attempts FROM chat_push_outbox WHERE message_id = ?", "msg-push-fail-0001")).toMatchObject({
      status: "done",
      attempts: 2,
    });
  });

  it("normalizes and truncates push copy so payloads stay small", () => {
    const longBody = `  ${"a".repeat(100)}\n\n${"b".repeat(100)}  `;
    const copy = chatPushCopy("A".repeat(80), "customer", longBody);
    expect(copy.title.length).toBeLessThanOrEqual("New message from ".length + 60);
    expect(copy.title.endsWith("…")).toBe(true);
    expect(copy.body.length).toBe(140);
    expect(copy.body.endsWith("…")).toBe(true);
    expect(copy.body).not.toMatch(/\s{2,}/);

    expect(chatPushCopy("", "customer", "Hi").title).toBe("New customer message");
    expect(chatPushCopy("Anand", "admin", "Hello").title).toBe("New message from Mother India Food Shop");
  });

  it("the scheduled handler drains pending chat pushes", async () => {
    expect((await registerDevice("dev-admin", "admin-phone", "admin-token-1")).status).toBe(201);
    expect((await send("dev-regular-a", "msg-push-cron-0001", "Cron drains me")).status).toBe(201);

    const pending: Promise<unknown>[] = [];
    const at = Date.now() + 1_000;
    await app.scheduled({ scheduledTime: at }, env as Env, {
      waitUntil: (promise: Promise<unknown>) => {
        pending.push(promise);
      },
    });
    await Promise.all(pending);

    // FCM is not configured in tests, so the attempt is recorded and retried.
    expect(
      await row("SELECT status, attempts, last_error, available_at FROM chat_push_outbox WHERE message_id = ?", "msg-push-cron-0001"),
    ).toMatchObject({
      status: "pending",
      attempts: 1,
      last_error: "push_failed",
      available_at: at + chatPushRetryDelayMs(1),
    });
  });
});
