import { Hono, type Context } from "hono";
import { cors } from "hono/cors";
import { z } from "zod";
import { requireAdmin, requireAuth, requireFresh, requireRegular } from "./auth";
import {
  auditStatement,
  balanceOf,
  bumpContentVersion,
  campaignToJson,
  customerToJson,
  getCampaign,
  getCustomer,
  getOrder,
  getProduct,
  getSettings,
  iso,
  ledgerFor,
  ledgerToJson,
  listAudit,
  listCampaigns,
  listCategories,
  listCustomers,
  listLedger,
  listProducts,
  listOffers,
  listOrders,
  newId,
  nowMs,
  offerToJson,
  orderToJson,
  parseJson,
  parseTimestamp,
  type CampaignRow,
  type CustomerRow,
  type Env,
  type OrderRow,
} from "./db";
import {
  allowedTransitions,
  bestPrice,
  calculateSettlement,
  deriveBalance,
  oldestUnpaidAt,
  type LedgerEntry,
  type Offer,
  type OrderStatus,
  type Product,
} from "./domain";
import { ApiError, fromKnownError } from "./errors";

type AppContext = Context<{ Bindings: Env }>;
type Row = Record<string, unknown>;

export const app = new Hono<{ Bindings: Env }>();

const productionOrigins = new Set([
  "https://mother-india-food-shop.vercel.app",
]);

// Dev origins: the web app is served from arbitrary localhost ports during
// development/QA (3000, 3105, 3120, …). Accept any http(s) origin on
// localhost / 127.0.0.1 only — never a wildcard (this API uses Bearer
// tokens and `credentials: false` below, so reflecting arbitrary origins
// would let any website call it with a leaked token).
const LOCAL_DEV_ORIGIN = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d{1,5})?$/;

export function isAllowedOrigin(origin: string): boolean {
  return productionOrigins.has(origin) || LOCAL_DEV_ORIGIN.test(origin);
}

app.use(
  "/api/v1/*",
  cors({
    origin: (origin) => (isAllowedOrigin(origin) ? origin : ""),
    allowHeaders: ["Authorization", "Content-Type", "Idempotency-Key", "x-dev-uid"],
    allowMethods: ["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
    exposeHeaders: ["Content-Type"],
    maxAge: 600,
    credentials: false,
  }),
);

// ---------------------------------------------------------------------------
// Request helpers
// ---------------------------------------------------------------------------

async function parseBody<T extends z.ZodType>(c: AppContext, schema: T): Promise<z.infer<T>> {
  const raw = await c.req.json().catch(() => {
    throw new ApiError(400, "invalid_json", "Request body must be JSON");
  });
  const parsed = schema.safeParse(raw);
  if (!parsed.success) {
    throw new ApiError(400, "validation_error", parsed.error.issues.map((issue) => issue.message).join("; "));
  }
  return parsed.data;
}

function idemKey(c: AppContext): string {
  const key = c.req.header("idempotency-key");
  if (!key || !/^[A-Za-z0-9._:-]{1,200}$/.test(key)) {
    throw new ApiError(400, "idempotency_key_required", "A valid Idempotency-Key header is required");
  }
  return key;
}

async function fingerprint(operation: string, actorUid: string, payload: unknown): Promise<string> {
  const bytes = new TextEncoder().encode(JSON.stringify({ operation, actorUid, payload }));
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

interface IdemRow {
  actor_uid: string;
  fingerprint: string;
  response: string;
}

/** Replay only for the same actor + operation + key + payload. */
async function checkIdempotency(
  db: D1Database,
  actorUid: string,
  operation: string,
  key: string,
  fp: string,
): Promise<unknown | null> {
  const existing = await db
    .prepare(
      "SELECT actor_uid, fingerprint, response FROM idempotency WHERE actor_uid = ? AND operation = ? AND idem_key = ?",
    )
    .bind(actorUid, operation, key)
    .first<IdemRow>();
  if (existing) {
    if (existing.fingerprint !== fp) {
      throw new ApiError(409, "idempotency_payload_conflict", "Idempotency-Key was used for a different payload");
    }
    return parseJson(existing.response, null);
  }
  // A stolen/reused key must never read another account's receipt.
  const otherActor = await db
    .prepare("SELECT actor_uid FROM idempotency WHERE operation = ? AND idem_key = ?")
    .bind(operation, key)
    .first<{ actor_uid: string }>();
  if (otherActor) {
    throw new ApiError(409, "idempotency_key_conflict", "Idempotency-Key is already used by another command");
  }
  return null;
}

function idempotencyStatement(
  db: D1Database,
  actorUid: string,
  operation: string,
  key: string,
  fp: string,
  entity: string,
  entityId: string,
  response: unknown,
  at: number,
): D1PreparedStatement {
  return db
    .prepare(
      `INSERT INTO idempotency
         (id, actor_uid, operation, idem_key, fingerprint, entity, entity_id, response, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
    .bind(newId("idem"), actorUid, operation, key, fp, entity, entityId, JSON.stringify(response), at);
}

/** Commit a guarded batch; if we lost an idempotency race, return the winner. */
async function commitBatch<T extends object>(
  db: D1Database,
  statements: D1PreparedStatement[],
  actorUid: string,
  operation: string,
  key: string,
  fp: string,
): Promise<T> {
  try {
    await db.batch(statements);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    if (/UNIQUE constraint failed: idempotency/i.test(message)) {
      const replay = await checkIdempotency(db, actorUid, operation, key, fp);
      if (replay) return { ...(replay as T), replayed: true };
    }
    throw error;
  }
  return { replayed: false } as T;
}

function ledgerInsert(entry: LedgerEntry): (db: D1Database) => D1PreparedStatement {
  return (db) =>
    db
      .prepare(
        `INSERT INTO ledger
           (id, user_id, type, order_id, charge_paise, discount_paise, paid_paise,
            balance_after_paise, method, note, created_by, created_by_device, created_at, idempotency_key)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
      .bind(
        entry.id,
        entry.userId,
        entry.type,
        entry.orderId,
        entry.chargePaise,
        entry.discountPaise,
        entry.paidPaise,
        entry.balanceAfterPaise,
        entry.method,
        entry.note,
        entry.createdBy,
        entry.createdByDevice,
        entry.createdAt,
        entry.idempotencyKey ?? null,
      );
}

function customerBalanceUpdate(
  db: D1Database,
  uid: string,
  balancePaise: number,
  oldestUnpaidAtMs: number | null,
  at: number,
): D1PreparedStatement {
  return db
    .prepare("UPDATE customers SET balance_paise = ?, oldest_unpaid_at = ?, updated_at = ? WHERE uid = ?")
    .bind(balancePaise, oldestUnpaidAtMs, at, uid);
}

// ---------------------------------------------------------------------------
// Schemas
// ---------------------------------------------------------------------------

const orderSchema = z
  .object({
    userId: z.string().min(1),
    items: z.array(z.object({ productId: z.string().min(1), qty: z.number().int().positive() })).min(1),
    pickupAt: z.string().min(1),
    note: z.string().max(500).default(""),
  })
  .strict();

const statusSchema = z
  .object({ status: z.enum(["placed", "confirmed", "ready", "completed", "cancelled", "rejected"]) })
  .strict();

const settlementSchema = z
  .object({
    userId: z.string().min(1),
    mode: z.enum(["full", "partial"]),
    paidPaise: z.number().int().positive().optional(),
    method: z.enum(["cash", "upi"]),
    note: z.string().max(300).default(""),
  })
  .strict();

const adjustmentSchema = z
  .object({
    userId: z.string().min(1),
    chargePaise: z.number().int().nonnegative().default(0),
    creditPaise: z.number().int().nonnegative().default(0),
    note: z.string().min(1).max(300),
  })
  .strict();

const profileSchema = z
  .object({ name: z.string().min(1).max(120).optional(), phone: z.string().min(1).max(40).optional() })
  .strict();

const themeSchema = z.object({
  primary: z.string(),
  accent: z.string(),
  surface: z.string(),
  onSurface: z.string(),
});

const productSchema = z
  .object({
    id: z.string().min(1).optional(),
    slug: z.string().min(1),
    name: z.string().min(1),
    nameTa: z.string().default(""),
    description: z.string().default(""),
    descriptionTa: z.string().default(""),
    categoryId: z.string().min(1),
    pricePaise: z.number().int().nonnegative(),
    regularPricePaise: z.number().int().nonnegative().nullable().default(null),
    imageUrl: z.string().default(""),
    isAvailable: z.boolean().default(true),
    sortOrder: z.number().int().default(0),
    tags: z.array(z.string()).default([]),
    isFeatured: z.boolean().default(false),
  })
  .strict();

const categorySchema = z
  .object({
    id: z.string().min(1).optional(),
    slug: z.string().min(1),
    name: z.string().min(1),
    nameTa: z.string().default(""),
    sortOrder: z.number().int().default(0),
    isActive: z.boolean().default(true),
  })
  .strict();

const offerSchema = z
  .object({
    id: z.string().min(1).optional(),
    title: z.string().min(1),
    titleTa: z.string().default(""),
    description: z.string().default(""),
    audience: z.enum(["public", "regular"]),
    kind: z.enum(["percent", "flat"]),
    percentBps: z.number().int().min(0).max(10000).nullable().default(null),
    flatOffPaise: z.number().int().nonnegative().nullable().default(null),
    productIds: z.array(z.string()).default([]),
    startsAt: z.string().min(1),
    endsAt: z.string().min(1),
    isActive: z.boolean().default(true),
    bannerImageUrl: z.string().default(""),
    sortOrder: z.number().int().default(0),
  })
  .strict();

const campaignSchema = z
  .object({
    id: z.string().min(1).optional(),
    name: z.string().min(1),
    slug: z.string().min(1),
    status: z.enum(["draft", "published"]).default("draft"),
    startsAt: z.string().min(1),
    endsAt: z.string().min(1),
    theme: themeSchema,
    hero: z.object({
      title: z.string(),
      subtitle: z.string(),
      imageUrl: z.string(),
      ctaLabel: z.string(),
      ctaHref: z.string(),
    }),
    sections: z.array(z.record(z.string(), z.unknown())).default([]),
  })
  .strict();

const adminCustomerSchema = z
  .object({
    uid: z.string().min(1).optional(),
    name: z.string().min(1),
    phone: z.string().default(""),
    role: z.enum(["regular", "admin"]).default("regular"),
    isActive: z.boolean().default(false),
  })
  .strict();

const settingsSchema = z
  .object({
    name: z.string().min(1),
    phone: z.string().min(1),
    address: z.string().min(1),
    hours: z.string().min(1),
    mapUrl: z.string().default(""),
    appDownloadUrl: z.string().default(""),
    whatsappNumber: z.string().min(1),
    discountRateBps: z.number().int().min(0).max(10000),
    creditLimitPaise: z.number().int().nonnegative(),
    defaultTheme: themeSchema,
  })
  .strict();

// ---------------------------------------------------------------------------
// Public and customer reads
// ---------------------------------------------------------------------------

app.get("/api/v1/health", (c) =>
  c.json({ ok: true, service: "mother-india-api", at: new Date().toISOString() }),
);

async function contentSnapshot(c: AppContext, doc: string) {
  const db = c.env.DB;
  const { settings, version, updatedAt } = await getSettings(db);
  switch (doc) {
    case "menu": {
      // Member-only prices are authoritative data: disclose them only to an
      // approved member. A verified token with no D1 approval stays a guest.
      const viewer = await requireAuth(c.req.raw, c.env).catch(() => null);
      const canSeeMemberPrices = Boolean(viewer?.isRegular || viewer?.isAdmin);
      const products = (await listProducts(db)).map((product) =>
        canSeeMemberPrices ? product : { ...product, regularPricePaise: null },
      );
      return {
        payload: {
          categories: (await listCategories(db)).map((row) => ({
            id: row.id,
            slug: row.slug,
            name: row.name,
            nameTa: row.nameTa,
            sortOrder: row.sortOrder,
            isActive: row.isActive,
          })),
          products,
        },
        version,
        updatedAt: iso(updatedAt),
      };
    }
    case "offers": {
      const offers = await listOffers(db);
      return {
        payload: {
          offers: offers.filter((offer) => offer.audience === "public").map(offerToJson),
          memberOfferCount: offers.filter((offer) => offer.audience === "regular").length,
        },
        version,
        updatedAt: iso(updatedAt),
      };
    }
    case "offers_regular":
      return {
        payload: {
          offers: (await listOffers(db))
            .filter((offer) => offer.audience === "regular")
            .map(offerToJson),
        },
        version,
        updatedAt: iso(updatedAt),
      };
    case "campaign": {
      const active = (await listCampaigns(db)).find((campaign) => campaign.status === "published") ?? null;
      return { payload: active ? campaignToJson(active) : null, version, updatedAt: iso(updatedAt) };
    }
    case "shop":
      return { payload: settings, version, updatedAt: iso(updatedAt) };
    default:
      throw new ApiError(404, "not_found", "Unknown content document");
  }
}

app.get("/api/v1/content/:doc", async (c) => {
  const doc = c.req.param("doc");
  if (!["menu", "offers", "offers_regular", "campaign", "shop"].includes(doc)) {
    throw new ApiError(404, "not_found", "Unknown content document");
  }
  if (doc === "offers_regular") await requireRegular(c.req.raw, c.env);
  return c.json(await contentSnapshot(c, doc));
});

app.get("/api/v1/catalog", async (c) => {
  const snapshot = await contentSnapshot(c, "menu");
  return c.json(snapshot.payload);
});

app.get("/api/v1/prices", async (c) => {
  const session = await requireAuth(c.req.raw, c.env).catch(() => null);
  const viewer = { isRegular: Boolean(session?.isRegular || session?.isAdmin) };
  const offers = await listOffers(c.env.DB);
  const at = nowMs();
  const prices: Record<string, { pricePaise: number; offerId: string | null }> = {};
  for (const product of await listProducts(c.env.DB)) {
    prices[product.id] = bestPrice(product, offers, viewer, at);
  }
  return c.json({ prices, isRegular: viewer.isRegular });
});

app.get("/api/v1/offers", async (c) => {
  const session = await requireAuth(c.req.raw, c.env).catch(() => null);
  const all = await listOffers(c.env.DB);
  if (session?.isRegular || session?.isAdmin) {
    return c.json({ offers: all.map(offerToJson), audience: "regular" });
  }
  return c.json({
    offers: all.filter((offer) => offer.audience === "public").map(offerToJson),
    memberOfferCount: all.filter((offer) => offer.audience === "regular").length,
    audience: "public",
  });
});

app.get("/api/v1/me", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const customer = await getCustomer(c.env.DB, session.uid);
  const entries = await ledgerFor(c.env.DB, session.uid);
  const orders = await listOrders(c.env.DB, session.uid);
  return c.json({
    session,
    customer: customer ? customerToJson(customer) : null,
    balancePaise: deriveBalance(entries),
    ledger: entries.map(ledgerToJson),
    orders: await Promise.all(orders.map((order) => orderToJson(c.env.DB, order))),
  });
});

app.patch("/api/v1/me", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const key = idemKey(c);
  const body = await parseBody(c, profileSchema);
  const operation = "profile_update";
  const fp = await fingerprint(operation, session.uid, body);
  const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const customer = await getCustomer(c.env.DB, session.uid);
  if (!customer) throw new ApiError(404, "customer_not_found", "Customer not found");
  const at = nowMs();
  const response = {
    customer: customerToJson({
      ...customer,
      name: body.name ?? customer.name,
      phone: body.phone ?? customer.phone,
      updatedAt: at,
    }),
  };
  await commitBatch(
    c.env.DB,
    [
      c.env.DB.prepare("UPDATE customers SET name = ?, phone = ?, updated_at = ? WHERE uid = ?").bind(
        response.customer.name,
        response.customer.phone,
        at,
        session.uid,
      ),
      idempotencyStatement(c.env.DB, session.uid, operation, key, fp, "customer", session.uid, response, at),
      auditStatement(c.env.DB, {
        actorUid: session.uid,
        actorName: session.name,
        action: "customer.update",
        entity: "customer",
        entityId: session.uid,
        summary: "Profile updated",
        device: session.device,
      }),
    ],
    session.uid,
    operation,
    key,
    fp,
  );
  return c.json(response, 201);
});

// ---------------------------------------------------------------------------
// Orders and status changes
// ---------------------------------------------------------------------------

app.get("/api/v1/orders", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const orders = await listOrders(c.env.DB, session.uid);
  return c.json({ orders: await Promise.all(orders.map((order) => orderToJson(c.env.DB, order))) });
});

app.post("/api/v1/orders", async (c) => {
  const session = await requireRegular(c.req.raw, c.env);
  const key = idemKey(c);
  const body = await parseBody(c, orderSchema);
  if (body.userId !== session.uid) throw new ApiError(403, "forbidden", "Cannot place an order for another account");
  const operation = "order";
  const fp = await fingerprint(operation, session.uid, body);
  const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
  if (replay) {
    const stored = replay as { orderId?: string };
    const existing = await getOrder(c.env.DB, stored.orderId ?? "");
    if (existing) {
      return c.json({ order: await orderToJson(c.env.DB, existing), replayed: true }, 200);
    }
  }

  const db = c.env.DB;
  const customer = await getCustomer(db, session.uid);
  if (!customer || !customer.isActive) throw new ApiError(403, "forbidden_regular", "Regular customers only");
  const at = nowMs();
  const offers: Offer[] = await listOffers(db);
  const items: Array<{ productId: string; name: string; pricePaise: number; qty: number; lineTotalPaise: number }> = [];
  for (const line of body.items) {
    const product: Product | null = await getProduct(db, line.productId);
    if (!product || !product.isAvailable) throw new Error("product_unavailable");
    if (!Number.isInteger(line.qty) || line.qty <= 0) throw new Error("invalid_quantity");
    // Server clock, best single eligible offer, integer paise.
    const { pricePaise } = bestPrice(product, offers, { isRegular: session.isRegular }, at);
    items.push({
      productId: product.id,
      name: product.name,
      pricePaise,
      qty: line.qty,
      lineTotalPaise: pricePaise * line.qty,
    });
  }
  if (items.length === 0) throw new Error("empty_order");

  const pickupAt = parseTimestamp(body.pickupAt);
  const order: OrderRow = {
    id: newId("ord"),
    userId: session.uid,
    customerName: customer.name,
    customerPhone: customer.phone,
    totalPaise: items.reduce((sum, item) => sum + item.lineTotalPaise, 0),
    status: "placed",
    pickupAt,
    note: body.note,
    ledgerEntryId: null,
    idempotencyKey: key,
    createdAt: at,
    updatedAt: at,
  };
  const statements: D1PreparedStatement[] = [
    db
      .prepare(
        `INSERT INTO orders
           (id, user_id, customer_name, customer_phone, total_paise, status, pickup_at,
            note, ledger_entry_id, idempotency_key, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
      .bind(
        order.id,
        order.userId,
        order.customerName,
        order.customerPhone,
        order.totalPaise,
        order.status,
        order.pickupAt,
        order.note,
        null,
        key,
        at,
        at,
      ),
  ];
  for (const item of items) {
    statements.push(
      db
        .prepare(
          `INSERT INTO order_items (order_id, product_id, name, price_paise, qty, line_total_paise)
           VALUES (?, ?, ?, ?, ?, ?)`,
        )
        .bind(order.id, item.productId, item.name, item.pricePaise, item.qty, item.lineTotalPaise),
    );
  }
  statements.push(
    db
      .prepare("INSERT INTO status_history (order_id, status, at, actor_uid) VALUES (?, ?, ?, ?)")
      .bind(order.id, "placed", at, session.uid),
    idempotencyStatement(db, session.uid, operation, key, fp, "order", order.id, { orderId: order.id }, at),
    auditStatement(db, {
      actorUid: session.uid,
      actorName: session.name,
      action: "order.create",
      entity: "order",
      entityId: order.id,
      summary: `Preorder placed for ${customer.name}`,
      device: session.device,
    }),
  );

  // Store only the order id in the idempotency response; a replay re-reads it so
  // status changes made since placement are visible on both replies.
  const response = {
    order: {
      ...order,
      items,
      pickupAt: iso(pickupAt),
      statusHistory: [{ status: "placed" as OrderStatus, at: iso(at), by: session.uid }],
      createdAt: iso(at),
      updatedAt: iso(at),
    },
  };
  await commitBatch(db, statements, session.uid, operation, key, fp);
  return c.json({ ...response, replayed: false }, 201);
});

app.post("/api/v1/orders/:id/status", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const key = idemKey(c);
  const body = await parseBody(c, statusSchema);
  const id = c.req.param("id");
  const operation = "order_status";
  const fp = await fingerprint(operation, session.uid, { id, ...body });
  const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
  if (replay) {
    const stored = replay as { orderId?: string };
    const order = await getOrder(c.env.DB, stored.orderId ?? id);
    if (order) return c.json({ order: await orderToJson(c.env.DB, order), replayed: true }, 200);
  }

  const db = c.env.DB;
  const order = await getOrder(db, id);
  if (!order) throw new Error("order_not_found");
  if (!allowedTransitions[order.status].includes(body.status)) throw new Error("invalid_transition");

  const at = nowMs();
  const statements: D1PreparedStatement[] = [];
  let ledgerEntryId = order.ledgerEntryId;

  if (body.status === "completed" && !ledgerEntryId) {
    const existingCharge = await db
      .prepare("SELECT id FROM ledger WHERE order_id = ? AND type = 'charge'")
      .bind(order.id)
      .first<{ id: string }>();
    if (existingCharge) {
      ledgerEntryId = existingCharge.id;
    } else {
      const balance = await balanceOf(db, order.userId);
      const previousEntries = await ledgerFor(db, order.userId);
      const entry: LedgerEntry = {
        id: newId("lgr"),
        userId: order.userId,
        type: "charge",
        orderId: order.id,
        chargePaise: order.totalPaise,
        discountPaise: 0,
        paidPaise: 0,
        // Balance after adding this charge — not zero. Older charges keep theirs.
        balanceAfterPaise: balance + order.totalPaise,
        method: null,
        note: `Order ${order.id}`,
        createdBy: session.uid,
        createdByDevice: session.device,
        createdAt: at,
        idempotencyKey: key,
      };
      ledgerEntryId = entry.id;
      statements.push(
        ledgerInsert(entry)(db),
        customerBalanceUpdate(
          db,
          order.userId,
          entry.balanceAfterPaise,
          oldestUnpaidAt([...previousEntries, entry]),
          at,
        ),
      );
    }
  }

  statements.push(
    db
      .prepare("UPDATE orders SET status = ?, ledger_entry_id = ?, updated_at = ? WHERE id = ?")
      .bind(body.status, ledgerEntryId, at, order.id),
    db
      .prepare("INSERT INTO status_history (order_id, status, at, actor_uid) VALUES (?, ?, ?, ?)")
      .bind(order.id, body.status, at, session.uid),
    idempotencyStatement(
      db,
      session.uid,
      operation,
      key,
      fp,
      "order",
      order.id,
      { orderId: order.id },
      at,
    ),
    auditStatement(db, {
      actorUid: session.uid,
      actorName: session.name,
      action: `order.${body.status}`,
      entity: "order",
      entityId: order.id,
      summary: `Order moved to ${body.status}`,
      device: session.device,
    }),
  );

  try {
    await db.batch(statements);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    if (/ledger_one_charge_per_order/i.test(message)) {
      const current = await getOrder(db, id);
      if (current?.ledgerEntryId) {
        return c.json({ order: await orderToJson(db, current), replayed: true }, 200);
      }
    }
    if (/UNIQUE constraint failed: idempotency/i.test(message)) {
      const stored = await checkIdempotency(db, session.uid, operation, key, fp);
      const winner = await getOrder(db, (stored as { orderId?: string })?.orderId ?? id);
      if (winner) return c.json({ order: await orderToJson(db, winner), replayed: true }, 200);
    }
    throw error;
  }

  const updated = await getOrder(db, id);
  return c.json({ order: await orderToJson(db, updated ?? { ...order, status: body.status }), replayed: false }, 201);
});

// ---------------------------------------------------------------------------
// Settlements and adjustments
// ---------------------------------------------------------------------------

app.post("/api/v1/settlements", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  requireFresh(session);
  const key = idemKey(c);
  const body = await parseBody(c, settlementSchema);
  const operation = "settlement";
  const fp = await fingerprint(operation, session.uid, body);
  const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const db = c.env.DB;
  const customer = await getCustomer(db, body.userId);
  if (!customer) throw new Error("customer_not_found");
  const { settings } = await getSettings(db);
  const balance = await balanceOf(db, body.userId);
  const result = calculateSettlement(balance, settings.discountRateBps, body.mode, body.paidPaise);
  const at = nowMs();
  const entry: LedgerEntry = {
    id: newId("lgr"),
    userId: body.userId,
    type: "settlement",
    orderId: null,
    chargePaise: 0,
    discountPaise: result.discountPaise,
    paidPaise: result.paidPaise,
    balanceAfterPaise: result.balanceAfterPaise,
    method: body.method,
    note: body.note,
    createdBy: session.uid,
    createdByDevice: session.device,
    createdAt: at,
    idempotencyKey: key,
  };
  const previousEntries = await ledgerFor(db, body.userId);
  const response = { entry: ledgerToJson(entry) };
  await commitBatch(
    db,
    [
      idempotencyStatement(db, session.uid, operation, key, fp, "ledger", entry.id, response, at),
      ledgerInsert(entry)(db),
      customerBalanceUpdate(
        db,
        body.userId,
        result.balanceAfterPaise,
        oldestUnpaidAt([...previousEntries, entry]),
        at,
      ),
      auditStatement(db, {
        actorUid: session.uid,
        actorName: session.name,
        action: "settlement.create",
        entity: "ledger",
        entityId: entry.id,
        summary: `Settlement of ${result.paidPaise} paise for ${customer.name}`,
        device: session.device,
      }),
    ],
    session.uid,
    operation,
    key,
    fp,
  );
  return c.json({ ...response, replayed: false }, 201);
});

app.get("/api/v1/admin/settlements/preview", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const userId = c.req.query("userId");
  if (!userId) throw new ApiError(400, "validation_error", "userId is required");
  const customer = await getCustomer(c.env.DB, userId);
  if (!customer) throw new Error("customer_not_found");
  const { settings } = await getSettings(c.env.DB);
  const balance = await balanceOf(c.env.DB, userId);
  const mode = c.req.query("mode") === "partial" ? "partial" : "full";
  const paidPaise = mode === "partial" ? Number(c.req.query("paidPaise") ?? 0) : undefined;
  let preview = null;
  if (balance > 0) {
    try {
      preview = calculateSettlement(balance, settings.discountRateBps, mode, paidPaise);
    } catch {
      // Invalid partial amounts show no preview until the amount is usable.
      preview = null;
    }
  }
  return c.json({
    userId,
    balancePaise: balance,
    discountRateBps: settings.discountRateBps,
    oldestUnpaidAt: iso(customer.oldestUnpaidAt),
    preview,
  });
});

app.post("/api/v1/adjustments", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  requireFresh(session);
  const key = idemKey(c);
  const body = await parseBody(c, adjustmentSchema);
  const operation = "adjustment";
  const fp = await fingerprint(operation, session.uid, body);
  const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  if (!body.note.trim()) throw new Error("reason_required");
  if ((body.chargePaise > 0) === (body.creditPaise > 0)) {
    throw new Error("adjustment_must_have_one_side");
  }
  const db = c.env.DB;
  const customer = await getCustomer(db, body.userId);
  if (!customer) throw new Error("customer_not_found");
  const balance = await balanceOf(db, body.userId);
  const balanceAfter = balance + body.chargePaise - body.creditPaise;
  const at = nowMs();
  const entry: LedgerEntry = {
    id: newId("lgr"),
    userId: body.userId,
    type: "adjustment",
    orderId: null,
    chargePaise: body.chargePaise,
    discountPaise: body.creditPaise,
    paidPaise: 0,
    balanceAfterPaise: balanceAfter,
    method: null,
    note: body.note,
    createdBy: session.uid,
    createdByDevice: session.device,
    createdAt: at,
    idempotencyKey: key,
  };
  const previousEntries = await ledgerFor(db, body.userId);
  const response = { entry: ledgerToJson(entry) };
  await commitBatch(
    db,
    [
      idempotencyStatement(db, session.uid, operation, key, fp, "ledger", entry.id, response, at),
      ledgerInsert(entry)(db),
      customerBalanceUpdate(db, body.userId, balanceAfter, oldestUnpaidAt([...previousEntries, entry]), at),
      auditStatement(db, {
        actorUid: session.uid,
        actorName: session.name,
        action: "ledger.adjust",
        entity: "ledger",
        entityId: entry.id,
        summary: `Adjustment for ${customer.name}: ${body.note}`,
        device: session.device,
      }),
    ],
    session.uid,
    operation,
    key,
    fp,
  );
  return c.json({ ...response, replayed: false }, 201);
});

// ---------------------------------------------------------------------------
// Generic admin CRUD. Resources use an explicit column allowlist; no raw
// client-supplied column or SQL fragment is ever interpolated.
// ---------------------------------------------------------------------------

interface ResourceConfig {
  table: string;
  idColumn: string;
  fields: Record<string, string>;
  jsonFields?: Record<string, string>;
  booleanFields?: Set<string>;
  dateFields?: Set<string>;
  schema: z.ZodType;
  readOnly?: boolean;
  idPrefix: string;
}

const resources: Record<string, ResourceConfig> = {
  products: {
    table: "products",
    idColumn: "id",
    idPrefix: "p",
    schema: productSchema,
    fields: {
      id: "id",
      slug: "slug",
      name: "name",
      nameTa: "name_ta",
      description: "description",
      descriptionTa: "description_ta",
      categoryId: "category_id",
      pricePaise: "price_paise",
      regularPricePaise: "regular_price_paise",
      imageUrl: "image_url",
      isAvailable: "is_available",
      sortOrder: "sort_order",
      tags: "tags",
      isFeatured: "is_featured",
    },
    jsonFields: { tags: "tags" },
    booleanFields: new Set(["isAvailable", "isFeatured"]),
  },
  categories: {
    table: "categories",
    idColumn: "id",
    idPrefix: "cat",
    schema: categorySchema,
    fields: {
      id: "id",
      slug: "slug",
      name: "name",
      nameTa: "name_ta",
      sortOrder: "sort_order",
      isActive: "is_active",
    },
    booleanFields: new Set(["isActive"]),
  },
  offers: {
    table: "offers",
    idColumn: "id",
    idPrefix: "o",
    schema: offerSchema,
    fields: {
      id: "id",
      title: "title",
      titleTa: "title_ta",
      description: "description",
      audience: "audience",
      kind: "kind",
      percentBps: "percent_bps",
      flatOffPaise: "flat_off_paise",
      productIds: "product_ids",
      startsAt: "starts_at",
      endsAt: "ends_at",
      isActive: "is_active",
      bannerImageUrl: "banner_image_url",
      sortOrder: "sort_order",
    },
    jsonFields: { productIds: "product_ids" },
    booleanFields: new Set(["isActive"]),
    dateFields: new Set(["startsAt", "endsAt"]),
  },
  campaigns: {
    table: "campaigns",
    idColumn: "id",
    idPrefix: "camp",
    schema: campaignSchema,
    fields: {
      id: "id",
      name: "name",
      slug: "slug",
      status: "status",
      publishedAt: "published_at",
      publishedBy: "published_by",
      startsAt: "starts_at",
      endsAt: "ends_at",
      theme: "theme",
      hero: "hero",
      sections: "sections",
      version: "version",
      updatedAt: "updated_at",
    },
    jsonFields: { theme: "theme", hero: "hero", sections: "sections" },
    dateFields: new Set(["publishedAt", "startsAt", "endsAt", "updatedAt"]),
  },
  customers: {
    table: "customers",
    idColumn: "uid",
    idPrefix: "usr",
    schema: adminCustomerSchema,
    fields: {
      uid: "uid",
      name: "name",
      phone: "phone",
      role: "role",
      isActive: "is_active",
      mustChangePassword: "must_change_password",
      balancePaise: "balance_paise",
      oldestUnpaidAt: "oldest_unpaid_at",
      createdAt: "created_at",
      updatedAt: "updated_at",
    },
    booleanFields: new Set(["isActive", "mustChangePassword"]),
    dateFields: new Set(["oldestUnpaidAt", "createdAt", "updatedAt"]),
  },
  orders: { table: "orders", idColumn: "id", idPrefix: "ord", schema: z.never(), readOnly: true, fields: {} },
  ledger: { table: "ledger", idColumn: "id", idPrefix: "lgr", schema: z.never(), readOnly: true, fields: {} },
  audit: { table: "audit", idColumn: "id", idPrefix: "aud", schema: z.never(), readOnly: true, fields: {} },
  identities: {
    table: "identities",
    idColumn: "id",
    idPrefix: "idt",
    schema: z.never(),
    readOnly: true,
    fields: {},
  },
};

function configFor(resource: string): ResourceConfig {
  const config = resources[resource];
  if (!config) throw new ApiError(404, "not_found", "Unknown admin resource");
  return config;
}

function toDbValue(key: string, value: unknown, config: ResourceConfig): unknown {
  if (value === null || value === undefined) return null;
  if (config.jsonFields?.[key]) return JSON.stringify(value);
  if (config.booleanFields?.has(key)) return value === true || value === 1 ? 1 : 0;
  if (config.dateFields?.has(key)) return parseTimestamp(value);
  return value;
}

function fromDbValue(key: string, value: unknown, config: ResourceConfig): unknown {
  if (value === null || value === undefined) return null;
  if (config.jsonFields?.[key]) {
    const parsed = parseJson<unknown>(value, null);
    return parsed === null ? value : parsed;
  }
  if (config.booleanFields?.has(key)) return Number(value) === 1;
  if (config.dateFields?.has(key)) return iso(Number(value));
  return value;
}

function rowToApi(row: Row, config: ResourceConfig): Record<string, unknown> {
  const result: Record<string, unknown> = {};
  for (const [key, column] of Object.entries(config.fields)) {
    result[key] = fromDbValue(key, row[column], config);
  }
  return result;
}

async function getResourceRow(db: D1Database, config: ResourceConfig, id: string): Promise<Row | null> {
  return (await db.prepare(`SELECT * FROM ${config.table} WHERE ${config.idColumn} = ?`).bind(id).first<Row>()) ?? null;
}

app.get("/api/v1/admin/dashboard", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const db = c.env.DB;
  const day = new Date();
  day.setHours(0, 0, 0, 0);
  const dayStart = day.getTime();

  const [todayOrders, todayRevenue, outstanding, pending] = await Promise.all([
    db.prepare("SELECT COUNT(*) AS n FROM orders WHERE created_at >= ?").bind(dayStart).first<{ n: number }>(),
    db
      .prepare("SELECT COALESCE(SUM(total_paise), 0) AS n FROM orders WHERE status = 'completed' AND updated_at >= ?")
      .bind(dayStart)
      .first<{ n: number }>(),
    db.prepare("SELECT COALESCE(SUM(balance_paise), 0) AS n FROM customers").first<{ n: number }>(),
    db
      .prepare("SELECT COUNT(*) AS n FROM customers WHERE role = 'regular' AND is_active = 0")
      .first<{ n: number }>(),
  ]);

  const customers = await listCustomers(db);
  const names = new Map(customers.map((customer) => [customer.uid, customer.name]));
  const recent = (await listLedger(db)).filter((entry) => entry.type === "settlement").slice(0, 5);

  return c.json({
    todayOrders: todayOrders?.n ?? 0,
    todayRevenuePaise: todayRevenue?.n ?? 0,
    totalOutstandingPaise: outstanding?.n ?? 0,
    pendingApprovals: pending?.n ?? 0,
    recentSettlements: recent.map((entry) => ({
      ...ledgerToJson(entry),
      customerName: names.get(entry.userId) ?? "Customer",
    })),
  });
});

app.get("/api/v1/admin/customers/:uid", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const uid = c.req.param("uid");
  const customer = await getCustomer(c.env.DB, uid);
  if (!customer) throw new ApiError(404, "not_found", "Customer not found");
  const orders = (await listOrders(c.env.DB)).filter((order) => order.userId === uid);
  const entries = await ledgerFor(c.env.DB, uid);
  return c.json({
    customer: customerToJson(customer),
    ledger: entries.map(ledgerToJson),
    orders: await Promise.all(orders.map((order) => orderToJson(c.env.DB, order))),
  });
});

app.get("/api/v1/admin/:resource", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const resource = c.req.param("resource");
  if (resource === "settings") {
    const { settings } = await getSettings(c.env.DB);
    return c.json(settings);
  }
  const config = configFor(resource);
  if (resource === "orders") {
    const orders = await listOrders(c.env.DB);
    return c.json({ orders: await Promise.all(orders.map((order) => orderToJson(c.env.DB, order))) });
  }
  if (resource === "ledger") return c.json({ ledger: (await listLedger(c.env.DB)).map(ledgerToJson) });
  if (resource === "audit") return c.json({ entries: await listAudit(c.env.DB) });
  const rows = await c.env.DB.prepare(`SELECT * FROM ${config.table} ORDER BY rowid`).all<Row>();
  return c.json({ [resource]: rows.results.map((row) => rowToApi(row, config)) });
});

app.post("/api/v1/admin/:resource", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const resource = c.req.param("resource");
  const key = idemKey(c);
  if (resource === "settings") {
    const body = await parseBody(c, settingsSchema);
    const operation = "settings.update";
    const fp = await fingerprint(operation, session.uid, body);
    const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
    if (replay) return c.json({ ...(replay as object), replayed: true }, 200);
    const at = nowMs();
    const response = { settings: body };
    await commitBatch(
      c.env.DB,
      [
        c.env.DB.prepare("UPDATE settings SET payload = ?, version = version + 1, updated_at = ? WHERE id = 'shop'").bind(
          JSON.stringify(body),
          at,
        ),
        idempotencyStatement(c.env.DB, session.uid, operation, key, fp, "settings", "shop", response, at),
        auditStatement(c.env.DB, {
          actorUid: session.uid,
          actorName: session.name,
          action: "settings.update",
          entity: "settings",
          entityId: "shop",
          summary: "Shop settings updated",
          device: session.device,
        }),
      ],
      session.uid,
      operation,
      key,
      fp,
    );
    return c.json(response, 201);
  }

  const config = configFor(resource);
  if (config.readOnly) throw new ApiError(405, "method_not_allowed", "Resource is read-only");
  const body = await parseBody(c, config.schema);
  const operation = `${resource}.create`;
  const fp = await fingerprint(operation, session.uid, body);
  const replay = await checkIdempotency(c.env.DB, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const at = nowMs();
  const raw: Row = {};
  for (const [apiKey, column] of Object.entries(config.fields)) {
    if (apiKey in (body as Row)) raw[column] = toDbValue(apiKey, (body as Row)[apiKey], config);
  }
  if (!raw[config.idColumn]) raw[config.idColumn] = newId(config.idPrefix);
  if (config.fields.createdAt) raw.created_at ??= at;
  if (config.fields.updatedAt) raw.updated_at = at;
  const columns = Object.keys(raw);
  const statement = c.env.DB.prepare(
    `INSERT INTO ${config.table} (${columns.join(", ")}) VALUES (${columns.map(() => "?").join(", ")})`,
  ).bind(...columns.map((column) => raw[column]));
  const response = { item: rowToApi(raw, config) };
  await commitBatch(
    c.env.DB,
    [
      statement,
      idempotencyStatement(c.env.DB, session.uid, operation, key, fp, resource, String(raw[config.idColumn]), response, at),
      auditStatement(c.env.DB, {
        actorUid: session.uid,
        actorName: session.name,
        action: operation,
        entity: resource,
        entityId: String(raw[config.idColumn]),
        summary: `${resource} created`,
        device: session.device,
      }),
      ...(resource === "settings" ? [] : [bumpContentVersion(c.env.DB, at)]),
    ],
    session.uid,
    operation,
    key,
    fp,
  );
  return c.json(response, 201);
});

app.patch("/api/v1/admin/:resource/:id", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const resource = c.req.param("resource");
  const id = c.req.param("id");
  const key = idemKey(c);

  const db = c.env.DB;
  if (resource === "settings") {
    const body = await parseBody(c, settingsSchema.partial());
    const operation = "settings.update";
    const fp = await fingerprint(operation, session.uid, body);
    const replay = await checkIdempotency(db, session.uid, operation, key, fp);
    if (replay) return c.json({ ...(replay as object), replayed: true }, 200);
    const { settings } = await getSettings(db);
    const at = nowMs();
    const merged = { ...settings, ...body };
    const response = { settings: merged };
    await commitBatch(
      db,
      [
        db.prepare("UPDATE settings SET payload = ?, version = version + 1, updated_at = ? WHERE id = 'shop'").bind(
          JSON.stringify(merged),
          at,
        ),
        idempotencyStatement(db, session.uid, operation, key, fp, "settings", "shop", response, at),
        auditStatement(db, {
          actorUid: session.uid,
          actorName: session.name,
          action: "settings.update",
          entity: "settings",
          entityId: "shop",
          summary: "Shop settings updated",
          device: session.device,
        }),
      ],
      session.uid,
      operation,
      key,
      fp,
    );
    return c.json(response, 200);
  }

  const config = configFor(resource);
  if (config.readOnly) throw new ApiError(405, "method_not_allowed", "Resource is read-only");

  // Use a permissive object for partial updates; values are still converted
  // through the resource's typed column map and bound as SQL parameters.
  const body = await parseBody(c, z.record(z.string(), z.unknown()));
  const operation = `${resource}.update`;
  const fp = await fingerprint(operation, session.uid, { id, ...body });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const row = await getResourceRow(db, config, id);
  if (!row) throw new ApiError(404, "not_found", "Resource not found");
  const at = nowMs();
  const raw: Row = { ...row };
  for (const [apiKey, column] of Object.entries(config.fields)) {
    if (apiKey in body && apiKey !== config.idColumn) raw[column] = toDbValue(apiKey, body[apiKey], config);
  }
  if (config.fields.updatedAt) raw.updated_at = at;
  const columns = Object.keys(config.fields).map((key) => config.fields[key]);
  const statement = db
    .prepare(`UPDATE ${config.table} SET ${columns.map((column) => `${column} = ?`).join(", ")} WHERE ${config.idColumn} = ?`)
    .bind(...columns.map((column) => raw[column] ?? null), id);
  const response = { item: rowToApi(raw, config) };
  await commitBatch(
    db,
    [
      statement,
      idempotencyStatement(db, session.uid, operation, key, fp, resource, id, response, at),
      auditStatement(db, {
        actorUid: session.uid,
        actorName: session.name,
        action: operation,
        entity: resource,
        entityId: id,
        summary: `${resource} updated`,
        device: session.device,
      }),
      bumpContentVersion(db, at),
    ],
    session.uid,
    operation,
    key,
    fp,
  );
  return c.json(response, 200);
});

app.delete("/api/v1/admin/:resource/:id", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const resource = c.req.param("resource");
  const id = c.req.param("id");
  const key = idemKey(c);
  const config = configFor(resource);
  if (config.readOnly || resource === "settings") {
    throw new ApiError(405, "method_not_allowed", "Resource cannot be deleted");
  }
  const db = c.env.DB;
  const operation = `${resource}.delete`;
  const fp = await fingerprint(operation, session.uid, { id });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const row = await getResourceRow(db, config, id);
  if (!row) throw new ApiError(404, "not_found", "Resource not found");
  if (resource === "categories") {
    const inUse = await db.prepare("SELECT 1 FROM products WHERE category_id = ? LIMIT 1").bind(id).first();
    if (inUse) throw new Error("category_in_use_conflict");
  }
  if (resource === "campaigns" && row.status === "published") throw new Error("campaign_published_conflict");
  if (resource === "customers") {
    const history = await db
      .prepare("SELECT (SELECT COUNT(*) FROM ledger WHERE user_id = ?) + (SELECT COUNT(*) FROM orders WHERE user_id = ?) AS n")
      .bind(id, id)
      .first<{ n: number }>();
    if (Number(history?.n ?? 0) > 0) throw new Error("customer_has_history_conflict");
  }
  const at = nowMs();
  const response = { deleted: true, id };
  await commitBatch(
    db,
    [
      db.prepare(`DELETE FROM ${config.table} WHERE ${config.idColumn} = ?`).bind(id),
      idempotencyStatement(db, session.uid, operation, key, fp, resource, id, response, at),
      auditStatement(db, {
        actorUid: session.uid,
        actorName: session.name,
        action: operation,
        entity: resource,
        entityId: id,
        summary: `${resource} removed`,
        device: session.device,
      }),
      bumpContentVersion(db, at),
    ],
    session.uid,
    operation,
    key,
    fp,
  );
  return c.json(response, 200);
});

app.post("/api/v1/admin/:resource/:id/:action", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const resource = c.req.param("resource");
  const id = c.req.param("id");
  const action = c.req.param("action");
  const key = idemKey(c);
  const db = c.env.DB;
  const operation = `${resource}.${action}`;
  const fp = await fingerprint(operation, session.uid, { id, action });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const at = nowMs();
  const statements: D1PreparedStatement[] = [];
  let response: Record<string, unknown>;

  if (resource === "campaigns" && (action === "publish" || action === "unpublish")) {
    const campaign: CampaignRow | null = await getCampaign(db, id);
    if (!campaign) throw new Error("campaign_not_found");
    if (action === "publish") {
      statements.push(
        db.prepare("UPDATE campaigns SET status = 'draft', published_at = NULL WHERE status = 'published' AND id <> ?").bind(id),
        db
          .prepare(
            "UPDATE campaigns SET status = 'published', published_at = ?, published_by = ?, version = version + 1, updated_at = ? WHERE id = ?",
          )
          .bind(at, session.uid, at, id),
      );
    } else {
      statements.push(
        db
          .prepare("UPDATE campaigns SET status = 'draft', published_at = NULL, updated_at = ? WHERE id = ?")
          .bind(at, id),
      );
    }
    response = { campaign: campaignToJson({ ...campaign, status: action === "publish" ? "published" : "draft", publishedAt: action === "publish" ? at : null, updatedAt: at }) };
  } else if (resource === "products" && (action === "toggle" || action === "availability")) {
    const product = await getProduct(db, id);
    if (!product) throw new Error("product_not_found");
    statements.push(
      db.prepare("UPDATE products SET is_available = ? WHERE id = ?").bind(product.isAvailable ? 0 : 1, product.id),
    );
    response = { product: { ...product, isAvailable: !product.isAvailable } };
  } else if (resource === "customers" && (action === "approve" || action === "revoke")) {
    const customer: CustomerRow | null = await getCustomer(db, id);
    if (!customer) throw new Error("customer_not_found");
    const isActive = action === "approve" ? 1 : 0;
    statements.push(
      db.prepare("UPDATE customers SET role = 'regular', is_active = ?, updated_at = ? WHERE uid = ?").bind(isActive, at, id),
    );
    response = { customer: customerToJson({ ...customer, role: "regular", isActive: isActive === 1, updatedAt: at }) };
  } else {
    throw new ApiError(404, "not_found", "Unknown admin action");
  }

  statements.push(
    idempotencyStatement(db, session.uid, operation, key, fp, resource, id, response, at),
    auditStatement(db, {
      actorUid: session.uid,
      actorName: session.name,
      action: operation,
      entity: resource,
      entityId: id,
      summary: `${resource} ${action}`,
      device: session.device,
    }),
    bumpContentVersion(db, at),
  );
  await commitBatch(db, statements, session.uid, operation, key, fp);
  return c.json(response, 200);
});

app.notFound((c) => c.json({ ok: false, error: "not_found", message: "Route not found" }, 404));

app.onError((error, c) => {
  const mapped = fromKnownError(error);
  return new Response(
    JSON.stringify({ ok: false, error: mapped.code, message: mapped.message }),
    { status: mapped.status, headers: { "content-type": "application/json" } },
  );
});

export type { Env };
