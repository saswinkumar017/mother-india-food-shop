import { Hono, type Context } from "hono";
import { cors } from "hono/cors";
import { z } from "zod";
import { requireAdmin, requireAuth, requireDeveloper, type Session } from "./auth";
import {
  auditStatement,
  bumpContentVersion,
  campaignToJson,
  customerToJson,
  getCampaign,
  getCustomer,
  getOrder,
  getProduct,
  getSettings,
  iso,
  listAudit,
  listCampaigns,
  listCategories,
  listProducts,
  listOffers,
  listOrders,
  newId,
  nowMs,
  offerToJson,
  orderToJson,
  ordersToJson,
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
  isCampaignLiveAt,
  type Offer,
  type OrderStatus,
  type Product,
} from "./domain";
import {
  campaignEventStatement,
  campaignMaterialChanged,
  campaignTransitionMarkStatement,
  liveCampaignAt,
  liveCampaignDiscountAt,
  processCampaignOutbox,
} from "./campaigns";
import { ApiError, fromKnownError } from "./errors";
import { sendFcmPush, type FcmPushPayload, type NotificationLink } from "./fcm";
import { processChatPushOutbox } from "./chat_push";
import { requestEmailOtp, verifyEmailOtp } from "./email_otp";
import {
  emailSettingsView,
  resetEmailSettings,
  saveEmailSettings,
  sendTestEmail,
  SmtpNotConfiguredError,
} from "./smtp";
import {
  acknowledgeMessages,
  CHAT_MAX_BODY,
  CHAT_MAX_NICKNAME,
  chatMessageJson,
  type ChatRole,
  ensureConversation,
  getConversationView,
  insertChatMessage,
  listConversationsForAdmin,
  markThreadRead,
  pruneChatMessages,
  readThreadPage,
  requireChatCustomer,
  setConversationNickname,
  type ThreadQuery,
} from "./chat";
import {
  adminNotificationJson,
  countUnread,
  decodeFeedCursor,
  getNotification,
  getNotificationCounts,
  listAdminNotifications,
  listCustomerNotifications,
  listNotificationDeliveries,
  listPushTargets,
} from "./notifications";

type AppContext = Context<{ Bindings: Env }>;
type Row = Record<string, unknown>;

export const app = new Hono<{ Bindings: Env }>();

const productionOrigins = new Set([
  "https://motherindiafoodshop.vercel.app",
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
    allowHeaders: ["Authorization", "Content-Type", "Idempotency-Key", "x-dev-uid", "X-Email-Otp-Token"],
    allowMethods: ["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
    exposeHeaders: ["Content-Type"],
    maxAge: 600,
    credentials: false,
  }),
);

// Lightweight app-side API request counter for the developer usage view.
// It never blocks or fails the actual response if the usage table is behind
// (for example during a rolling deployment).
app.use("/api/v1/*", async (c, next) => {
  await next();
  if (c.req.method === "OPTIONS" || !c.env?.DB) return;
  const day = new Date().toISOString().slice(0, 10);
  try {
    await c.env.DB.prepare(
      `INSERT INTO usage_daily (day, api_requests, updated_at) VALUES (?, 1, ?)
       ON CONFLICT(day) DO UPDATE SET api_requests = api_requests + 1, updated_at = excluded.updated_at`,
    )
      .bind(day, Date.now())
      .run();
  } catch {
    // Usage tracking is best-effort.
  }
});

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
    imageUrl: z.string().default(""),
    isAvailable: z.boolean().default(true),
    availability: z.enum(["available", "sold_out", "temporarily_unavailable"]).optional(),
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

const timestampText = z
  .string()
  .min(1)
  .refine((value) => Number.isFinite(Date.parse(value)), "Invalid date/time");

const campaignSchema = z
  .object({
    id: z.string().min(1).optional(),
    name: z.string().min(1),
    slug: z.string().min(1),
    status: z.enum(["draft", "published"]).default("draft"),
    startsAt: timestampText,
    endsAt: timestampText,
    theme: themeSchema,
    hero: z.object({
      title: z.string(),
      subtitle: z.string(),
      imageUrl: z.string(),
      ctaLabel: z.string(),
      ctaHref: z.string(),
    }),
    sections: z.array(z.record(z.string(), z.unknown())).default([]),
    discountPercent: z.number().int().min(0).max(100).default(0),
    discountProductIds: z.array(z.string().min(1)).default([]),
    discountCategoryIds: z.array(z.string().min(1)).default([]),
  })
  .strict();

// Editable campaign fields accepted from every admin client. Lifecycle fields
// (status, publishedAt, publishedBy, version) are controlled only by the
// publish/unpublish/reset actions so drafting, unchanged saves and echoed
// metadata can never create a customer-visible event or revision bump.
const campaignEditableSchema = z
  .object({
    name: z.string().min(1),
    slug: z.string().min(1),
    startsAt: timestampText,
    endsAt: timestampText,
    theme: themeSchema,
    hero: z.object({
      title: z.string(),
      subtitle: z.string(),
      imageUrl: z.string(),
      ctaLabel: z.string(),
      ctaHref: z.string(),
    }),
    sections: z.array(z.record(z.string(), z.unknown())),
    discountPercent: z.number().int().min(0).max(100),
    discountProductIds: z.array(z.string().min(1)),
    discountCategoryIds: z.array(z.string().min(1)),
  })
  .partial()
  .strict();

const adminCustomerSchema = z
  .object({
    uid: z.string().min(1).optional(),
    name: z.string().min(1),
    phone: z.string().default(""),
    role: z.enum(["regular", "admin", "developer"]).default("regular"),
    isActive: z.boolean().default(true),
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
    upiId: z
      .string()
      .default("")
      .refine((value) => value === "" || /^[A-Za-z0-9._-]{2,}@[A-Za-z]{2,}$/.test(value), "Enter a UPI ID like name@bank"),
    defaultTheme: themeSchema,
  })
  .strict();

const notificationLinkSchema = z
  .object({
    screen: z.enum(["notifications", "offers", "orders", "order", "offer", "campaign"]),
    orderId: z.string().min(1).max(128).optional(),
    offerId: z.string().min(1).max(128).optional(),
    campaignId: z.string().min(1).max(128).optional(),
  })
  .strict()
  .superRefine((link, ctx) => {
    if (link.screen === "order" && !link.orderId) {
      ctx.addIssue({ code: "custom", path: ["orderId"], message: "orderId is required for an order link" });
    }
    if (link.screen === "offer" && !link.offerId) {
      ctx.addIssue({ code: "custom", path: ["offerId"], message: "offerId is required for an offer link" });
    }
    if (link.screen === "campaign" && !link.campaignId) {
      ctx.addIssue({ code: "custom", path: ["campaignId"], message: "campaignId is required for a campaign link" });
    }
    if (link.orderId && link.screen !== "order") {
      ctx.addIssue({ code: "custom", path: ["orderId"], message: "orderId is only allowed for an order link" });
    }
    if (link.offerId && link.screen !== "offer") {
      ctx.addIssue({ code: "custom", path: ["offerId"], message: "offerId is only allowed for an offer link" });
    }
    if (link.campaignId && link.screen !== "campaign") {
      ctx.addIssue({ code: "custom", path: ["campaignId"], message: "campaignId is only allowed for a campaign link" });
    }
  });

const sendNotificationSchema = z
  .object({
    title: z.string().trim().min(1).max(120),
    body: z.string().trim().min(1).max(1000),
    kind: z.enum(["announcement", "offer", "festival"]),
    audience: z.enum(["all", "customer"]),
    targetUserId: z.string().min(1).max(128).optional(),
    link: notificationLinkSchema.optional(),
  })
  .strict()
  .superRefine((value, ctx) => {
    if (value.audience === "customer" && !value.targetUserId) {
      ctx.addIssue({
        code: "custom",
        path: ["targetUserId"],
        message: "targetUserId is required when audience is customer",
      });
    }
    if (value.audience === "all" && value.targetUserId) {
      ctx.addIssue({
        code: "custom",
        path: ["targetUserId"],
        message: "targetUserId is not allowed when audience is all",
      });
    }
  });

const deviceSchema = z
  .object({
    deviceId: z
      .string()
      .trim()
      .min(1)
      .max(128)
      .regex(/^[A-Za-z0-9._:-]+$/, "deviceId contains unsupported characters"),
    token: z
      .string()
      .min(10)
      .max(4096)
      .refine((value) => !/\s/.test(value), "Invalid device token"),
    platform: z.enum(["android", "ios"]),
  })
  .strict();

const NOTIFICATION_RATE_LIMIT = 20;
const NOTIFICATION_RATE_WINDOW_MS = 60_000;

// ---------------------------------------------------------------------------
// Public and customer reads
// ---------------------------------------------------------------------------

app.get("/api/v1/health", (c) =>
  c.json({ ok: true, service: "mother-india-api", at: new Date().toISOString() }),
);

const DEFAULT_APP_APK_URL =
  "https://github.com/saswinkumar017/mother-india-food-shop/releases/latest/download/app-release.apk";
const DEFAULT_APP_RELEASE_URL =
  "https://github.com/saswinkumar017/mother-india-food-shop/releases/latest";

function httpsUrlOrNull(value: string | undefined): string | null {
  const raw = (value ?? "").trim();
  if (!raw) return null;
  try {
    const url = new URL(raw);
    return url.protocol === "https:" ? url.toString() : null;
  } catch {
    return null;
  }
}

// Public update check for the Android app. The configured release is the single
// source of truth for the green "up to date" / red "update available" card in
// Settings; the APK itself lives on the GitHub release with a stable URL.
app.get("/api/v1/app/version", (c) => {
  const versionName = (c.env.LATEST_APP_VERSION_NAME ?? "").trim();
  const versionCode = Number((c.env.LATEST_APP_VERSION_CODE ?? "").trim());
  if (!versionName || !Number.isInteger(versionCode) || versionCode < 1) {
    throw new ApiError(503, "version_unavailable", "App update information is unavailable right now.");
  }
  return c.json({
    versionName,
    versionCode,
    apkUrl: httpsUrlOrNull(c.env.LATEST_APP_APK_URL) ?? DEFAULT_APP_APK_URL,
    releaseUrl: httpsUrlOrNull(c.env.LATEST_APP_RELEASE_URL) ?? DEFAULT_APP_RELEASE_URL,
    checkedAt: new Date().toISOString(),
  });
});

async function contentSnapshot(c: AppContext, doc: string) {
  const db = c.env.DB;
  const { settings, version, updatedAt } = await getSettings(db);
  switch (doc) {
    case "menu":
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
          products: await listProducts(db),
        },
        version,
        updatedAt: iso(updatedAt),
      };
    case "offers":
      return {
        payload: {
          offers: (await listOffers(db)).map(offerToJson),
        },
        version,
        updatedAt: iso(updatedAt),
      };
    case "campaign": {
      // Only the single published campaign whose schedule is live at the
      // server's clock. Future-published campaigns stay hidden until the cron
      // starts them, and an expired campaign disappears even if cron is late.
      const active = await liveCampaignAt(db, nowMs());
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
  if (!["menu", "offers", "campaign", "shop"].includes(doc)) {
    throw new ApiError(404, "not_found", "Unknown content document");
  }
  return c.json(await contentSnapshot(c, doc));
});

app.get("/api/v1/catalog", async (c) => {
  const snapshot = await contentSnapshot(c, "menu");
  return c.json(snapshot.payload);
});

app.get("/api/v1/prices", async (c) => {
  const db = c.env.DB;
  const at = nowMs();
  const [offers, products, campaignDiscount] = await Promise.all([
    listOffers(db),
    listProducts(db),
    liveCampaignDiscountAt(db, at),
  ]);
  const prices: Record<string, { pricePaise: number; offerId: string | null; campaignId: string | null }> = {};
  for (const product of products) {
    prices[product.id] = bestPrice(product, offers, at, campaignDiscount);
  }
  return c.json({ prices });
});

app.get("/api/v1/offers", async (c) => {
  const offers = await listOffers(c.env.DB);
  return c.json({ offers: offers.map(offerToJson) });
});

// Keep uploads comfortably below D1's per-row size limit; the app resizes and
// compresses on-device before sending.
const MAX_MEDIA_BYTES = 950_000;

function detectImageType(bytes: Uint8Array): "image/jpeg" | "image/png" | "image/webp" | null {
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) return "image/jpeg";
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return "image/png";
  }
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return "image/webp";
  }
  return null;
}

// Admin image upload for campaign hero/banner art. The app compresses and
// resizes on-device, then sends the raw image bytes as the request body.
app.post("/api/v1/admin/media", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const body = await c.req.arrayBuffer();
  const bytes = new Uint8Array(body);
  if (bytes.byteLength === 0) {
    throw new ApiError(400, "empty_media", "Choose an image to upload.");
  }
  if (bytes.byteLength > MAX_MEDIA_BYTES) {
    throw new ApiError(413, "media_too_large", "That image is too large. Choose a smaller photo.");
  }
  const contentType = detectImageType(bytes);
  if (!contentType) {
    throw new ApiError(415, "unsupported_media", "Upload a JPEG, PNG or WebP image.");
  }
  const id = newId("media");
  const at = nowMs();
  await c.env.DB.batch([
    c.env.DB.prepare(
      "INSERT INTO media (id, content_type, size, data, created_by, created_at) VALUES (?, ?, ?, ?, ?, ?)",
    ).bind(id, contentType, bytes.byteLength, body, session.uid, at),
    auditStatement(c.env.DB, {
      actorUid: session.uid,
      actorName: session.name,
      action: "media.upload",
      entity: "media",
      entityId: id,
      summary: `Image uploaded (${contentType}, ${bytes.byteLength} bytes)`,
      device: session.device,
    }),
  ]);
  return c.json({ id, url: `/api/v1/media/${id}`, contentType, size: bytes.byteLength }, 201);
});

app.get("/api/v1/media/:id", async (c) => {
  const id = c.req.param("id");
  const row = await c.env.DB.prepare("SELECT content_type, data FROM media WHERE id = ?")
    .bind(id)
    .first<{ content_type: string; data: ArrayBuffer | number[] }>();
  if (!row) throw new ApiError(404, "not_found", "Image not found");
  const data = Array.isArray(row.data) ? new Uint8Array(row.data).buffer : row.data;
  return new Response(data, {
    status: 200,
    headers: {
      "content-type": row.content_type,
      "content-length": String(data.byteLength),
      "cache-control": "public, max-age=31536000, immutable",
    },
  });
});

// Email login second factor. The app signs in with Firebase email/password,
// then asks the Worker to email a six-digit code to the verified token email.
// Only password-provider sessions may request or redeem one; Google sign-in
// and development identities never use this path.
function emailOtpIdentity(session: Session): { uid: string; email: string } {
  const email = session.email?.trim().toLowerCase() ?? "";
  if (!email || (session.signInProvider && session.signInProvider !== "password")) {
    throw new ApiError(400, "email_unavailable", "Email verification is only available for email and password sign-in.");
  }
  return { uid: session.uid, email };
}

app.post("/api/v1/auth/email-otp/request", async (c) => {
  const session = await requireAuth(c.req.raw, c.env, { allowUnverifiedEmailOtp: true });
  const identity = emailOtpIdentity(session);
  const result = await requestEmailOtp(c.env, identity);
  return c.json(result);
});

app.post("/api/v1/auth/email-otp/verify", async (c) => {
  const session = await requireAuth(c.req.raw, c.env, { allowUnverifiedEmailOtp: true });
  const identity = emailOtpIdentity(session);
  const payload = (await c.req.json().catch(() => null)) as { code?: unknown } | null;
  const code = typeof payload?.code === "string" ? payload.code : "";
  const result = await verifyEmailOtp(c.env, { ...identity, code, authTimeMs: session.authTimeMs });
  return c.json(result);
});

app.get("/api/v1/me", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const [customer, orders] = await Promise.all([
    getCustomer(c.env.DB, session.uid),
    listOrders(c.env.DB, session.uid),
  ]);
  return c.json({
    session,
    customer: customer ? customerToJson(customer) : null,
    orders: await ordersToJson(c.env.DB, orders),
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
  return c.json({ orders: await ordersToJson(c.env.DB, orders) });
});

app.post("/api/v1/orders", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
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
  if (!customer || !customer.isActive) throw new ApiError(403, "forbidden", "Account is inactive");
  const at = nowMs();
  const [offers, campaignDiscount] = await Promise.all([
    listOffers(db),
    liveCampaignDiscountAt(db, at),
  ]);
  const items: Array<{ productId: string; name: string; pricePaise: number; qty: number; lineTotalPaise: number }> = [];
  for (const line of body.items) {
    const product: Product | null = await getProduct(db, line.productId);
    if (!product) {
      throw new ApiError(
        409,
        "product_unavailable",
        "An item in your cart is no longer on the menu. Remove it and try again.",
        { productId: line.productId, availability: "removed" },
      );
    }
    if (product.availability !== "available") {
      const label = product.availability === "sold_out" ? "sold out" : "temporarily unavailable";
      throw new ApiError(
        409,
        "product_unavailable",
        `${product.name} is ${label}. Remove it and try again.`,
        { productId: product.id, productName: product.name, availability: product.availability },
      );
    }
    if (!Number.isInteger(line.qty) || line.qty <= 0) throw new Error("invalid_quantity");
    // Server clock, best single active offer or live campaign discount, integer paise.
    const { pricePaise } = bestPrice(product, offers, at, campaignDiscount);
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
    idempotencyKey: key,
    createdAt: at,
    updatedAt: at,
  };
  const statements: D1PreparedStatement[] = [
    db
      .prepare(
        `INSERT INTO orders
           (id, user_id, customer_name, customer_phone, total_paise, status, pickup_at,
            note, idempotency_key, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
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
  const statements: D1PreparedStatement[] = [
    db
      .prepare("UPDATE orders SET status = ?, updated_at = ? WHERE id = ?")
      .bind(body.status, at, order.id),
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
  ];

  try {
    await db.batch(statements);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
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
// App notifications and push device tokens
// ---------------------------------------------------------------------------

app.get("/api/v1/notifications", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const limitRaw = c.req.query("limit");
  let limit = 20;
  if (limitRaw !== undefined) {
    if (!/^\d{1,3}$/.test(limitRaw)) throw new ApiError(400, "validation_error", "limit must be a number");
    limit = Number(limitRaw);
    if (limit < 1 || limit > 50) throw new ApiError(400, "validation_error", "limit must be between 1 and 50");
  }
  const cursorRaw = c.req.query("cursor");
  const cursor = cursorRaw ? decodeFeedCursor(cursorRaw) : null;
  return c.json(await listCustomerNotifications(c.env.DB, session.uid, limit, cursor));
});

app.get("/api/v1/notifications/unread-count", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  return c.json({ unreadCount: await countUnread(c.env.DB, session.uid) });
});

app.post("/api/v1/notifications/read-all", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const at = nowMs();
  const result = await c.env.DB.prepare(
    `INSERT OR IGNORE INTO notification_reads (notification_id, user_id, read_at)
     SELECT n.id, ?, ?
     FROM notifications n
     WHERE (n.audience = 'all' OR n.target_uid = ?)
       AND NOT EXISTS (
         SELECT 1 FROM notification_reads r WHERE r.notification_id = n.id AND r.user_id = ?
       )`,
  )
    .bind(session.uid, at, session.uid, session.uid)
    .run();
  const marked = Number(result.meta?.changes ?? 0);
  return c.json({ marked, unreadCount: await countUnread(c.env.DB, session.uid) });
});

app.post("/api/v1/notifications/:id/read", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const id = c.req.param("id");
  const db = c.env.DB;
  const visible = await db
    .prepare("SELECT id FROM notifications WHERE id = ? AND (audience = 'all' OR target_uid = ?)")
    .bind(id, session.uid)
    .first<{ id: string }>();
  if (!visible) throw new ApiError(404, "notification_not_found", "Notification not found");
  const at = nowMs();
  await db
    .prepare("INSERT OR IGNORE INTO notification_reads (notification_id, user_id, read_at) VALUES (?, ?, ?)")
    .bind(id, session.uid, at)
    .run();
  const readRow = await db
    .prepare("SELECT read_at FROM notification_reads WHERE notification_id = ? AND user_id = ?")
    .bind(id, session.uid)
    .first<{ read_at: number }>();
  return c.json({
    notificationId: id,
    read: true,
    readAt: iso(Number(readRow?.read_at ?? at)),
    unreadCount: await countUnread(db, session.uid),
  });
});

app.post("/api/v1/devices", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const body = await parseBody(c, deviceSchema);
  const db = c.env.DB;
  const at = nowMs();
  const existing = await db
    .prepare("SELECT id FROM device_tokens WHERE user_id = ? AND device_id = ?")
    .bind(session.uid, body.deviceId)
    .first<{ id: string }>();
  const id = existing?.id ?? newId("dev");
  await db.batch([
    // A device token belongs to one account at a time: signing in as another
    // customer on the same install moves the token instead of duplicating it.
    db
      .prepare("DELETE FROM device_tokens WHERE token = ? AND NOT (user_id = ? AND device_id = ?)")
      .bind(body.token, session.uid, body.deviceId),
    db
      .prepare(
        `INSERT INTO device_tokens
           (id, user_id, device_id, token, platform, status, stale_at, last_error, last_seen_at, created_at)
         VALUES (?, ?, ?, ?, ?, 'active', NULL, NULL, ?, ?)
         ON CONFLICT(user_id, device_id) DO UPDATE SET
           token = excluded.token,
           platform = excluded.platform,
           status = 'active',
           stale_at = NULL,
           last_error = NULL,
           last_seen_at = excluded.last_seen_at`,
      )
      .bind(id, session.uid, body.deviceId, body.token, body.platform, at, at),
    auditStatement(
      db,
      {
        actorUid: session.uid,
        actorName: session.name,
        action: "device.register",
        entity: "device",
        entityId: `${session.uid}:${body.deviceId}`,
        summary: `Push device registered (${body.platform})`,
        device: session.device,
      },
      at,
    ),
  ]);
  return c.json(
    {
      device: {
        deviceId: body.deviceId,
        platform: body.platform,
        registered: true,
        lastSeenAt: iso(at),
      },
    },
    existing ? 200 : 201,
  );
});

app.delete("/api/v1/devices/:deviceId", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const deviceId = c.req.param("deviceId");
  if (!deviceId || deviceId.length > 128 || !/^[A-Za-z0-9._:-]+$/.test(deviceId)) {
    throw new ApiError(400, "validation_error", "Invalid device id");
  }
  const db = c.env.DB;
  const at = nowMs();
  const results = await db.batch([
    db.prepare("DELETE FROM device_tokens WHERE user_id = ? AND device_id = ?").bind(session.uid, deviceId),
    auditStatement(
      db,
      {
        actorUid: session.uid,
        actorName: session.name,
        action: "device.unregister",
        entity: "device",
        entityId: `${session.uid}:${deviceId}`,
        summary: "Push device removed",
        device: session.device,
      },
      at,
    ),
  ]);
  return c.json({ deviceId, unregistered: Number(results[0]?.meta?.changes ?? 0) > 0 });
});

app.get("/api/v1/admin/notifications", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  return c.json({ notifications: await listAdminNotifications(c.env.DB) });
});

app.post("/api/v1/admin/notifications", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const key = idemKey(c);
  const body = await parseBody(c, sendNotificationSchema);
  const operation = "notification.send";
  const fp = await fingerprint(operation, session.uid, body);
  const db = c.env.DB;

  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) {
    const stored = replay as { notificationId?: string };
    const existing = stored.notificationId ? await getNotification(db, stored.notificationId) : null;
    if (!existing) throw new ApiError(404, "notification_not_found", "Notification not found");
    const counts = await getNotificationCounts(db, existing.id);
    const deliveries = await listNotificationDeliveries(db, existing.id);
    return c.json({ notification: adminNotificationJson(existing, counts), deliveries, replayed: true }, 200);
  }

  const at = nowMs();
  const recent = await db
    .prepare("SELECT COUNT(*) AS n FROM notifications WHERE created_by = ? AND created_at > ?")
    .bind(session.uid, at - NOTIFICATION_RATE_WINDOW_MS)
    .first<{ n: number }>();
  if (Number(recent?.n ?? 0) >= NOTIFICATION_RATE_LIMIT) {
    throw new ApiError(429, "rate_limited", "Too many notifications sent. Try again in a minute.");
  }

  const targetCustomer = body.audience === "customer" ? await getCustomer(db, body.targetUserId ?? "") : null;
  if (body.audience === "customer" && !targetCustomer) {
    throw new ApiError(404, "customer_not_found", "Customer not found");
  }

  const link: NotificationLink | null = body.link
    ? {
        screen: body.link.screen,
        ...(body.link.orderId ? { orderId: body.link.orderId } : {}),
        ...(body.link.offerId ? { offerId: body.link.offerId } : {}),
      }
    : null;
  const notification = {
    id: newId("ntf"),
    title: body.title,
    body: body.body,
    kind: body.kind,
    audience: body.audience,
    targetUid: targetCustomer?.uid ?? null,
    link,
    createdBy: session.uid,
    createdAt: at,
  };

  // Store the notification first, together with its idempotency receipt and
  // audit row. Push attempts happen only after this transaction commits.
  const committed = await commitBatch<{ notificationId?: string; replayed: boolean }>(
    db,
    [
      db
        .prepare(
          `INSERT INTO notifications
             (id, title, body, kind, audience, target_uid, link_payload, created_by, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        )
        .bind(
          notification.id,
          notification.title,
          notification.body,
          notification.kind,
          notification.audience,
          notification.targetUid,
          link ? JSON.stringify(link) : null,
          notification.createdBy,
          notification.createdAt,
        ),
      idempotencyStatement(
        db,
        session.uid,
        operation,
        key,
        fp,
        "notification",
        notification.id,
        { notificationId: notification.id },
        at,
      ),
      auditStatement(
        db,
        {
          actorUid: session.uid,
          actorName: session.name,
          action: "notification.send",
          entity: "notification",
          entityId: notification.id,
          summary: `Notification (${notification.kind}) sent to ${
            targetCustomer ? targetCustomer.name : "all customers"
          }`,
          device: session.device,
        },
        at,
      ),
    ],
    session.uid,
    operation,
    key,
    fp,
  );

  if (committed.replayed) {
    const stored = committed.notificationId ? await getNotification(db, committed.notificationId) : null;
    if (!stored) throw new ApiError(404, "notification_not_found", "Notification not found");
    const counts = await getNotificationCounts(db, stored.id);
    const deliveries = await listNotificationDeliveries(db, stored.id);
    return c.json({ notification: adminNotificationJson(stored, counts), deliveries, replayed: true }, 200);
  }

  const targets = await listPushTargets(db, notification.audience, notification.targetUid);
  const pushPayload: FcmPushPayload = {
    notificationId: notification.id,
    title: notification.title,
    body: notification.body,
    kind: notification.kind,
    link,
  };
  interface AttemptOutcome {
    deviceTokenId: string;
    deviceId: string;
    platform: string;
    status: "delivered" | "failed" | "skipped";
    errorCode: string | null;
    stale: boolean;
  }
  const outcomes: AttemptOutcome[] = [];
  for (let offset = 0; offset < targets.length; offset += 6) {
    const chunk = targets.slice(offset, offset + 6);
    const results = await Promise.all(
      chunk.map(async (target): Promise<AttemptOutcome> => {
        if (target.status === "stale") {
          return {
            deviceTokenId: target.id,
            deviceId: target.deviceId,
            platform: target.platform,
            status: "skipped",
            errorCode: "token_stale",
            stale: false,
          };
        }
        const result = await sendFcmPush(c.env, target.token, pushPayload, at);
        return {
          deviceTokenId: target.id,
          deviceId: target.deviceId,
          platform: target.platform,
          status: result.ok ? "delivered" : "failed",
          errorCode: result.ok ? null : result.errorCode ?? "push_failed",
          stale: !result.ok && result.stale === true,
        };
      }),
    );
    outcomes.push(...results);
  }

  if (outcomes.length > 0) {
    const statements: D1PreparedStatement[] = [];
    for (const outcome of outcomes) {
      statements.push(
        db
          .prepare(
            `INSERT INTO notification_deliveries
               (id, notification_id, device_token_id, device_id, platform, status, error_code, attempted_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)
             ON CONFLICT(notification_id, device_token_id) DO UPDATE SET
               status = excluded.status,
               error_code = excluded.error_code,
               attempted_at = excluded.attempted_at`,
          )
          .bind(
            newId("dlv"),
            notification.id,
            outcome.deviceTokenId,
            outcome.deviceId,
            outcome.platform,
            outcome.status,
            outcome.errorCode,
            at,
          ),
      );
      if (outcome.stale) {
        statements.push(
          db
            .prepare(
              "UPDATE device_tokens SET status = 'stale', stale_at = ?, last_error = ? WHERE id = ? AND status = 'active'",
            )
            .bind(at, outcome.errorCode ?? "token_invalid", outcome.deviceTokenId),
        );
      }
    }
    await db.batch(statements);
  }

  const counts = await getNotificationCounts(db, notification.id);
  const deliveries = await listNotificationDeliveries(db, notification.id);
  return c.json({ notification: adminNotificationJson(notification, counts), deliveries, replayed: false }, 201);
});

// ---------------------------------------------------------------------------
// Private customer <-> shop chat
// ---------------------------------------------------------------------------

const chatIdPattern = /^[A-Za-z0-9._:-]{8,128}$/;

const chatSendSchema = z
  .object({
    id: z.string().regex(chatIdPattern, "Invalid message id"),
    body: z.string().min(1).max(CHAT_MAX_BODY),
  })
  .strict();

const chatAckSchema = z
  .object({
    ids: z.array(z.string().regex(chatIdPattern, "Invalid message id")).max(200),
  })
  .strict();

const chatNicknameSchema = z
  .object({
    nickname: z.string().trim().max(CHAT_MAX_NICKNAME),
  })
  .strict();

function chatViewerRole(session: { isAdmin: boolean }): ChatRole {
  return session.isAdmin ? "admin" : "customer";
}

/**
 * Drains queued chat pushes after the message response is returned. When no
 * ExecutionContext exists (direct unit-test requests), rows stay queued for
 * `processChatPushOutbox` or the scheduled cron.
 */
function deliverChatPushesSoon(c: AppContext, at: number): void {
  try {
    const ctx = c.executionCtx;
    ctx.waitUntil(processChatPushOutbox(c.env, at).catch(() => undefined));
  } catch {
    // No ExecutionContext in direct requests; the scheduled cron drains it.
  }
}

async function chatThreadResponse(
  db: D1Database,
  customerUid: string,
  viewerRole: ChatRole,
  query: ThreadQuery,
) {
  const page = await readThreadPage(db, customerUid, viewerRole, query);
  const conversation = await getConversationView(db, customerUid, viewerRole);
  return {
    conversation,
    messages: page.messages.map((message) => chatMessageJson(message, viewerRole)),
    nextCursor: page.nextCursor,
    syncCursor: page.syncCursor,
    hasMore: page.hasMore,
  };
}

app.get("/api/v1/chat", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const db = c.env.DB;
  const at = nowMs();
  const role = chatViewerRole(session);
  await pruneChatMessages(db, at);
  await ensureConversation(db, session.uid, at);
  return c.json(
    await chatThreadResponse(db, session.uid, role, {
      after: c.req.query("after"),
      before: c.req.query("before"),
      limit: c.req.query("limit"),
    }),
  );
});

app.post("/api/v1/chat/messages", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const body = await parseBody(c, chatSendSchema);
  const db = c.env.DB;
  const at = nowMs();
  const role = chatViewerRole(session);
  const stored = await insertChatMessage(db, {
    id: body.id,
    customerUid: session.uid,
    senderUid: session.uid,
    senderRole: role,
    body: body.body,
    at,
    customerName: session.name,
  });
  if (!stored.replayed) {
    await auditStatement(db, {
      actorUid: session.uid,
      actorName: session.name,
      action: "chat.message",
      entity: "chat",
      entityId: session.uid,
      summary: "Chat message sent to the shop",
      device: session.device,
    }).run();
    deliverChatPushesSoon(c, stored.message.createdAt);
  }
  return c.json(
    { message: chatMessageJson(stored.message, role), replayed: stored.replayed },
    stored.replayed ? 200 : 201,
  );
});

app.post("/api/v1/chat/ack", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const body = await parseBody(c, chatAckSchema);
  const role = chatViewerRole(session);
  const acknowledged = await acknowledgeMessages(c.env.DB, session.uid, role, body.ids, nowMs());
  return c.json({ acknowledged });
});

app.post("/api/v1/chat/read", async (c) => {
  const session = await requireAuth(c.req.raw, c.env);
  const role = chatViewerRole(session);
  const marked = await markThreadRead(c.env.DB, session.uid, role, nowMs());
  return c.json({ marked, unreadCount: 0 });
});

app.get("/api/v1/admin/chat", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  await pruneChatMessages(c.env.DB, nowMs());
  return c.json({ conversations: await listConversationsForAdmin(c.env.DB) });
});

app.get("/api/v1/admin/chat/:uid", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const db = c.env.DB;
  const at = nowMs();
  const customer = await requireChatCustomer(db, c.req.param("uid"));
  await pruneChatMessages(db, at);
  await ensureConversation(db, customer.uid, at);
  return c.json(
    await chatThreadResponse(db, customer.uid, "admin", {
      after: c.req.query("after"),
      before: c.req.query("before"),
      limit: c.req.query("limit"),
    }),
  );
});

app.patch("/api/v1/admin/chat/:uid/nickname", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const body = await parseBody(c, chatNicknameSchema);
  const db = c.env.DB;
  const at = nowMs();
  const customer = await requireChatCustomer(db, c.req.param("uid"));
  const nickname = body.nickname.trim();
  await setConversationNickname(db, customer.uid, nickname, at);
  await auditStatement(db, {
    actorUid: session.uid,
    actorName: session.name,
    action: "chat.nickname",
    entity: "chat",
    entityId: customer.uid,
    summary: nickname.length === 0 ? "Cleared customer chat nickname" : "Set customer chat nickname",
    device: session.device,
  }).run();
  return c.json({ conversation: await getConversationView(db, customer.uid, "admin") });
});

app.post("/api/v1/admin/chat/:uid/messages", async (c) => {
  const session = await requireAdmin(c.req.raw, c.env);
  const body = await parseBody(c, chatSendSchema);
  const db = c.env.DB;
  const at = nowMs();
  const customer = await requireChatCustomer(db, c.req.param("uid"));
  const stored = await insertChatMessage(db, {
    id: body.id,
    customerUid: customer.uid,
    senderUid: session.uid,
    senderRole: "admin",
    body: body.body,
    at,
    customerName: customer.name,
  });
  if (!stored.replayed) {
    await auditStatement(db, {
      actorUid: session.uid,
      actorName: session.name,
      action: "chat.message",
      entity: "chat",
      entityId: customer.uid,
      summary: "Admin chat message sent to a customer",
      device: session.device,
    }).run();
    deliverChatPushesSoon(c, stored.message.createdAt);
  }
  return c.json(
    { message: chatMessageJson(stored.message, "admin"), replayed: stored.replayed },
    stored.replayed ? 200 : 201,
  );
});

app.post("/api/v1/admin/chat/:uid/ack", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const body = await parseBody(c, chatAckSchema);
  const customer = await requireChatCustomer(c.env.DB, c.req.param("uid"));
  const acknowledged = await acknowledgeMessages(c.env.DB, customer.uid, "admin", body.ids, nowMs());
  return c.json({ acknowledged });
});

app.post("/api/v1/admin/chat/:uid/read", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const customer = await requireChatCustomer(c.env.DB, c.req.param("uid"));
  const marked = await markThreadRead(c.env.DB, customer.uid, "admin", nowMs());
  return c.json({ marked, unreadCount: 0 });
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
      imageUrl: "image_url",
      isAvailable: "is_available",
      availability: "availability",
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
      discountPercent: "discount_percent",
      discountProductIds: "discount_product_ids",
      discountCategoryIds: "discount_category_ids",
      version: "version",
      updatedAt: "updated_at",
    },
    jsonFields: {
      theme: "theme",
      hero: "hero",
      sections: "sections",
      discountProductIds: "discount_product_ids",
      discountCategoryIds: "discount_category_ids",
    },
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
      createdAt: "created_at",
      updatedAt: "updated_at",
    },
    booleanFields: new Set(["isActive", "mustChangePassword"]),
    dateFields: new Set(["createdAt", "updatedAt"]),
  },
  orders: { table: "orders", idColumn: "id", idPrefix: "ord", schema: z.never(), readOnly: true, fields: {} },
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

/**
 * Keep the three-state `availability` and the compatibility `is_available`
 * boolean in step whichever field an admin client sends. Only fields present
 * in the request are touched, so a partial update never downgrades a status.
 */
function syncAvailability(raw: Row, body: Row): void {
  if ("availability" in body) {
    raw.is_available = body.availability === "available" ? 1 : 0;
    return;
  }
  if ("isAvailable" in body) {
    raw.availability = body.isAvailable === true ? "available" : "sold_out";
  }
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

// ---------------------------------------------------------------------------
// Campaign lifecycle, discount pricing and transactional campaign events
// ---------------------------------------------------------------------------

function normalizeIdList(ids: string[]): string[] {
  return Array.from(new Set(ids)).sort();
}

function campaignInsertStatement(db: D1Database, campaign: CampaignRow): D1PreparedStatement {
  return db
    .prepare(
      `INSERT INTO campaigns
         (id, name, slug, status, published_at, published_by, starts_at, ends_at,
          theme, hero, sections, discount_percent, discount_product_ids,
          discount_category_ids, version, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
    .bind(
      campaign.id,
      campaign.name,
      campaign.slug,
      campaign.status,
      campaign.publishedAt,
      campaign.publishedBy,
      campaign.startsAt,
      campaign.endsAt,
      JSON.stringify(campaign.theme),
      JSON.stringify(campaign.hero),
      JSON.stringify(campaign.sections),
      campaign.discountPercent,
      JSON.stringify(campaign.discountProductIds),
      JSON.stringify(campaign.discountCategoryIds),
      campaign.version,
      campaign.updatedAt,
    );
}

function campaignUpdateStatement(db: D1Database, campaign: CampaignRow): D1PreparedStatement {
  return db
    .prepare(
      `UPDATE campaigns SET
         name = ?, slug = ?, status = ?, published_at = ?, published_by = ?,
         starts_at = ?, ends_at = ?, theme = ?, hero = ?, sections = ?,
         discount_percent = ?, discount_product_ids = ?, discount_category_ids = ?,
         version = ?, updated_at = ?
       WHERE id = ?`,
    )
    .bind(
      campaign.name,
      campaign.slug,
      campaign.status,
      campaign.publishedAt,
      campaign.publishedBy,
      campaign.startsAt,
      campaign.endsAt,
      JSON.stringify(campaign.theme),
      JSON.stringify(campaign.hero),
      JSON.stringify(campaign.sections),
      campaign.discountPercent,
      JSON.stringify(campaign.discountProductIds),
      JSON.stringify(campaign.discountCategoryIds),
      campaign.version,
      campaign.updatedAt,
      campaign.id,
    );
}

/**
 * Moves any other published campaign back to draft in the same batch as the
 * replacement. Returns which replaced campaigns were customer-visible at `at`
 * so the caller can decide whether a deactivation alert is warranted (it is
 * suppressed when the new campaign goes live in the same publish action, so
 * one publish action produces one meaningful alert).
 */
async function deactivateOtherPublishedCampaigns(
  db: D1Database,
  exceptId: string,
  at: number,
  statements: D1PreparedStatement[],
): Promise<Array<{ campaign: CampaignRow; nextVersion: number }>> {
  const replacedLive: Array<{ campaign: CampaignRow; nextVersion: number }> = [];
  const others = (await listCampaigns(db)).filter(
    (row) => row.id !== exceptId && row.status === "published",
  );
  for (const other of others) {
    const nextVersion = other.version + 1;
    statements.push(
      db
        .prepare(
          "UPDATE campaigns SET status = 'draft', published_at = NULL, version = ?, updated_at = ? WHERE id = ? AND status = 'published'",
        )
        .bind(nextVersion, at, other.id),
    );
    if (isCampaignLiveAt(other, at)) {
      replacedLive.push({ campaign: { ...other, status: "draft", publishedAt: null, version: nextVersion, updatedAt: at }, nextVersion });
    }
  }
  return replacedLive;
}

function campaignAuditStatement(
  db: D1Database,
  session: Session,
  action: string,
  campaignId: string,
  summary: string,
  at: number,
): D1PreparedStatement {
  return auditStatement(
    db,
    {
      actorUid: session.uid,
      actorName: session.name,
      action,
      entity: "campaigns",
      entityId: campaignId,
      summary,
      device: session.device,
    },
    at,
  );
}

/**
 * Delivers any queued campaign events after the response is returned. When no
 * ExecutionContext exists (unit tests calling `app.request` directly), events
 * stay queued for the scheduled job or an explicit `processCampaignOutbox`.
 */
function deliverCampaignEventsSoon(c: AppContext, at: number): void {
  try {
    const ctx = c.executionCtx;
    ctx.waitUntil(processCampaignOutbox(c.env, at).catch(() => undefined));
  } catch {
    // No ExecutionContext in direct requests; the scheduled cron drains it.
  }
}

async function handleCampaignCreate(
  c: AppContext,
  session: Session,
  key: string,
): Promise<Response> {
  const db = c.env.DB;
  const body = await parseBody(c, campaignSchema);
  const operation = "campaigns.create";
  const fp = await fingerprint(operation, session.uid, body);
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const startsAt = parseTimestamp(body.startsAt);
  const endsAt = parseTimestamp(body.endsAt);
  if (endsAt <= startsAt) {
    throw new ApiError(400, "validation_error", "End date must be after the start date");
  }
  const at = nowMs();
  const wantsPublished = body.status === "published";
  if (wantsPublished && at >= endsAt) {
    throw new ApiError(
      409,
      "campaign_expired",
      "This campaign has already ended. Choose a future end date before publishing.",
    );
  }
  const id = body.id ?? newId("camp");
  const campaign: CampaignRow = {
    id,
    name: body.name,
    slug: body.slug,
    status: wantsPublished ? "published" : "draft",
    publishedAt: wantsPublished ? at : null,
    publishedBy: wantsPublished ? session.uid : null,
    startsAt,
    endsAt,
    theme: body.theme,
    hero: body.hero,
    sections: body.sections,
    discountPercent: body.discountPercent,
    discountProductIds: normalizeIdList(body.discountProductIds),
    discountCategoryIds: normalizeIdList(body.discountCategoryIds),
    version: 1,
    updatedAt: at,
  };

  const statements: D1PreparedStatement[] = [];
  const replacedLive = wantsPublished
    ? await deactivateOtherPublishedCampaigns(db, id, at, statements)
    : [];
  statements.push(campaignInsertStatement(db, campaign));
  let emitsEvent = false;
  if (wantsPublished && isCampaignLiveAt(campaign, at)) {
    // Publish action produces one alert: activation of the new campaign. The
    // replaced campaign's deactivation is folded into this same alert.
    statements.push(
      campaignTransitionMarkStatement(db, id, "started", campaign.startsAt, at),
      campaignEventStatement(db, {
        campaign,
        revision: campaign.version,
        transition: "activated",
        dedupeKey: `activated:${id}:${campaign.version}`,
        at,
      }),
    );
    emitsEvent = true;
  } else if (replacedLive.length > 0) {
    // New campaign is scheduled in the future; the only customer-visible
    // change now is the previously live campaign ending.
    for (const replaced of replacedLive) {
      statements.push(
        campaignEventStatement(db, {
          campaign: replaced.campaign,
          revision: replaced.nextVersion,
          transition: "deactivated",
          dedupeKey: `deactivated:${replaced.campaign.id}:${replaced.nextVersion}`,
          at,
        }),
      );
    }
    emitsEvent = true;
  }
  const response = { item: campaignToJson(campaign) };
  statements.push(
    idempotencyStatement(db, session.uid, operation, key, fp, "campaigns", id, response, at),
    campaignAuditStatement(db, session, operation, id, "Campaign created", at),
    bumpContentVersion(db, at),
  );
  await commitBatch(db, statements, session.uid, operation, key, fp);
  if (emitsEvent) deliverCampaignEventsSoon(c, at);
  return c.json(response, 201);
}

const BUILT_IN_NEW_YEAR_IDS = new Set(["camp-new-year-2027-midnight", "new-year-2027-midnight"]);
const BUILT_IN_NEW_YEAR_SLUGS = new Set(["new-year-2027-midnight"]);

function isBuiltInNewYearCampaign(id: string, slug?: string | null): boolean {
  return BUILT_IN_NEW_YEAR_IDS.has(id) || (!!slug && BUILT_IN_NEW_YEAR_SLUGS.has(slug));
}

async function handleCampaignPatch(
  c: AppContext,
  session: Session,
  key: string,
  id: string,
): Promise<Response> {
  const db = c.env.DB;
  if (isBuiltInNewYearCampaign(id)) {
    throw new ApiError(
      409,
      "campaign_read_only",
      "The built-in New Year campaign can only be published or unpublished.",
    );
  }
  const rawBody = await parseBody(c, z.record(z.string(), z.unknown()));
  const editableKeys = [
    "name",
    "slug",
    "startsAt",
    "endsAt",
    "theme",
    "hero",
    "sections",
    "discountPercent",
    "discountProductIds",
    "discountCategoryIds",
  ] as const;
  const picked: Record<string, unknown> = {};
  for (const field of editableKeys) {
    if (field in rawBody) picked[field] = rawBody[field];
  }
  const parsed = campaignEditableSchema.safeParse(picked);
  if (!parsed.success) {
    throw new ApiError(
      400,
      "validation_error",
      parsed.error.issues.map((issue) => issue.message).join("; "),
    );
  }
  const patch = parsed.data;
  const operation = "campaigns.update";
  const fp = await fingerprint(operation, session.uid, { id, patch });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const before = await getCampaign(db, id);
  if (!before) throw new ApiError(404, "not_found", "Resource not found");
  if (isBuiltInNewYearCampaign(before.id, before.slug)) {
    throw new ApiError(
      409,
      "campaign_read_only",
      "The built-in New Year campaign can only be published or unpublished.",
    );
  }
  const at = nowMs();
  let after: CampaignRow = { ...before };
  if (patch.name !== undefined) after.name = patch.name;
  if (patch.slug !== undefined) after.slug = patch.slug;
  if (patch.startsAt !== undefined) after.startsAt = parseTimestamp(patch.startsAt);
  if (patch.endsAt !== undefined) after.endsAt = parseTimestamp(patch.endsAt);
  if (patch.theme !== undefined) after.theme = patch.theme;
  if (patch.hero !== undefined) after.hero = patch.hero;
  if (patch.sections !== undefined) after.sections = patch.sections;
  if (patch.discountProductIds !== undefined) {
    after.discountProductIds = normalizeIdList(patch.discountProductIds);
  }
  if (patch.discountCategoryIds !== undefined) {
    after.discountCategoryIds = normalizeIdList(patch.discountCategoryIds);
  }
  if (patch.discountPercent !== undefined) after.discountPercent = patch.discountPercent;
  if (after.endsAt <= after.startsAt) {
    throw new ApiError(400, "validation_error", "End date must be after the start date");
  }

  if (!campaignMaterialChanged(before, after)) {
    // Unchanged saves and internal-only edits never bump the revision or alert.
    const unchanged = { item: campaignToJson(before) };
    await commitBatch(
      db,
      [idempotencyStatement(db, session.uid, operation, key, fp, "campaigns", id, unchanged, at)],
      session.uid,
      operation,
      key,
      fp,
    );
    return c.json(unchanged, 200);
  }

  const nextVersion = before.version + 1;
  after.version = nextVersion;
  after.updatedAt = at;

  const statements: D1PreparedStatement[] = [];
  const wasLive = before.status === "published" && isCampaignLiveAt(before, at);
  const isLive = after.status === "published" && isCampaignLiveAt(after, at);
  let emitsEvent = false;
  if (after.status === "published") {
    if (isLive) {
      // Mark the current start as handled so the cron does not send a second
      // "started" alert for a campaign that was published/edited live.
      statements.push(
        campaignTransitionMarkStatement(db, id, "started", after.startsAt, at),
        campaignEventStatement(db, {
          campaign: after,
          revision: nextVersion,
          transition: "edited",
          dedupeKey: `edited:${id}:${nextVersion}`,
          at,
        }),
      );
      emitsEvent = true;
    } else if (wasLive) {
      // A live campaign was edited out of its live window: moving the start
      // into the future removes it now; moving the end into the past also
      // expires it immediately.
      if (at >= after.endsAt) {
        after = { ...after, status: "draft", publishedAt: null };
        statements.push(campaignTransitionMarkStatement(db, id, "expired", after.endsAt, at));
      }
      statements.push(
        campaignEventStatement(db, {
          campaign: after,
          revision: nextVersion,
          transition: "deactivated",
          dedupeKey: `deactivated:${id}:${nextVersion}`,
          at,
        }),
      );
      emitsEvent = true;
    }
  }
  statements.push(
    campaignUpdateStatement(db, after),
    idempotencyStatement(
      db,
      session.uid,
      operation,
      key,
      fp,
      "campaigns",
      id,
      { item: campaignToJson(after) },
      at,
    ),
    campaignAuditStatement(db, session, operation, id, "Campaign updated", at),
    bumpContentVersion(db, at),
  );
  await commitBatch(db, statements, session.uid, operation, key, fp);
  if (emitsEvent) deliverCampaignEventsSoon(c, at);
  return c.json({ item: campaignToJson(after) }, 200);
}

async function handleCampaignAction(
  c: AppContext,
  session: Session,
  key: string,
  id: string,
  action: "publish" | "unpublish" | "reset",
): Promise<Response> {
  const db = c.env.DB;
  const operation = `campaigns.${action}`;
  const fp = await fingerprint(operation, session.uid, { id, action });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const campaign = await getCampaign(db, id);
  if (!campaign) throw new ApiError(404, "campaign_not_found", "Campaign not found");
  if (action === "reset" && isBuiltInNewYearCampaign(campaign.id, campaign.slug)) {
    throw new ApiError(
      409,
      "campaign_read_only",
      "The built-in New Year campaign can only be published or unpublished.",
    );
  }
  const at = nowMs();
  const statements: D1PreparedStatement[] = [];
  let next = campaign;
  let emitsEvent = false;
  let summary = "Campaign updated";

  if (action === "publish") {
    if (campaign.status === "published") {
      // Publishing the already-published campaign is a no-op: no extra alert,
      // no revision bump.
      const unchanged = { campaign: campaignToJson(campaign) };
      await commitBatch(
        db,
        [idempotencyStatement(db, session.uid, operation, key, fp, "campaigns", id, unchanged, at)],
        session.uid,
        operation,
        key,
        fp,
      );
      return c.json(unchanged, 200);
    }
    if (at >= campaign.endsAt) {
      throw new ApiError(
        409,
        "campaign_expired",
        "This campaign has already ended. Update its end date before publishing.",
      );
    }
    const nextVersion = campaign.version + 1;
    const replacedLive = await deactivateOtherPublishedCampaigns(db, id, at, statements);
    next = {
      ...campaign,
      status: "published",
      publishedAt: at,
      publishedBy: session.uid,
      version: nextVersion,
      updatedAt: at,
    };
    statements.push(campaignUpdateStatement(db, next));
    if (isCampaignLiveAt(next, at)) {
      statements.push(
        campaignTransitionMarkStatement(db, id, "started", next.startsAt, at),
        campaignEventStatement(db, {
          campaign: next,
          revision: nextVersion,
          transition: "activated",
          dedupeKey: `activated:${id}:${nextVersion}`,
          at,
        }),
      );
      emitsEvent = true;
    } else if (replacedLive.length > 0) {
      for (const replaced of replacedLive) {
        statements.push(
          campaignEventStatement(db, {
            campaign: replaced.campaign,
            revision: replaced.nextVersion,
            transition: "deactivated",
            dedupeKey: `deactivated:${replaced.campaign.id}:${replaced.nextVersion}`,
            at,
          }),
        );
      }
      emitsEvent = true;
    }
    summary = "Campaign published";
  } else if (action === "unpublish") {
    if (campaign.status !== "published") {
      const unchanged = { campaign: campaignToJson(campaign) };
      await commitBatch(
        db,
        [idempotencyStatement(db, session.uid, operation, key, fp, "campaigns", id, unchanged, at)],
        session.uid,
        operation,
        key,
        fp,
      );
      return c.json(unchanged, 200);
    }
    const nextVersion = campaign.version + 1;
    const wasLive = isCampaignLiveAt(campaign, at);
    next = {
      ...campaign,
      status: "draft",
      publishedAt: null,
      version: nextVersion,
      updatedAt: at,
    };
    statements.push(campaignUpdateStatement(db, next));
    if (wasLive) {
      statements.push(
        campaignEventStatement(db, {
          campaign: next,
          revision: nextVersion,
          transition: "deactivated",
          dedupeKey: `deactivated:${id}:${nextVersion}`,
          at,
        }),
      );
      emitsEvent = true;
    }
    summary = "Campaign unpublished";
  } else {
    const wasLive = campaign.status === "published" && isCampaignLiveAt(campaign, at);
    const nextVersion = campaign.version + 1;
    next = {
      ...campaign,
      status: "draft",
      publishedAt: null,
      discountPercent: 0,
      discountProductIds: [],
      discountCategoryIds: [],
      version: nextVersion,
      updatedAt: at,
    };
    statements.push(campaignUpdateStatement(db, next));
    if (wasLive) {
      statements.push(
        campaignEventStatement(db, {
          campaign: next,
          revision: nextVersion,
          transition: "reset",
          dedupeKey: `reset:${id}:${nextVersion}`,
          at,
        }),
      );
      emitsEvent = true;
    }
    summary = "Campaign reset to draft with no discount";
  }

  const response = { campaign: campaignToJson(next) };
  statements.push(
    idempotencyStatement(db, session.uid, operation, key, fp, "campaigns", id, response, at),
    campaignAuditStatement(db, session, operation, id, summary, at),
    bumpContentVersion(db, at),
  );
  await commitBatch(db, statements, session.uid, operation, key, fp);
  if (emitsEvent) deliverCampaignEventsSoon(c, at);
  return c.json(response, 200);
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

  const [todayOrders, todayRevenue, activeCustomers] = await Promise.all([
    db.prepare("SELECT COUNT(*) AS n FROM orders WHERE created_at >= ?").bind(dayStart).first<{ n: number }>(),
    db
      .prepare("SELECT COALESCE(SUM(total_paise), 0) AS n FROM orders WHERE status = 'completed' AND updated_at >= ?")
      .bind(dayStart)
      .first<{ n: number }>(),
    db
      .prepare("SELECT COUNT(*) AS n FROM customers WHERE role = 'regular' AND is_active = 1")
      .first<{ n: number }>(),
  ]);

  return c.json({
    todayOrders: todayOrders?.n ?? 0,
    todayRevenuePaise: todayRevenue?.n ?? 0,
    activeCustomers: activeCustomers?.n ?? 0,
  });
});

app.get("/api/v1/admin/customers/:uid", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const uid = c.req.param("uid");
  const [customer, orders] = await Promise.all([
    getCustomer(c.env.DB, uid),
    listOrders(c.env.DB, uid),
  ]);
  if (!customer) throw new ApiError(404, "not_found", "Customer not found");
  return c.json({
    customer: customerToJson(customer),
    orders: await ordersToJson(c.env.DB, orders),
  });
});

app.get("/api/v1/admin/cloudflare-usage", async (c) => {
  await requireAdmin(c.req.raw, c.env);
  const day = new Date().toISOString().slice(0, 10);
  const row = await c.env.DB.prepare("SELECT api_requests FROM usage_daily WHERE day = ?")
    .bind(day)
    .first<{ api_requests: number }>();
  return c.json({
    day,
    apiRequestsToday: Number(row?.api_requests ?? 0),
    limits: {
      workerRequestsPerDay: 100000,
      workerCpuMsPerInvocation: 10,
      d1RowsReadPerDay: 5000000,
      d1RowsWrittenPerDay: 100000,
      d1StorageMb: 500,
      d1TotalStorageGb: 5,
      resetUtc: "00:00 UTC",
    },
    trackingNote:
      "API requests recorded by this app today. Cloudflare account usage can also include requests outside this API.",
  });
});

app.get("/api/v1/developer/email-settings", async (c) => {
  await requireDeveloper(c.req.raw, c.env);
  return c.json(await emailSettingsView(c.env));
});

const emailSettingsSchema = z.object({
  username: z.string().max(254),
  appPassword: z.string().max(128).optional(),
});

app.patch("/api/v1/developer/email-settings", async (c) => {
  const session = await requireDeveloper(c.req.raw, c.env);
  const body = await parseBody(c, emailSettingsSchema);
  const settings = await saveEmailSettings(c.env, session, body);
  await c.env.DB.batch([
    auditStatement(c.env.DB, {
      actorUid: session.uid,
      actorName: session.name,
      action: "email_settings.update",
      entity: "settings",
      entityId: "smtp",
      summary: "Gmail email delivery settings updated",
      device: session.device,
    }),
  ]);
  return c.json(settings);
});

app.delete("/api/v1/developer/email-settings", async (c) => {
  const session = await requireDeveloper(c.req.raw, c.env);
  const settings = await resetEmailSettings(c.env);
  await c.env.DB.batch([
    auditStatement(c.env.DB, {
      actorUid: session.uid,
      actorName: session.name,
      action: "email_settings.reset",
      entity: "settings",
      entityId: "smtp",
      summary: "Gmail email delivery settings reset to Worker defaults",
      device: session.device,
    }),
  ]);
  return c.json(settings);
});

const testEmailSchema = z.object({ to: z.string().max(254).optional() });

app.post("/api/v1/developer/email-settings/test", async (c) => {
  const session = await requireDeveloper(c.req.raw, c.env);
  const body = await parseBody(c, testEmailSchema);
  const settings = await emailSettingsView(c.env);
  const to = (body.to ?? settings.username).trim().toLowerCase();
  if (!to) throw new ApiError(400, "email_unavailable", "Save a Gmail address first.");
  try {
    await sendTestEmail(c.env, to);
  } catch (error) {
    if (error instanceof SmtpNotConfiguredError) {
      throw new ApiError(503, "email_unavailable", "Add a Gmail address and App Password first.");
    }
    console.error("Test email failed:", error instanceof Error ? error.message : "unknown error");
    throw new ApiError(502, "email_test_failed", "Gmail rejected the login or connection. Check the Gmail address and App Password.");
  }
  await c.env.DB.batch([
    auditStatement(c.env.DB, {
      actorUid: session.uid,
      actorName: session.name,
      action: "email_settings.test",
      entity: "settings",
      entityId: "smtp",
      summary: "Test email sent",
      device: session.device,
    }),
  ]);
  return c.json({ sent: true, to });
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
    return c.json({ orders: await ordersToJson(c.env.DB, orders) });
  }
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

  if (resource === "campaigns") {
    return handleCampaignCreate(c, session, key);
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
  if (resource === "products") syncAvailability(raw, body as Row);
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

  if (resource === "campaigns") {
    return handleCampaignPatch(c, session, key, id);
  }

  const config = configFor(resource);
  if (config.readOnly) throw new ApiError(405, "method_not_allowed", "Resource is read-only");

  // Use a permissive object for partial updates; values are still converted
  // through the resource's typed column map and bound as SQL parameters.
  const body = await parseBody(c, z.record(z.string(), z.unknown()));
  if (resource === "customers") {
    if ("role" in body && !["regular", "admin", "developer"].includes(String(body.role))) {
      throw new ApiError(400, "validation_error", "Invalid customer role");
    }
    if ("isActive" in body && typeof body.isActive !== "boolean") {
      throw new ApiError(400, "validation_error", "isActive must be a boolean");
    }
  }
  if (resource === "products" && "availability" in body) {
    const availability = z
      .enum(["available", "sold_out", "temporarily_unavailable"])
      .safeParse(body.availability);
    if (!availability.success) {
      throw new ApiError(
        400,
        "validation_error",
        "availability must be available, sold_out or temporarily_unavailable",
      );
    }
  }
  const operation = `${resource}.update`;
  const fp = await fingerprint(operation, session.uid, { id, ...body });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const row = await getResourceRow(db, config, id);
  if (!row) throw new ApiError(404, "not_found", "Resource not found");
  if (resource === "customers") {
    const protectedAccount = row.role === "admin" || row.role === "developer";
    const deactivating = body.isActive === false;
    const changingRole = "role" in body && body.role !== row.role;
    if ((id === session.uid || protectedAccount) && (deactivating || changingRole)) {
      throw new ApiError(403, "protected_account", "Admin and developer accounts cannot be deactivated or changed here");
    }
  }
  const at = nowMs();
  const raw: Row = { ...row };
  for (const [apiKey, column] of Object.entries(config.fields)) {
    if (apiKey in body && apiKey !== config.idColumn) raw[column] = toDbValue(apiKey, body[apiKey], config);
  }
  if (resource === "products") syncAvailability(raw, body);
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
    const protectedRole = row.role === "admin" || row.role === "developer";
    if (id === session.uid || protectedRole) {
      throw new ApiError(403, "protected_account", "Admin and developer accounts cannot be removed");
    }
    const history = await db
      .prepare("SELECT COUNT(*) AS n FROM orders WHERE user_id = ?")
      .bind(id)
      .first<{ n: number }>();
    if (Number(history?.n ?? 0) > 0) throw new Error("customer_has_history_conflict");
  }
  const at = nowMs();
  const response = { deleted: true, id };
  const campaignCleanup = resource === "campaigns"
    ? [
        db.prepare(
          `DELETE FROM notifications
           WHERE created_by = 'campaign-automation'
             AND (id IN (SELECT notification_id FROM campaign_event_outbox WHERE campaign_id = ? AND notification_id IS NOT NULL)
                  OR (CASE WHEN json_valid(link_payload) THEN json_extract(link_payload, '$.campaignId') END) = ?)`,
        ).bind(id, id),
        db.prepare("DELETE FROM campaign_event_outbox WHERE campaign_id = ?").bind(id),
        db.prepare("DELETE FROM campaign_transition_marks WHERE campaign_id = ?").bind(id),
      ]
    : [];
  await commitBatch(
    db,
    [
      ...campaignCleanup,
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

  if (resource === "campaigns" && (action === "publish" || action === "unpublish" || action === "reset")) {
    return handleCampaignAction(c, session, key, id, action);
  }

  let requestedAvailability: "available" | "sold_out" | "temporarily_unavailable" | null = null;
  if (resource === "products" && action === "availability") {
    const text = await c.req.text();
    if (text.trim()) {
      let parsedJson: unknown;
      try {
        parsedJson = JSON.parse(text);
      } catch {
        throw new ApiError(400, "invalid_json", "Request body must be JSON");
      }
      const parsed = z
        .object({
          availability: z.enum(["available", "sold_out", "temporarily_unavailable"]),
        })
        .strict()
        .safeParse(parsedJson);
      if (!parsed.success) {
        throw new ApiError(
          400,
          "validation_error",
          "availability must be available, sold_out or temporarily_unavailable",
        );
      }
      requestedAvailability = parsed.data.availability;
    }
  }

  const fp = await fingerprint(operation, session.uid, {
    id,
    action,
    ...(requestedAvailability ? { availability: requestedAvailability } : {}),
  });
  const replay = await checkIdempotency(db, session.uid, operation, key, fp);
  if (replay) return c.json({ ...(replay as object), replayed: true }, 200);

  const at = nowMs();
  const statements: D1PreparedStatement[] = [];
  let response: Record<string, unknown>;

  if (resource === "products" && (action === "toggle" || action === "availability")) {
    const product = await getProduct(db, id);
    if (!product) throw new Error("product_not_found");
    const next =
      requestedAvailability ??
      (product.availability === "available" ? "sold_out" : "available");
    statements.push(
      db
        .prepare("UPDATE products SET is_available = ?, availability = ? WHERE id = ?")
        .bind(next === "available" ? 1 : 0, next, product.id),
    );
    response = { product: { ...product, isAvailable: next === "available", availability: next } };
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
    JSON.stringify({
      ok: false,
      error: mapped.code,
      message: mapped.message,
      ...(mapped.details ? { details: mapped.details } : {}),
    }),
    { status: mapped.status, headers: { "content-type": "application/json" } },
  );
});

export type { Env };
