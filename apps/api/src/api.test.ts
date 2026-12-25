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
async function request(
  path: string,
  options: RequestOptions = {},
): Promise<{ status: number; body: Json }> {
  const headers: Record<string, string> = { ...options.headers };
  if (options.body !== undefined) headers["content-type"] = "application/json";
  if (options.uid) headers["x-dev-uid"] = options.uid;
  if (options.key) headers["Idempotency-Key"] = options.key;
  const response = await app.request(
    BASE + path,
    {
      method: options.method ?? "GET",
      headers,
      body:
        options.body === undefined ? undefined : JSON.stringify(options.body),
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
async function count(sql: string, ...params: unknown[]): Promise<number> {
  const row = await env.DB.prepare(sql)
    .bind(...params)
    .first<{ n: number }>();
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
async function transition(
  orderId: string,
  status: string,
  key: string,
  uid = "dev-admin",
) {
  return request(`/api/v1/orders/${orderId}/status`, {
    method: "POST",
    uid,
    key,
    body: { status },
  });
}
async function completeOrder(orderId: string, prefix: string) {
  expect(
    (await transition(orderId, "confirmed", `${prefix}-confirm`)).status,
  ).toBe(201);
  expect((await transition(orderId, "ready", `${prefix}-ready`)).status).toBe(
    201,
  );
  return transition(orderId, "completed", `${prefix}-complete`);
}
describe("Worker API", () => {
  it("answers health publicly and denies missing, malformed and deployed dev auth", async () => {
    const health = await request("/api/v1/health");
    expect(health.status).toBe(200);
    expect(health.body.ok).toBe(true);
    expect((await request("/api/v1/me")).status).toBe(401);
    expect(
      (await request("/api/v1/me", { uid: "not valid uid!" })).status,
    ).toBe(401);
    expect((await request("/api/v1/me", { uid: "ghost-user" })).status).toBe(
      401,
    );
    expect(
      (
        await request("/api/v1/me", {
          headers: { authorization: "Bearer definitely-not-a-jwt" },
        })
      ).status,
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
    expect(
      await count(
        "SELECT COUNT(*) AS n FROM orders WHERE user_id = ?",
        "dev-regular-a",
      ),
    ).toBe(1);
    expect(
      await count(
        "SELECT COUNT(*) AS n FROM idempotency WHERE operation = 'order' AND idem_key = ?",
        "order-durable-1",
      ),
    ).toBe(1);
    const changedPayload = await placeOrder(
      "dev-regular-a",
      "order-durable-1",
      3,
    );
    expect(changedPayload.status).toBe(409);
    expect(changedPayload.body.error).toBe("idempotency_payload_conflict");
    const secondIntent = await placeOrder(
      "dev-regular-a",
      "order-durable-2",
      2,
    );
    expect(secondIntent.status).toBe(201);
    expect(secondIntent.body.order.id).not.toBe(orderId);
    expect(
      await count(
        "SELECT COUNT(*) AS n FROM orders WHERE user_id = ?",
        "dev-regular-a",
      ),
    ).toBe(2);
  });
  it("completes orders without money side effects and removes settlement routes", async () => {
    const first = await placeOrder("dev-regular-a", "complete-order-1", 1);
    const second = await placeOrder("dev-regular-a", "complete-order-2", 3);
    expect(first.status).toBe(201);
    expect(second.status).toBe(201);
    expect(
      (await completeOrder(first.body.order.id, "complete-1")).status,
    ).toBe(201);
    expect(
      (await completeOrder(second.body.order.id, "complete-2")).status,
    ).toBe(201);
    expect(
      await count(
        "SELECT COUNT(*) AS n FROM orders WHERE status = 'completed' AND user_id = ?",
        "dev-regular-a",
      ),
    ).toBe(2);
    const repeat = await transition(
      first.body.order.id,
      "completed",
      "complete-another-key",
    );
    expect(repeat.status).toBe(409);
    expect(repeat.body.error).toBe("invalid_transition");
    expect(
      (
        await request("/api/v1/settlements", {
          method: "POST",
          uid: "dev-admin",
          key: "legacy-settlement",
          body: {
            userId: "dev-regular-a",
            mode: "full",
            method: "cash",
            note: "",
          },
        })
      ).status,
    ).toBe(404);
    expect(
      (
        await request(
          "/api/v1/admin/settlements/preview?userId=dev-regular-a",
          { uid: "dev-admin" },
        )
      ).status,
    ).toBe(404);
    expect(
      (
        await request("/api/v1/adjustments", {
          method: "POST",
          uid: "dev-admin",
          key: "legacy-adjustment",
          body: { userId: "dev-regular-a", chargePaise: 1000, note: "Legacy" },
        })
      ).status,
    ).toBe(404);
    expect(
      (await request("/api/v1/admin/ledger", { uid: "dev-admin" })).status,
    ).toBe(404);
    expect((await request("/api/v1/content/offers_regular")).status).toBe(404);
  });
  it("serializes order items and status history consistently on batched reads", async () => {
    const twoLine = await request("/api/v1/orders", {
      method: "POST",
      uid: "dev-regular-a",
      key: "batch-order-two-lines",
      body: {
        userId: "dev-regular-a",
        items: [
          { productId: "home-murukku", qty: 1 },
          { productId: "coconut-bun-300", qty: 2 },
        ],
        pickupAt: PICKUP,
        note: "",
      },
    });
    expect(twoLine.status, JSON.stringify(twoLine.body)).toBe(201);
    const orderId = twoLine.body.order.id as string;
    expect(twoLine.body.order.items.map((item: Json) => item.productId)).toEqual([
      "home-murukku",
      "coconut-bun-300",
    ]);
    expect((await transition(orderId, "confirmed", "batch-confirm")).status).toBe(201);
    const ready = await transition(orderId, "ready", "batch-ready");
    expect(ready.status, JSON.stringify(ready.body)).toBe(201);
    expect(ready.body.order.statusHistory.map((event: Json) => event.status)).toEqual([
      "placed",
      "confirmed",
      "ready",
    ]);

    const other = await placeOrder("dev-regular-a", "batch-order-other", 1);
    expect(other.status, JSON.stringify(other.body)).toBe(201);

    const list = await request("/api/v1/orders", { uid: "dev-regular-a" });
    expect(list.status).toBe(200);
    expect(list.body.orders).toHaveLength(2);
    const batched = list.body.orders.find((order: Json) => order.id === orderId);
    expect(batched.items.map((item: Json) => item.productId)).toEqual([
      "home-murukku",
      "coconut-bun-300",
    ]);
    expect(batched.statusHistory.map((event: Json) => event.status)).toEqual([
      "placed",
      "confirmed",
      "ready",
    ]);
    for (const event of batched.statusHistory) {
      expect(typeof event.at).toBe("string");
    }
    const otherListed = list.body.orders.find((order: Json) => order.id === other.body.order.id);
    expect(otherListed.items).toHaveLength(1);
    expect(otherListed.statusHistory.map((event: Json) => event.status)).toEqual(["placed"]);

    const me = await request("/api/v1/me", { uid: "dev-regular-a" });
    expect(me.status).toBe(200);
    expect(me.body.orders).toEqual(list.body.orders);
    const detail = await request("/api/v1/admin/customers/dev-regular-a", {
      uid: "dev-admin",
    });
    expect(detail.status).toBe(200);
    expect(detail.body.orders).toEqual(list.body.orders);
    const adminOrders = await request("/api/v1/admin/orders", { uid: "dev-admin" });
    expect(adminOrders.status).toBe(200);
    expect(adminOrders.body.orders.find((order: Json) => order.id === orderId)).toEqual(batched);
  });
  it("gives new and regular customers the same catalogue, prices and offers", async () => {
    const menu = await request("/api/v1/content/menu");
    expect(menu.status).toBe(200);
    expect(menu.body.payload.products.length).toBeGreaterThan(0);
    for (const product of menu.body.payload.products) {
      expect(product).not.toHaveProperty("regularPricePaise");
    }
    const offers = await request("/api/v1/offers");
    expect(offers.status).toBe(200);
    expect(offers.body.offers.length).toBeGreaterThan(0);
    for (const offer of offers.body.offers) {
      expect(offer).not.toHaveProperty("audience");
    }
    const publicOffers = await request("/api/v1/content/offers");
    expect(publicOffers.body.payload.offers).toEqual(offers.body.offers);
    const anonymousPrices = await request("/api/v1/prices");
    expect(anonymousPrices.status).toBe(200);
    expect(anonymousPrices.body).not.toHaveProperty("isRegular");
    for (const uid of ["dev-regular-a", "dev-regular-b"]) {
      const me = await request("/api/v1/me", { uid });
      expect(me.status).toBe(200);
      expect(me.body.session.role).toBe("regular");
      expect(me.body).not.toHaveProperty("balancePaise");
      expect(me.body).not.toHaveProperty("ledger");
      expect(me.body.customer).not.toHaveProperty("balancePaise");
      expect(me.body.customer).not.toHaveProperty("hasBalance");
      expect(me.body.customer).not.toHaveProperty("oldestUnpaidAt");
      expect((await request("/api/v1/prices", { uid })).body).toEqual(
        anonymousPrices.body,
      );
    }
    const dashboard = await request("/api/v1/admin/dashboard", {
      uid: "dev-admin",
    });
    expect(dashboard.status).toBe(200);
    expect(dashboard.body).not.toHaveProperty("totalOutstandingPaise");
    expect(dashboard.body).not.toHaveProperty("recentSettlements");
    expect(dashboard.body.activeCustomers).toBeGreaterThanOrEqual(2);
    const detail = await request("/api/v1/admin/customers/dev-regular-a", {
      uid: "dev-admin",
    });
    expect(detail.status).toBe(200);
    expect(detail.body).not.toHaveProperty("ledger");
    expect(detail.body.customer).not.toHaveProperty("balancePaise");
  });
  it("gives developers admin access, usage visibility and protected user management", async () => {
    const me = await request("/api/v1/me", { uid: "dev-developer" });
    expect(me.status).toBe(200);
    expect(me.body.session.role).toBe("developer");
    expect(me.body.session.isAdmin).toBe(true);
    expect(me.body.customer.role).toBe("developer");

    const dashboard = await request("/api/v1/admin/dashboard", { uid: "dev-developer" });
    expect(dashboard.status).toBe(200);

    const usage = await request("/api/v1/admin/cloudflare-usage", { uid: "dev-developer" });
    expect(usage.status).toBe(200);
    expect(usage.body.day).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    expect(usage.body.apiRequestsToday).toBeGreaterThan(0);
    expect(usage.body.limits.workerRequestsPerDay).toBe(100000);
    expect(usage.body.limits.d1RowsReadPerDay).toBe(5000000);
    expect((await request("/api/v1/admin/cloudflare-usage", { uid: "dev-regular-a" })).status).toBe(403);

    const customers = await request("/api/v1/admin/customers", { uid: "dev-developer" });
    expect(customers.status).toBe(200);
    expect(customers.body.customers.find((row: Json) => row.uid === "dev-developer")?.role).toBe("developer");

    const protectedSelf = await request("/api/v1/admin/customers/dev-developer", {
      method: "PATCH",
      uid: "dev-developer",
      key: "developer-self-patch",
      body: { isActive: false },
    });
    expect(protectedSelf.status).toBe(403);
    expect(protectedSelf.body.error).toBe("protected_account");
    const protectedAdmin = await request("/api/v1/admin/customers/dev-admin", {
      method: "DELETE",
      uid: "dev-developer",
      key: "developer-delete-admin",
    });
    expect(protectedAdmin.status).toBe(403);
    expect(protectedAdmin.body.error).toBe("protected_account");
    const invalidRole = await request("/api/v1/admin/customers/dev-regular-a", {
      method: "PATCH",
      uid: "dev-admin",
      key: "invalid-role-patch",
      body: { role: "owner" },
    });
    expect(invalidRole.status).toBe(400);

    const created = await request("/api/v1/admin/customers", {
      method: "POST",
      uid: "dev-developer",
      key: "developer-create-remove",
      body: { name: "Temporary User", phone: "9000000099", role: "regular" },
    });
    expect(created.status, JSON.stringify(created.body)).toBe(201);
    const removed = await request("/api/v1/admin/customers/" + created.body.item.uid, {
      method: "DELETE",
      uid: "dev-developer",
      key: "developer-remove-user",
    });
    expect(removed.status, JSON.stringify(removed.body)).toBe(200);
    expect(await count("SELECT COUNT(*) AS n FROM customers WHERE uid = ?", created.body.item.uid)).toBe(0);
  });
  it("blocks sold-out and temporarily unavailable products and restores availability", async () => {
    const menu = await request("/api/v1/content/menu");
    const murukku = menu.body.payload.products.find(
      (product: Json) => product.id === "home-murukku",
    );
    expect(murukku.availability).toBe("available");
    expect(murukku.isAvailable).toBe(true);
    const soldOut = await request("/api/v1/admin/products/home-murukku", {
      method: "PATCH",
      uid: "dev-admin",
      key: "availability-sold-out",
      body: { availability: "sold_out" },
    });
    expect(soldOut.status, JSON.stringify(soldOut.body)).toBe(200);
    expect(soldOut.body.item.availability).toBe("sold_out");
    expect(soldOut.body.item.isAvailable).toBe(false);
    const afterSoldOut = await request("/api/v1/content/menu");
    const soldOutProduct = afterSoldOut.body.payload.products.find(
      (product: Json) => product.id === "home-murukku",
    );
    expect(soldOutProduct.availability).toBe("sold_out");
    expect(soldOutProduct.isAvailable).toBe(false);
    const blockedSoldOut = await placeOrder("dev-regular-a", "order-sold-out");
    expect(blockedSoldOut.status).toBe(409);
    expect(blockedSoldOut.body.error).toBe("product_unavailable");
    const temporary = await request("/api/v1/admin/products/home-murukku", {
      method: "PATCH",
      uid: "dev-admin",
      key: "availability-temporary",
      body: { availability: "temporarily_unavailable" },
    });
    expect(temporary.status, JSON.stringify(temporary.body)).toBe(200);
    expect(temporary.body.item.availability).toBe("temporarily_unavailable");
    const blockedTemporary = await placeOrder(
      "dev-regular-a",
      "order-temporarily-unavailable",
    );
    expect(blockedTemporary.status).toBe(409);
    expect(blockedTemporary.body.error).toBe("product_unavailable");
    const restored = await request("/api/v1/admin/products/home-murukku", {
      method: "PATCH",
      uid: "dev-admin",
      key: "availability-restored",
      body: { availability: "available" },
    });
    expect(restored.status).toBe(200);
    expect(restored.body.item.isAvailable).toBe(true);
    expect((await placeOrder("dev-regular-a", "order-restored")).status).toBe(
      201,
    );
  });
  it("applies explicit availability actions, validates bodies and explains stale carts", async () => {
    const rejectedAdmin = await request(
      "/api/v1/admin/products/home-murukku/availability",
      {
        method: "POST",
        uid: "dev-regular-a",
        key: "availability-action-non-admin",
        body: { availability: "sold_out" },
      },
    );
    expect(rejectedAdmin.status).toBe(403);

    const soldOut = await request(
      "/api/v1/admin/products/home-murukku/availability",
      {
        method: "POST",
        uid: "dev-admin",
        key: "availability-action-sold-out",
        body: { availability: "sold_out" },
      },
    );
    expect(soldOut.status, JSON.stringify(soldOut.body)).toBe(200);
    expect(soldOut.body.product.availability).toBe("sold_out");
    expect(soldOut.body.product.isAvailable).toBe(false);

    const publicMenu = await request("/api/v1/catalog");
    expect(publicMenu.status).toBe(200);
    const publicProduct = publicMenu.body.products.find(
      (product: Json) => product.id === "home-murukku",
    );
    expect(publicProduct.availability).toBe("sold_out");
    expect(publicProduct.isAvailable).toBe(false);

    // A stale mixed cart is rejected as a whole (no partial order) and the
    // response names the changed line so the app can explain it.
    const stale = await request("/api/v1/orders", {
      method: "POST",
      uid: "dev-regular-a",
      key: "order-stale-mixed-cart",
      body: {
        userId: "dev-regular-a",
        items: [
          { productId: "coconut-bun-300", qty: 1 },
          { productId: "home-murukku", qty: 2 },
        ],
        pickupAt: PICKUP,
        note: "",
      },
    });
    expect(stale.status).toBe(409);
    expect(stale.body.error).toBe("product_unavailable");
    expect(stale.body.message).toContain("Home Murukku");
    expect(stale.body.message).toContain("sold out");
    expect(stale.body.details).toMatchObject({
      productId: "home-murukku",
      productName: "Home Murukku",
      availability: "sold_out",
    });
    expect(
      await count(
        "SELECT COUNT(*) AS n FROM orders WHERE idempotency_key = ?",
        "order-stale-mixed-cart",
      ),
    ).toBe(0);

    const temporary = await request(
      "/api/v1/admin/products/home-murukku/availability",
      {
        method: "POST",
        uid: "dev-admin",
        key: "availability-action-temporary",
        body: { availability: "temporarily_unavailable" },
      },
    );
    expect(temporary.status, JSON.stringify(temporary.body)).toBe(200);
    expect(temporary.body.product.availability).toBe(
      "temporarily_unavailable",
    );
    expect(temporary.body.product.isAvailable).toBe(false);

    const invalid = await request(
      "/api/v1/admin/products/home-murukku/availability",
      {
        method: "POST",
        uid: "dev-admin",
        key: "availability-action-invalid",
        body: { availability: "maybe" },
      },
    );
    expect(invalid.status).toBe(400);
    expect(invalid.body.error).toBe("validation_error");
    const extraKey = await request(
      "/api/v1/admin/products/home-murukku/availability",
      {
        method: "POST",
        uid: "dev-admin",
        key: "availability-action-extra",
        body: { availability: "available", note: "extra" },
      },
    );
    expect(extraKey.status).toBe(400);

    const blockedTemporary = await request("/api/v1/orders", {
      method: "POST",
      uid: "dev-regular-a",
      key: "order-temporarily-unavailable-action",
      body: {
        userId: "dev-regular-a",
        items: [{ productId: "home-murukku", qty: 1 }],
        pickupAt: PICKUP,
        note: "",
      },
    });
    expect(blockedTemporary.status).toBe(409);
    expect(blockedTemporary.body.error).toBe("product_unavailable");
    expect(blockedTemporary.body.details).toMatchObject({
      productId: "home-murukku",
      availability: "temporarily_unavailable",
    });

    // A body-less action keeps the legacy two-state toggle and restores the
    // product so the rest of the suite and the customer menu stay clean.
    const toggled = await request(
      "/api/v1/admin/products/home-murukku/availability",
      {
        method: "POST",
        uid: "dev-admin",
        key: "availability-action-toggle",
      },
    );
    expect(toggled.status, JSON.stringify(toggled.body)).toBe(200);
    expect(toggled.body.product.availability).toBe("available");
    expect(toggled.body.product.isAvailable).toBe(true);
    expect((await placeOrder("dev-regular-a", "order-restored-action")).status).toBe(
      201,
    );
  });
  it("stores public WhatsApp and UPI settings and rejects a malformed UPI id", async () => {
    const settings = await request("/api/v1/admin/settings", {
      uid: "dev-admin",
    });
    expect(settings.status).toBe(200);
    expect(settings.body.upiId).toBe("uvijayaragavan03@okaxis");
    expect(settings.body.whatsappNumber).toBe("8667834495");
    const rejected = await request("/api/v1/admin/settings/shop", {
      method: "PATCH",
      uid: "dev-admin",
      key: "settings-bad-upi",
      body: { upiId: "not-a-vpa" },
    });
    expect(rejected.status).toBe(400);
    const saved = await request("/api/v1/admin/settings/shop", {
      method: "PATCH",
      uid: "dev-admin",
      key: "settings-good-upi",
      body: { upiId: "shop@okaxis" },
    });
    expect(saved.status, JSON.stringify(saved.body)).toBe(200);
    expect(saved.body.settings.upiId).toBe("shop@okaxis");
    const publicShop = await request("/api/v1/content/shop");
    expect(publicShop.body.payload.upiId).toBe("shop@okaxis");
  });
  it("lets admins upload campaign images and serves them publicly", async () => {
    // Smallest valid 1x1 PNG.
    const png = Uint8Array.from(
      atob("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="),
      (char) => char.charCodeAt(0),
    );
    const upload = async (uid: string | undefined, bytes: Uint8Array, type: string) => {
      const headers: Record<string, string> = { "content-type": type };
      if (uid) headers["x-dev-uid"] = uid;
      return app.request(
        BASE + "/api/v1/admin/media",
        { method: "POST", headers, body: bytes },
        { ...env } as Env,
      );
    };
    expect((await upload(undefined, png, "image/png")).status).toBe(401);
    expect((await upload("dev-regular-a", png, "image/png")).status).toBe(403);
    const bad = await upload("dev-admin", new TextEncoder().encode("not an image"), "image/png");
    expect(bad.status).toBe(415);
    expect((await bad.json() as Json).error).toBe("unsupported_media");

    const uploaded = await upload("dev-admin", png, "image/png");
    expect(uploaded.status, await uploaded.clone().text()).toBe(201);
    const body = (await uploaded.json()) as Json;
    expect(body.url).toBe(`/api/v1/media/${body.id}`);
    expect(body.contentType).toBe("image/png");
    expect(body.size).toBe(png.byteLength);

    const fetched = await app.request(BASE + body.url, {}, { ...env } as Env);
    expect(fetched.status).toBe(200);
    expect(fetched.headers.get("content-type")).toBe("image/png");
    expect(fetched.headers.get("cache-control")).toContain("immutable");
    expect(new Uint8Array(await fetched.arrayBuffer())).toEqual(png);
    expect((await request("/api/v1/media/missing-id")).status).toBe(404);
  });
  it("rejects a key replayed for another account or another actor", async () => {
    const first = await placeOrder("dev-regular-a", "shared-order-key", 1);
    expect(first.status).toBe(201);
    const otherAccount = await placeOrder(
      "dev-regular-a",
      "shared-order-key",
      2,
    );
    expect(otherAccount.status).toBe(409);
    expect(otherAccount.body.error).toBe("idempotency_payload_conflict");
    const otherActor = await placeOrder("dev-regular-b", "shared-order-key", 1);
    expect(otherActor.status).toBe(409);
    expect(otherActor.body.error).toBe("idempotency_key_conflict");
    expect(
      await count(
        "SELECT COUNT(*) AS n FROM idempotency WHERE operation = 'order' AND idem_key = ?",
        "shared-order-key",
      ),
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
      "https://motherindiafoodshop.vercel.app",
      "https://mother-india-food-shop.vercel.app",
      "http://localhost:3000",
      "http://localhost:3105",
      "http://127.0.0.1:3120",
    ]) {
      const res = await preflight(origin);
      expect(res.headers.get("access-control-allow-origin"), origin).toBe(
        origin,
      );
    }
    for (const origin of [
      "https://evil.example",
      "http://localhost.evil.example",
      "https://shop.localhost.evil.com",
    ]) {
      const res = await preflight(origin);
      expect(res.headers.get("access-control-allow-origin"), origin).not.toBe(
        origin,
      );
    }
  });
});
