import { env, fetchMock } from "cloudflare:test";
import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";
import { clearFcmTokenCache } from "./fcm";

const BASE = "https://api.local";
const TEST_PROJECT = "mother-india-test-project";
const TEST_EMAIL = "firebase-adminsdk-test@mother-india-test-project.iam.gserviceaccount.com";
// Throwaway RSA key generated only for unit tests. It is not a real credential.
const TEST_PRIVATE_KEY = `-----BEGIN PRIVATE KEY-----
MIIEugIBADANBgkqhkiG9w0BAQEFAASCBKQwggSgAgEAAoIBAQChySHwUy0Uudjw
JYLO8xO9+po7HkBib/7BBv5jrGYs+PUZglEbGeyymJD/zbFYxz6DJk0LEvHCSvA0
XbNfOIWfy4JVk4j2IWx8G6RazapHq6UM8ENdqtFxcHJ2pI7icAI74HJopSY4qMZF
VOdVlT1zBo3gQB5gZZChypNWi5QPdzHc8mojK/qa7tRzgLUrkC/+uu/Up4mQY41h
njMlUtx1E5wf84CZvKwfI3y6V8FLytuj5tN7EkvTprCSbU5hhz+a4eYxH0SK57Ds
CylCcd968MnacD+4n4aaFgxMq5lKz1oKriaIEMV2BJc3UlDJ8vTOFIRCoqc2G6HY
YEEHtUuJAgMBAAECggEAQFNx4JWZq493T4iCmZkxhMxizVWqYNlJz+Lhe6z81S3J
ejKD4AQvRhV+NY9Jz9QsqUWtxVTrdgaIujF1U8tr6cynTjJCdyZz9WaiMw5qAWQg
VGQlTNVRwEpm4IBuZV8GrFsB8lSTvVxxtPhcoH0duSHmgD7ONSK83m9mpLcLkBgA
YRmztKrZ4SdhO61zqdvfXUB5XAeBDSwRjQ2BAr3znTG86FC7+uidQEzgBr5grhPb
wItI8wxaNhThNVJFrrOArlXLl3rV5EicL8j84ADaoCwdgf21Dhsn22BVtA770yt4
tn2+0OTSThyYciojs0n7JARkEFxJcI7m7tnLLpYUhwKBgQDfGRdfDffoeouc3FsX
8qiOe+eZbWN7TWZQK/mjQz/WHfOLBl5XPE4fLpFthxgvysSAiE6WlAx939jVmXp8
mgWTHjSZDBW5u5ENHWyOZ+/fJBYfasb2gzAj28PvaXRIl0rnO8FpRF3sNqDbBscV
T5OwfMQvKIgYBc5k6aZ7/ZZlWwKBgQC5pTys6X0yzrMnmwLSj5rinINZ0T0FR8mK
cCvahZKiuqIn6+rWZrSGAShowOrgrfOZCrxQMb/MSasxIreeDxNfBePaKWtwYYuo
Xd4oVI3ujAbJFlwrLqT0Kg72TFrx1cbzf7N0eVGp1ysK7gqfQW7R0uNKUnVHsWQt
mptQSsmT6wKBgCvByhm0rakFUBjGB3/c8j5wAu7Oy7JFbgnPdjkVWZHvcfMUnrBR
fakUAyYOVyoYhQ4IrhFOnFyb6PWMEsAZnXpLdFmIS0KQjVSbLs2HiT6k30nuMXPs
Kyb9VaLBdjM+qUxNJhQ1eo538HjFDYsafochEYGGW5sKmH6mbSboh/T9AoGAWQLo
L8QYGodPETtaxBjE28jNlgAkMOb1tGIKNNF8uHeiDmAojjpabjIZ7Pgq5iWhugyS
tCTWYJ4l7f5GaguybwpE8LKRaCXtL4IqZc3865bKHhqRgMbxonyUBfYgWPn2VYQy
SDNvO28GnUv7XdaiywpBnr4gq4pbjR4nP/1L35cCf0AUroWUkx5g1agvzfsyV8Ah
qfv1EiddoSc6eUrhoM1cyBTFqngCG7VjO+lNujzvbBvzKyppbSZ51vUKpQG0tC5L
srGfehWXFb4kZErmWxQ+OyfNdSSi0Nj/Cs+DmlgaM4VbOPN0WZAXUrNX8j2BSnH/
P9/vVLf9bWYn4yroImA=
-----END PRIVATE KEY-----`;

const FCM_ENV: Partial<Env> = {
  FIREBASE_PROJECT_ID: TEST_PROJECT,
  FIREBASE_CLIENT_EMAIL: TEST_EMAIL,
  FIREBASE_PRIVATE_KEY: TEST_PRIVATE_KEY,
};

const TOKEN_A_PHONE = "fcm-token-a-phone-000000000001";
const TOKEN_A_TABLET = "fcm-token-a-tablet-00000000002";
const TOKEN_B_PHONE = "fcm-token-b-phone-000000000003";
const TOKEN_BAD = "fcm-token-bad-00000000000000004";

type Json = Record<string, any>;

interface RequestOptions {
  method?: string;
  body?: unknown;
  uid?: string;
  key?: string;
  envOverride?: Partial<Env>;
}

async function request(path: string, options: RequestOptions = {}): Promise<{ status: number; body: Json; raw: string }> {
  const headers: Record<string, string> = {};
  if (options.body !== undefined) headers["content-type"] = "application/json";
  if (options.uid) headers["x-dev-uid"] = options.uid;
  if (options.key) headers["Idempotency-Key"] = options.key;
  const response = await app.request(
    BASE + path,
    {
      method: options.method ?? "GET",
      headers,
      body: options.body === undefined ? undefined : JSON.stringify(options.body),
    },
    { ...env, ...options.envOverride } as Env,
  );
  const text = await response.text();
  let body: Json = {};
  try {
    body = text ? (JSON.parse(text) as Json) : {};
  } catch {
    body = { raw: text };
  }
  return { status: response.status, body, raw: text };
}

async function count(sql: string, ...params: unknown[]): Promise<number> {
  const row = await env.DB.prepare(sql).bind(...params).first<{ n: number }>();
  return Number(row?.n ?? 0);
}

function registerDevice(uid: string, deviceId: string, token: string, platform = "android") {
  return request("/api/v1/devices", {
    method: "POST",
    uid,
    body: { deviceId, token, platform },
  });
}

function sendNotification(uid: string, key: string, body: Json, envOverride: Partial<Env> = {}) {
  return request("/api/v1/admin/notifications", {
    method: "POST",
    uid,
    key,
    body,
    envOverride,
  });
}

function parseRequestBody(body: unknown): Json {
  if (typeof body === "string") return JSON.parse(body) as Json;
  if (body instanceof ArrayBuffer) return JSON.parse(new TextDecoder().decode(body)) as Json;
  if (ArrayBuffer.isView(body)) {
    return JSON.parse(new TextDecoder().decode(new Uint8Array(body.buffer, body.byteOffset, body.byteLength))) as Json;
  }
  return JSON.parse(String(body)) as Json;
}

function installOAuthMock() {
  fetchMock
    .get("https://oauth2.googleapis.com")
    .intercept({ path: "/token", method: "POST" })
    .reply(
      200,
      JSON.stringify({ access_token: "test-google-access-token", expires_in: 3600, token_type: "Bearer" }),
      { headers: { "content-type": "application/json" } },
    );
}

function installFcmMock(
  calls: number,
  handler: (message: Json, request: { headers?: Record<string, string> | unknown }) => { status: number; body: Json },
) {
  const seen: Array<{ message: Json; headers: Record<string, string> }> = [];
  fetchMock
    .get("https://fcm.googleapis.com")
    .intercept({ path: `/v1/projects/${TEST_PROJECT}/messages:send`, method: "POST" })
    .reply((options) => {
      const message = parseRequestBody(options.body);
      const headers = (options.headers ?? {}) as Record<string, string>;
      seen.push({ message, headers });
      const outcome = handler(message, { headers });
      return {
        statusCode: outcome.status,
        data: JSON.stringify(outcome.body),
        responseOptions: { headers: { "content-type": "application/json" } },
      };
    })
    .times(calls);
  return seen;
}

function success(body: Json = { name: "projects/mother-india-test-project/messages/1" }) {
  return { status: 200, body };
}

beforeAll(() => {
  fetchMock.activate();
  fetchMock.disableNetConnect();
});

beforeEach(() => {
  clearFcmTokenCache();
});

describe("notification center and push delivery", () => {
  it("sends to all customers, stores the row first, pushes, and shows unread counts", async () => {
    expect((await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE)).status).toBe(201);
    expect((await registerDevice("dev-regular-b", "b-phone", TOKEN_B_PHONE)).status).toBe(201);

    const sentMessages: Json[] = [];
    installOAuthMock();
    installFcmMock(2, (message) => {
      sentMessages.push(message);
      return success();
    });

    const sent = await sendNotification(
      "dev-admin",
      "notif-all-1",
      {
        title: "Festival sweets",
        body: "Fresh Mysore pak from 8 AM.",
        kind: "festival",
        audience: "all",
        link: { screen: "offers" },
      },
      FCM_ENV,
    );
    expect(sent.status, JSON.stringify(sent.body)).toBe(201);
    expect(sent.body.replayed).toBe(false);
    expect(sent.body.notification.kind).toBe("festival");
    expect(sent.body.notification.audience).toBe("all");
    expect(sent.body.notification.deliveredCount).toBe(2);
    expect(sent.body.notification.failedCount).toBe(0);
    expect(sent.body.notification.deliveryTotal).toBe(2);
    expect(sent.body.deliveries).toHaveLength(2);
    expect(sent.body.deliveries.every((row: Json) => row.status === "delivered")).toBe(true);

    // Stored before push and visible in D1.
    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE id = ?", sent.body.notification.id)).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notification_deliveries")).toBe(2);

    // FCM request shape: routing data only, no sensitive account details, phone numbers, or token echo outside `token`.
    expect(sentMessages).toHaveLength(2);
    for (const body of sentMessages) {
      const message = body.message;
      expect(message.notification).toEqual({ title: "Festival sweets", body: "Fresh Mysore pak from 8 AM." });
      expect(message.data).toEqual({
        notificationId: sent.body.notification.id,
        kind: "festival",
        screen: "offers",
      });
      expect(JSON.stringify(message)).not.toContain("9000000003");
      expect(JSON.stringify(message)).not.toContain("balance");
    }
    expect(sent.raw).not.toContain(TOKEN_A_PHONE);
    expect(sent.raw).not.toContain(TOKEN_B_PHONE);

    const listA = await request("/api/v1/notifications", { uid: "dev-regular-a" });
    expect(listA.status).toBe(200);
    expect(listA.body.notifications).toHaveLength(1);
    expect(listA.body.notifications[0].id).toBe(sent.body.notification.id);
    expect(listA.body.notifications[0].read).toBe(false);
    expect(listA.body.notifications[0].link).toEqual({ screen: "offers" });
    expect(listA.body.notifications[0].createdAt).toEqual(expect.any(String));
    expect(JSON.stringify(listA.body)).not.toContain("targetUid");

    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(1);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-b" })).body.unreadCount).toBe(1);

    const adminList = await request("/api/v1/admin/notifications", { uid: "dev-admin" });
    expect(adminList.status).toBe(200);
    expect(adminList.body.notifications).toHaveLength(1);
    expect(adminList.body.notifications[0].deliveredCount).toBe(2);
    expect(adminList.body.notifications[0].failedCount).toBe(0);
    expect(adminList.raw).not.toContain(TOKEN_A_PHONE);
    expect(adminList.raw).not.toContain(TOKEN_B_PHONE);
  });

  it("sends to one customer only, enforces authz, and supports deep-link payloads", async () => {
    await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE);
    await registerDevice("dev-regular-b", "b-phone", TOKEN_B_PHONE);

    installOAuthMock();
    const fcm = installFcmMock(1, () => success());
    const sent = await sendNotification(
      "dev-admin",
      "notif-one-b",
      {
        title: "Your order is ready",
        body: "Pick up at the counter.",
        kind: "announcement",
        audience: "customer",
        targetUserId: "dev-regular-b",
        link: { screen: "order", orderId: "ord-123" },
      },
      FCM_ENV,
    );
    expect(sent.status, JSON.stringify(sent.body)).toBe(201);
    expect(sent.body.notification.targetUserId).toBe("dev-regular-b");
    expect(sent.body.notification.deliveryTotal).toBe(1);
    expect(sent.body.notification.deliveredCount).toBe(1);
    expect(sent.body.deliveries[0].deviceId).toBe("b-phone");
    expect(fcm).toHaveLength(1);
    expect(fcm[0]!.message.message.data).toEqual({
      notificationId: sent.body.notification.id,
      kind: "announcement",
      screen: "order",
      orderId: "ord-123",
    });

    // Customer A cannot see or read B's notification.
    const listA = await request("/api/v1/notifications", { uid: "dev-regular-a" });
    expect(listA.body.notifications).toHaveLength(0);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(0);
    const markA = await request(`/api/v1/notifications/${sent.body.notification.id}/read`, {
      method: "POST",
      uid: "dev-regular-a",
    });
    expect(markA.status).toBe(404);
    expect(markA.body.error).toBe("notification_not_found");

    // Customer B sees and reads it; A's state stays untouched.
    const listB = await request("/api/v1/notifications", { uid: "dev-regular-b" });
    expect(listB.body.notifications).toHaveLength(1);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-b" })).body.unreadCount).toBe(1);
    expect(
      (await request(`/api/v1/notifications/${sent.body.notification.id}/read`, { method: "POST", uid: "dev-regular-b" }))
        .status,
    ).toBe(200);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(0);

    // Only admins can send or list admin notifications.
    const regularSend = await sendNotification("dev-regular-a", "forbidden-send", {
      title: "Hi",
      body: "Not allowed",
      kind: "announcement",
      audience: "all",
    });
    expect(regularSend.status).toBe(403);
    expect(regularSend.body.error).toBe("forbidden_admin");
    expect((await request("/api/v1/admin/notifications", { uid: "dev-regular-a" })).status).toBe(403);
    expect((await request("/api/v1/admin/notifications")).status).toBe(401);
    expect((await request("/api/v1/notifications")).status).toBe(401);
    expect((await request("/api/v1/notifications/unread-count")).status).toBe(401);
    expect(
      (
        await request("/api/v1/devices", {
          method: "POST",
          body: { deviceId: "x", token: TOKEN_A_PHONE, platform: "android" },
        })
      ).status,
    ).toBe(401);

    // Input validation and link rules.
    const missingTarget = await sendNotification("dev-admin", "missing-target", {
      title: "Hi",
      body: "Hello",
      kind: "announcement",
      audience: "customer",
    });
    expect(missingTarget.status).toBe(400);
    expect((await sendNotification("dev-admin", "missing-order", {
      title: "Hi",
      body: "Hello",
      kind: "announcement",
      audience: "all",
      link: { screen: "order" },
    })).status).toBe(400);
    expect((await sendNotification("dev-admin", "missing-offer", {
      title: "Hi",
      body: "Hello",
      kind: "offer",
      audience: "all",
      link: { screen: "offer" },
    })).status).toBe(400);
    expect((await sendNotification("dev-admin", "too-long", {
      title: "x".repeat(121),
      body: "Hello",
      kind: "announcement",
      audience: "all",
    })).status).toBe(400);
    expect((await sendNotification("dev-admin", "ghost-target", {
      title: "Hi",
      body: "Hello",
      kind: "announcement",
      audience: "customer",
      targetUserId: "no-such-customer",
    })).status).toBe(404);
  });

  it("pages stably and makes mark-one and mark-all read idempotent", async () => {
    const ids: string[] = [];
    for (let i = 0; i < 5; i += 1) {
      const sent = await sendNotification("dev-admin", `page-send-${i}`, {
        title: `Update ${i}`,
        body: `Message number ${i}`,
        kind: i % 2 === 0 ? "announcement" : "offer",
        audience: "all",
      });
      expect(sent.status, JSON.stringify(sent.body)).toBe(201);
      ids.push(sent.body.notification.id);
    }
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(5);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(5);

    const page1 = await request("/api/v1/notifications?limit=2", { uid: "dev-regular-a" });
    expect(page1.status).toBe(200);
    expect(page1.body.notifications).toHaveLength(2);
    expect(page1.body.nextCursor).toEqual(expect.any(String));

    // Marking a read between pages must not shift the cursor window.
    const firstId = page1.body.notifications[0].id as string;
    const mark1 = await request(`/api/v1/notifications/${firstId}/read`, { method: "POST", uid: "dev-regular-a" });
    expect(mark1.status).toBe(200);
    expect(mark1.body.read).toBe(true);
    expect(mark1.body.readAt).toEqual(expect.any(String));
    expect(mark1.body.unreadCount).toBe(4);

    const markAgain = await request(`/api/v1/notifications/${firstId}/read`, { method: "POST", uid: "dev-regular-a" });
    expect(markAgain.status).toBe(200);
    expect(markAgain.body.readAt).toBe(mark1.body.readAt);
    expect(markAgain.body.unreadCount).toBe(4);

    const page2 = await request(`/api/v1/notifications?limit=2&cursor=${page1.body.nextCursor}`, {
      uid: "dev-regular-a",
    });
    expect(page2.status).toBe(200);
    expect(page2.body.notifications).toHaveLength(2);
    expect(page2.body.nextCursor).toEqual(expect.any(String));
    const page3 = await request(`/api/v1/notifications?limit=2&cursor=${page2.body.nextCursor}`, {
      uid: "dev-regular-a",
    });
    expect(page3.status).toBe(200);
    expect(page3.body.notifications).toHaveLength(1);
    expect(page3.body.nextCursor).toBeNull();

    const seen = [
      ...page1.body.notifications,
      ...page2.body.notifications,
      ...page3.body.notifications,
    ].map((row: Json) => row.id);
    expect(new Set(seen).size).toBe(5);
    expect(seen.sort()).toEqual([...ids].sort());

    const readAll = await request("/api/v1/notifications/read-all", { method: "POST", uid: "dev-regular-a" });
    expect(readAll.status).toBe(200);
    expect(readAll.body.marked).toBe(4);
    expect(readAll.body.unreadCount).toBe(0);
    const readAllAgain = await request("/api/v1/notifications/read-all", { method: "POST", uid: "dev-regular-a" });
    expect(readAllAgain.body.marked).toBe(0);
    expect(readAllAgain.body.unreadCount).toBe(0);

    // Customer B's unread state is independent.
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-b" })).body.unreadCount).toBe(5);

    expect((await request("/api/v1/notifications?limit=0", { uid: "dev-regular-a" })).status).toBe(400);
    expect((await request("/api/v1/notifications?limit=51", { uid: "dev-regular-a" })).status).toBe(400);
    expect((await request("/api/v1/notifications?cursor=not-a-cursor", { uid: "dev-regular-a" })).status).toBe(400);
  });

  it("replays admin sends idempotently and rate-limits bursts", async () => {
    const payload = {
      title: "Replay me",
      body: "Once only",
      kind: "announcement",
      audience: "all",
    };
    const first = await sendNotification("dev-admin", "send-replay", payload);
    expect(first.status, JSON.stringify(first.body)).toBe(201);
    expect(first.body.replayed).toBe(false);

    const replay = await sendNotification("dev-admin", "send-replay", payload);
    expect(replay.status).toBe(200);
    expect(replay.body.replayed).toBe(true);
    expect(replay.body.notification.id).toBe(first.body.notification.id);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);

    const changed = await sendNotification("dev-admin", "send-replay", { ...payload, title: "Changed" });
    expect(changed.status).toBe(409);
    expect(changed.body.error).toBe("idempotency_payload_conflict");

    const otherAdmin = await sendNotification("dev-admin-2", "send-replay", payload);
    expect(otherAdmin.status).toBe(409);
    expect(otherAdmin.body.error).toBe("idempotency_key_conflict");

    const missingKey = await request("/api/v1/admin/notifications", {
      method: "POST",
      uid: "dev-admin",
      body: payload,
    });
    expect(missingKey.status).toBe(400);
    expect(missingKey.body.error).toBe("idempotency_key_required");

    // First send counted toward the 20-per-minute admin limit.
    for (let i = 1; i < 20; i += 1) {
      const sent = await sendNotification("dev-admin", `burst-${i}`, { ...payload, title: `Burst ${i}` });
      expect(sent.status, JSON.stringify(sent.body)).toBe(201);
    }
    const limited = await sendNotification("dev-admin", "burst-over-limit", { ...payload, title: "Too many" });
    expect(limited.status).toBe(429);
    expect(limited.body.error).toBe("rate_limited");

    // A replay of an already-stored send still succeeds without creating a row.
    const stillReplay = await sendNotification("dev-admin", "send-replay", payload);
    expect(stillReplay.status).toBe(200);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(20);
  });

  it("registers devices idempotently, rotates tokens, isolates accounts, and unregisters cleanly", async () => {
    const first = await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE);
    expect(first.status).toBe(201);
    expect(first.body.device).toMatchObject({ deviceId: "a-phone", platform: "android", registered: true });
    expect(first.raw).not.toContain(TOKEN_A_PHONE);

    const second = await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE);
    expect(second.status).toBe(200);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE user_id = ?", "dev-regular-a")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE token = ?", TOKEN_A_PHONE)).toBe(1);

    // Token rotation on the same device updates the row instead of duplicating it.
    const rotated = await registerDevice("dev-regular-a", "a-phone", TOKEN_A_TABLET);
    expect(rotated.status).toBe(200);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE user_id = ? AND device_id = 'a-phone'", "dev-regular-a")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE token = ?", TOKEN_A_PHONE)).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE token = ?", TOKEN_A_TABLET)).toBe(1);

    // Multiple devices per customer.
    expect((await registerDevice("dev-regular-a", "a-tablet", TOKEN_A_PHONE, "android")).status).toBe(201);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE user_id = ?", "dev-regular-a")).toBe(2);

    // Another customer on the same install/token takes ownership without duplicates.
    const moved = await registerDevice("dev-regular-b", "a-phone", TOKEN_A_PHONE);
    expect(moved.status).toBe(201);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE token = ?", TOKEN_A_PHONE)).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE user_id = ? AND token = ?", "dev-regular-b", TOKEN_A_PHONE)).toBe(1);

    // A second device for B so ownership checks are meaningful.
    expect((await registerDevice("dev-regular-b", "b-phone", TOKEN_B_PHONE)).status).toBe(201);

    // A customer cannot unregister someone else's device.
    const foreign = await request("/api/v1/devices/b-phone", { method: "DELETE", uid: "dev-regular-a" });
    expect(foreign.status).toBe(200);
    expect(foreign.body.unregistered).toBe(false);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE user_id = 'dev-regular-b' AND device_id = 'b-phone'")).toBe(1);

    const own = await request("/api/v1/devices/b-phone", { method: "DELETE", uid: "dev-regular-b" });
    expect(own.status).toBe(200);
    expect(own.body.unregistered).toBe(true);
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE device_id = 'b-phone'")).toBe(0);
    const again = await request("/api/v1/devices/b-phone", { method: "DELETE", uid: "dev-regular-b" });
    expect(again.body.unregistered).toBe(false);

    // Stored device tokens never leak into audit text.
    const auditText = await env.DB.prepare("SELECT summary FROM audit WHERE entity = 'device'").all<{ summary: string }>();
    for (const row of auditText.results) {
      expect(row.summary).not.toContain(TOKEN_A_PHONE);
      expect(row.summary).not.toContain(TOKEN_A_TABLET);
    }
  });

  it("keeps a stored notification when some device pushes fail", async () => {
    await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE);
    await registerDevice("dev-regular-a", "a-tablet", TOKEN_A_TABLET);
    installOAuthMock();
    installFcmMock(2, (body) => {
      const token = body.message.token as string;
      if (token === TOKEN_A_TABLET) {
        return { status: 503, body: { error: { status: "UNAVAILABLE", message: "Try later" } } };
      }
      return success();
    });

    const sent = await sendNotification(
      "dev-admin",
      "partial-failure",
      { title: "Partial", body: "One of two devices fails", kind: "announcement", audience: "customer", targetUserId: "dev-regular-a" },
      FCM_ENV,
    );
    expect(sent.status, JSON.stringify(sent.body)).toBe(201);
    expect(sent.body.notification.deliveredCount).toBe(1);
    expect(sent.body.notification.failedCount).toBe(1);
    expect(sent.body.notification.skippedCount).toBe(0);
    expect(sent.body.deliveries).toEqual([
      { deviceId: "a-phone", platform: "android", status: "delivered", errorCode: null },
      { deviceId: "a-tablet", platform: "android", status: "failed", errorCode: "fcm_unavailable" },
    ]);

    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE id = ?", sent.body.notification.id)).toBe(1);
    expect((await request("/api/v1/notifications", { uid: "dev-regular-a" })).body.notifications).toHaveLength(1);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(1);
    // A transient failure does not mark the healthy-again token stale.
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens WHERE status = 'stale'")).toBe(0);

    const adminList = await request("/api/v1/admin/notifications", { uid: "dev-admin" });
    expect(adminList.body.notifications[0]).toMatchObject({
      deliveredCount: 1,
      failedCount: 1,
      deliveryTotal: 2,
    });
  });

  it("marks unregistered tokens stale and skips them on later sends", async () => {
    await registerDevice("dev-regular-a", "a-phone", TOKEN_BAD);
    installOAuthMock();
    installFcmMock(1, () => ({
      status: 404,
      body: {
        error: {
          status: "NOT_FOUND",
          message: "Requested entity was not found.",
          details: [{ errorCode: "UNREGISTERED" }],
        },
      },
    }));

    const first = await sendNotification(
      "dev-admin",
      "stale-first",
      { title: "First", body: "Attempt", kind: "announcement", audience: "customer", targetUserId: "dev-regular-a" },
      FCM_ENV,
    );
    expect(first.status).toBe(201);
    expect(first.body.notification.failedCount).toBe(1);
    expect(first.body.notification.deliveredCount).toBe(0);
    expect(first.body.deliveries[0]).toMatchObject({ deviceId: "a-phone", status: "failed", errorCode: "token_unregistered" });
    const tokenRow = await env.DB.prepare("SELECT status, stale_at, last_error, token FROM device_tokens WHERE device_id = 'a-phone'")
      .first<{ status: string; stale_at: number; last_error: string; token: string }>();
    expect(tokenRow?.status).toBe("stale");
    expect(tokenRow?.stale_at).toEqual(expect.any(Number));
    expect(tokenRow?.last_error).toBe("token_unregistered");
    expect(tokenRow?.token).toBe(TOKEN_BAD);

    // Second send must not contact FCM again; the outcome is recorded as skipped.
    clearFcmTokenCache();
    const second = await sendNotification(
      "dev-admin",
      "stale-second",
      { title: "Second", body: "Skip", kind: "announcement", audience: "customer", targetUserId: "dev-regular-a" },
      { ...FCM_ENV, FIREBASE_PROJECT_ID: "unused-project-for-skip" },
    );
    expect(second.status, JSON.stringify(second.body)).toBe(201);
    expect(second.body.notification.deliveredCount).toBe(0);
    expect(second.body.notification.failedCount).toBe(0);
    expect(second.body.notification.skippedCount).toBe(1);
    expect(second.body.deliveries[0]).toMatchObject({ deviceId: "a-phone", status: "skipped", errorCode: "token_stale" });

    // Re-registering the device with a fresh token reactivates it and pushes again.
    const refreshed = await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE);
    expect(refreshed.status).toBe(200);
    expect(
      await count("SELECT COUNT(*) AS n FROM device_tokens WHERE device_id = 'a-phone' AND status = 'active' AND stale_at IS NULL"),
    ).toBe(1);
    installOAuthMock();
    installFcmMock(1, () => success());
    const third = await sendNotification(
      "dev-admin",
      "stale-third",
      { title: "Third", body: "Delivered", kind: "announcement", audience: "customer", targetUserId: "dev-regular-a" },
      FCM_ENV,
    );
    expect(third.status, JSON.stringify(third.body)).toBe(201);
    expect(third.body.notification.deliveredCount).toBe(1);
    expect(third.body.notification.skippedCount).toBe(0);
  });

  it("stores the notification and reports push_not_configured when FCM secrets are absent", async () => {
    await registerDevice("dev-regular-a", "a-phone", TOKEN_A_PHONE);
    const sent = await sendNotification("dev-admin", "no-fcm", {
      title: "In-app only",
      body: "Still visible on the phone",
      kind: "offer",
      audience: "customer",
      targetUserId: "dev-regular-a",
    });
    expect(sent.status, JSON.stringify(sent.body)).toBe(201);
    expect(sent.body.notification.deliveredCount).toBe(0);
    expect(sent.body.notification.failedCount).toBe(1);
    expect(sent.body.deliveries[0]).toMatchObject({ status: "failed", errorCode: "push_not_configured" });
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(1);
  });

  it("lets a customer with no registered device read in-app notifications", async () => {
    expect(await count("SELECT COUNT(*) AS n FROM device_tokens")).toBe(0);
    const sent = await sendNotification("dev-admin", "no-device", {
      title: "Counter closed tomorrow",
      body: "We reopen on Monday at 8 AM.",
      kind: "announcement",
      audience: "all",
    });
    expect(sent.status).toBe(201);
    expect(sent.body.notification.deliveryTotal).toBe(0);
    const list = await request("/api/v1/notifications", { uid: "dev-regular-a" });
    expect(list.body.notifications).toHaveLength(1);
    expect(list.body.notifications[0].title).toBe("Counter closed tomorrow");
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-a" })).body.unreadCount).toBe(1);
  });
});
