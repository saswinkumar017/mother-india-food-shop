import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";

const BASE = "https://api.local";
const PICKUP = new Date(Date.now() + 3_600_000).toISOString();

type Json = Record<string, any>;

interface RequestOptions {
  method?: string;
  body?: unknown;
  uid?: string;
  key?: string;
  headers?: Record<string, string>;
  envOverride?: Partial<Env>;
}

async function request(path: string, options: RequestOptions = {}): Promise<{ status: number; body: Json }> {
  const headers: Record<string, string> = { ...options.headers };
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
  return { status: response.status, body };
}

async function ledgerRows(uid: string): Promise<Array<Record<string, any>>> {
  const result = await env.DB.prepare("SELECT * FROM ledger WHERE user_id = ? ORDER BY created_at, id")
    .bind(uid)
    .all<Record<string, any>>();
  return result.results;
}

async function count(sql: string, ...params: unknown[]): Promise<number> {
  const row = await env.DB.prepare(sql).bind(...params).first<{ n: number }>();
  return Number(row?.n ?? 0);
}

async function placeOrder(uid: string, key: string, qty = 2) {
  return request("/api/v1/orders", {
    method: "POST",
    uid,
    key,
    body: {
      userId: uid,
      items: [{ productId: "home-murukku", qty }],
      pickupAt: PICKUP,
      note: "",
    },
  });
}

async function transition(orderId: string, status: string, key: string, uid = "dev-admin") {
  return request(`/api/v1/orders/${orderId}/status`, {
    method: "POST",
    uid,
    key,
    body: { status },
  });
}

async function completeOrder(orderId: string, prefix: string) {
  expect((await transition(orderId, "confirmed", `${prefix}-confirm`)).status).toBe(201);
  expect((await transition(orderId, "ready", `${prefix}-ready`)).status).toBe(201);
  return transition(orderId, "completed", `${prefix}-complete`);
}

describe("Worker API", () => {
  it("answers health publicly and denies missing, malformed and deployed dev auth", async () => {
    const health = await request("/api/v1/health");
    expect(health.status).toBe(200);
    expect(health.body.ok).toBe(true);

    expect((await request("/api/v1/me")).status).toBe(401);
    expect((await request("/api/v1/me", { uid: "not valid uid!" })).status).toBe(401);
    expect((await request("/api/v1/me", { uid: "ghost-user" })).status).toBe(401);
    expect(
      (await request("/api/v1/me", { headers: { authorization: "Bearer definitely-not-a-jwt" } })).status,
    ).toBe(401);

    const deployed = await request("/api/v1/me", {
      uid: "dev-admin",
      envOverride: { DEPLOY_ENV: "production" },
    });
    expect(deployed.status).toBe(401);

    const flagOff = await request("/api/v1/me", {
      uid: "dev-admin",
      envOverride: { ALLOW_DEV_AUTH: "0" },
    });
    expect(flagOff.status).toBe(401);

    const allowed = await request("/api/v1/me", { uid: "dev-admin" });
    expect(allowed.status).toBe(200);
    expect(allowed.body.session.role).toBe("admin");
  });

  it("creates an order once per actor+operation+key and replays durably", async () => {
    const first = await placeOrder("dev-regular-a", "order-durable-1");
    expect(first.status, JSON.stringify(first.body)).toBe(201);
    expect(first.body.replayed).toBe(false);
    expect(first.body.order.status).toBe("placed");
    expect(first.body.order.items).toHaveLength(1);
    const orderId = first.body.order.id;

    const replay = await placeOrder("dev-regular-a", "order-durable-1");
    expect(replay.status).toBe(200);
    expect(replay.body.replayed).toBe(true);
    expect(replay.body.order.id).toBe(orderId);
    expect(replay.body.order.items[0].qty).toBe(first.body.order.items[0].qty);

    expect(await count("SELECT COUNT(*) AS n FROM orders WHERE user_id = ?", "dev-regular-a")).toBe(1);
    expect(
      await count("SELECT COUNT(*) AS n FROM idempotency WHERE operation = 'order' AND idem_key = ?", "order-durable-1"),
    ).toBe(1);

    const changedPayload = await placeOrder("dev-regular-a", "order-durable-1", 3);
    expect(changedPayload.status).toBe(409);
    expect(changedPayload.body.error).toBe("idempotency_payload_conflict");

    const secondIntent = await placeOrder("dev-regular-a", "order-durable-2", 2);
    expect(secondIntent.status).toBe(201);
    expect(secondIntent.body.order.id).not.toBe(orderId);
    expect(await count("SELECT COUNT(*) AS n FROM orders WHERE user_id = ?", "dev-regular-a")).toBe(2);
    // Placing an order never charges the customer.
    expect(await ledgerRows("dev-regular-a")).toHaveLength(0);
  });

  it("charges only on completion and keeps each charge's balanceAfter", async () => {
    const first = await placeOrder("dev-regular-a", "charge-order-1", 1);
    const second = await placeOrder("dev-regular-a", "charge-order-2", 3);
    expect(first.status).toBe(201);
    expect(second.status).toBe(201);
    expect(await ledgerRows("dev-regular-a")).toHaveLength(0);

    expect((await completeOrder(first.body.order.id, "charge-1")).status).toBe(201);
    expect((await completeOrder(second.body.order.id, "charge-2")).status).toBe(201);

    const rows = await ledgerRows("dev-regular-a");
    const charges = rows.filter((row) => row.type === "charge");
    expect(charges).toHaveLength(2);

    const firstCharge = charges.find((row) => row.order_id === first.body.order.id);
    const secondCharge = charges.find((row) => row.order_id === second.body.order.id);
    expect(firstCharge?.charge_paise).toBe(first.body.order.totalPaise);
    // The older charge keeps the balance after it was posted, not zero.
    expect(firstCharge?.balance_after_paise).toBe(first.body.order.totalPaise);
    expect(secondCharge?.balance_after_paise).toBe(first.body.order.totalPaise + second.body.order.totalPaise);

    const customer = await env.DB.prepare("SELECT balance_paise FROM customers WHERE uid = ?")
      .bind("dev-regular-a")
      .first<{ balance_paise: number }>();
    expect(customer?.balance_paise).toBe(first.body.order.totalPaise + second.body.order.totalPaise);

    const repeat = await transition(first.body.order.id, "completed", "charge-1-another-key");
    expect(repeat.status).toBe(409);
    expect(repeat.body.error).toBe("invalid_transition");
    expect((await ledgerRows("dev-regular-a")).filter((row) => row.type === "charge")).toHaveLength(2);
  });

  it("applies full and partial settlement math including odd-paise flooring", async () => {
    const adjustment = await request("/api/v1/adjustments", {
      method: "POST",
      uid: "dev-admin",
      key: "wave6-adjustment",
      body: { userId: "dev-regular-a", chargePaise: 200009, note: "Synthetic tab" },
    });
    expect(adjustment.status).toBe(201);
    expect(adjustment.body.entry.chargePaise).toBe(200009);
    const oldest = Date.parse(adjustment.body.entry.createdAt);

    const partial = await request("/api/v1/settlements", {
      method: "POST",
      uid: "dev-admin",
      key: "wave6-partial",
      body: { userId: "dev-regular-a", mode: "partial", paidPaise: 50000, method: "cash", note: "" },
    });
    expect(partial.status).toBe(201);
    expect(partial.body.entry.discountPaise).toBe(0);
    expect(partial.body.entry.paidPaise).toBe(50000);
    expect(partial.body.entry.balanceAfterPaise).toBe(150009);
    const afterPartial = await env.DB.prepare("SELECT oldest_unpaid_at FROM customers WHERE uid = ?")
      .bind("dev-regular-a")
      .first<{ oldest_unpaid_at: number }>();
    expect(afterPartial?.oldest_unpaid_at).toBe(oldest);

    const full = await request("/api/v1/settlements", {
      method: "POST",
      uid: "dev-admin",
      key: "wave6-full",
      body: { userId: "dev-regular-a", mode: "full", method: "upi", note: "" },
    });
    expect(full.status).toBe(201);
    expect(full.body.entry.discountPaise).toBe(15000);
    expect(full.body.entry.paidPaise).toBe(135009);
    expect(full.body.entry.balanceAfterPaise).toBe(0);

    const rows = await ledgerRows("dev-regular-a");
    expect(rows).toHaveLength(3);
    expect(rows.filter((row) => row.type === "settlement")).toHaveLength(2);
    const cleared = await env.DB.prepare("SELECT balance_paise, oldest_unpaid_at FROM customers WHERE uid = ?")
      .bind("dev-regular-a")
      .first<{ balance_paise: number; oldest_unpaid_at: number | null }>();
    expect(cleared?.balance_paise).toBe(0);
    expect(cleared?.oldest_unpaid_at).toBeNull();

    const replay = await request("/api/v1/settlements", {
      method: "POST",
      uid: "dev-admin",
      key: "wave6-full",
      body: { userId: "dev-regular-a", mode: "full", method: "upi", note: "" },
    });
    expect(replay.status).toBe(200);
    expect(replay.body.replayed).toBe(true);
    expect(replay.body.entry.id).toBe(full.body.entry.id);
    expect(await ledgerRows("dev-regular-a")).toHaveLength(3);
  });

  it("rejects a key replayed for another account or another actor", async () => {
    for (const uid of ["dev-regular-a", "dev-regular-b"]) {
      const adjustment = await request("/api/v1/adjustments", {
        method: "POST",
        uid: "dev-admin",
        key: `conflict-adjust-${uid}`,
        body: { userId: uid, chargePaise: 10000, note: "Synthetic tab" },
      });
      expect(adjustment.status).toBe(201);
    }

    const first = await request("/api/v1/settlements", {
      method: "POST",
      uid: "dev-admin",
      key: "shared-settlement-key",
      body: { userId: "dev-regular-a", mode: "partial", paidPaise: 1000, method: "cash", note: "" },
    });
    expect(first.status).toBe(201);

    const otherAccount = await request("/api/v1/settlements", {
      method: "POST",
      uid: "dev-admin",
      key: "shared-settlement-key",
      body: { userId: "dev-regular-b", mode: "partial", paidPaise: 1000, method: "cash", note: "" },
    });
    expect(otherAccount.status).toBe(409);
    expect(otherAccount.body.error).toBe("idempotency_payload_conflict");

    const otherActor = await request("/api/v1/settlements", {
      method: "POST",
      uid: "dev-admin-2",
      key: "shared-settlement-key",
      body: { userId: "dev-regular-a", mode: "partial", paidPaise: 1000, method: "cash", note: "" },
    });
    expect(otherActor.status).toBe(409);
    expect(otherActor.body.error).toBe("idempotency_key_conflict");

    expect(
      await count("SELECT COUNT(*) AS n FROM idempotency WHERE operation = 'settlement' AND idem_key = ?", "shared-settlement-key"),
    ).toBe(1);
  });
});

describe("CORS origins", () => {
  async function preflight(origin: string) {
    return app.request(
      BASE + "/api/v1/prices",
      {
        method: "OPTIONS",
        headers: { Origin: origin, "Access-Control-Request-Method": "GET" },
      },
      env as Env,
    );
  }

  it("reflects production and any localhost dev origin, never arbitrary origins", async () => {
    for (const origin of [
      "https://mother-india-food-shop.vercel.app",
      "http://localhost:3000",
      "http://localhost:3105",
      "http://127.0.0.1:3120",
    ]) {
      const res = await preflight(origin);
      expect(res.headers.get("access-control-allow-origin"), origin).toBe(origin);
    }
    for (const origin of ["https://evil.example", "http://localhost.evil.example", "https://shop.localhost.evil.com"]) {
      const res = await preflight(origin);
      expect(res.headers.get("access-control-allow-origin"), origin).not.toBe(origin);
    }
  });
});
