import type { Offer, OrderStatus, Product } from "./domain";

export interface Env {
  DB: D1Database;
  /**
   * Firebase Auth configuration. The project id derives the ID-token issuer
   * (https://securetoken.google.com/<project>) and audience. FIREBASE_JWKS_URL
   * optionally overrides Google's Secure Token signing-key endpoint. Missing
   * FIREBASE_PROJECT_ID denies JWT authentication.
   */
  FIREBASE_PROJECT_ID?: string;
  FIREBASE_JWKS_URL?: string;
  /**
   * Dev-only test identity header. Requires BOTH this flag and DEPLOY_ENV=local.
   * Neither variable is set in wrangler.jsonc, so deployments deny it.
   */
  ALLOW_DEV_AUTH?: string;
  DEPLOY_ENV?: string;
  /**
   * FCM HTTP v1 service account. Prefer FIREBASE_SERVICE_ACCOUNT_JSON, or set
   * FIREBASE_CLIENT_EMAIL + FIREBASE_PRIVATE_KEY. Missing values leave
   * notifications stored in-app and record push delivery as failed/not
   * configured; they never lose a send.
   */
  FIREBASE_CLIENT_EMAIL?: string;
  FIREBASE_PRIVATE_KEY?: string;
  FIREBASE_SERVICE_ACCOUNT_JSON?: string;
  /**
   * Latest published Android release, served publicly by GET /api/v1/app/version
   * so installed apps can check for updates. Bump these alongside
   * `version:` in apps/mobile/pubspec.yaml before tagging a release.
   */
  LATEST_APP_VERSION_NAME?: string;
  LATEST_APP_VERSION_CODE?: string;
  LATEST_APP_APK_URL?: string;
  LATEST_APP_RELEASE_URL?: string;
  /**
   * Gmail SMTP for email login codes. SMTP_USER is the sending Gmail address
   * and SMTP_PASS is a Gmail app password; both are Worker secrets. SMTP_FROM
   * optionally overrides the From header, and SMTP_HOST/SMTP_PORT exist for
   * non-Gmail deployments. Missing values make OTP requests return 503.
   */
  SMTP_USER?: string;
  SMTP_PASS?: string;
  SMTP_FROM?: string;
  SMTP_HOST?: string;
  SMTP_PORT?: string;
  /** Optional dedicated key material for encrypting developer-saved SMTP passwords. */
  SMTP_SETTINGS_KEY?: string;
}

export interface ShopSettings {
  name: string;
  phone: string;
  address: string;
  hours: string;
  mapUrl: string;
  appDownloadUrl: string;
  whatsappNumber: string;
  upiId: string;
  defaultTheme: { primary: string; accent: string; surface: string; onSurface: string };
}

export interface CategoryRow {
  id: string;
  slug: string;
  name: string;
  nameTa: string;
  sortOrder: number;
  isActive: boolean;
}

export interface CustomerRow {
  uid: string;
  name: string;
  phone: string;
  role: "regular" | "admin" | "developer";
  isActive: boolean;
  mustChangePassword: boolean;
  createdAt: number;
  updatedAt: number;
}

export interface CampaignRow {
  id: string;
  name: string;
  slug: string;
  status: "draft" | "published";
  publishedAt: number | null;
  publishedBy: string | null;
  startsAt: number;
  endsAt: number;
  theme: unknown;
  hero: unknown;
  sections: unknown[];
  discountPercent: number;
  discountProductIds: string[];
  discountCategoryIds: string[];
  version: number;
  updatedAt: number;
}

export interface OrderRow {
  id: string;
  userId: string;
  customerName: string;
  customerPhone: string;
  totalPaise: number;
  status: OrderStatus;
  pickupAt: number;
  note: string;
  idempotencyKey: string;
  createdAt: number;
  updatedAt: number;
}

export interface OrderItemRow {
  productId: string;
  name: string;
  pricePaise: number;
  qty: number;
  lineTotalPaise: number;
}

export interface StatusEvent {
  status: OrderStatus;
  at: number;
  by: string;
}

export interface AuditInput {
  actorUid: string;
  actorName: string;
  action: string;
  entity: string;
  entityId: string;
  summary: string;
  device?: string | null;
}

type Row = Record<string, unknown>;

export function newId(prefix: string): string {
  return `${prefix}-${crypto.randomUUID()}`;
}

export function nowMs(): number {
  return Date.now();
}

export function iso(ms: number | null): string | null {
  return ms === null || ms === undefined ? null : new Date(ms).toISOString();
}

export function parseJson<T>(value: unknown, fallback: T): T {
  if (typeof value !== "string" || value.length === 0) return fallback;
  try {
    return JSON.parse(value) as T;
  } catch {
    return fallback;
  }
}

export function parseTimestamp(value: unknown): number {
  if (typeof value === "number" && Number.isFinite(value) && Number.isInteger(value)) return value;
  if (typeof value === "string" && value.trim() !== "") {
    const parsed = Date.parse(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  throw new Error("invalid_timestamp");
}

function text(row: Row, key: string): string {
  return String(row[key] ?? "");
}

function maybeText(row: Row, key: string): string | null {
  return row[key] === null || row[key] === undefined ? null : String(row[key]);
}

function integer(row: Row, key: string): number {
  return Number(row[key] ?? 0);
}

function maybeInteger(row: Row, key: string): number | null {
  return row[key] === null || row[key] === undefined ? null : Number(row[key]);
}

function flag(row: Row, key: string): boolean {
  return Number(row[key] ?? 0) === 1;
}

function productFromRow(row: Row): Product {
  // Older databases may not have the availability column yet; fall back to
  // the compatibility boolean so a missing migration never marks everything
  // as orderable.
  const rawAvailability = text(row, "availability");
  const availability: Product["availability"] =
    rawAvailability === "sold_out" || rawAvailability === "temporarily_unavailable" || rawAvailability === "available"
      ? rawAvailability
      : flag(row, "is_available")
        ? "available"
        : "sold_out";
  return {
    id: text(row, "id"),
    slug: text(row, "slug"),
    name: text(row, "name"),
    nameTa: text(row, "name_ta"),
    description: text(row, "description"),
    descriptionTa: text(row, "description_ta"),
    categoryId: text(row, "category_id"),
    pricePaise: integer(row, "price_paise"),
    imageUrl: text(row, "image_url"),
    isAvailable: availability === "available",
    availability,
    sortOrder: integer(row, "sort_order"),
    tags: parseJson<string[]>(row.tags, []),
    isFeatured: flag(row, "is_featured"),
  };
}

function categoryFromRow(row: Row): CategoryRow {
  return {
    id: text(row, "id"),
    slug: text(row, "slug"),
    name: text(row, "name"),
    nameTa: text(row, "name_ta"),
    sortOrder: integer(row, "sort_order"),
    isActive: flag(row, "is_active"),
  };
}

function offerFromRow(row: Row): Offer {
  return {
    id: text(row, "id"),
    title: text(row, "title"),
    titleTa: text(row, "title_ta"),
    description: text(row, "description"),
    kind: row.kind as Offer["kind"],
    percentBps: maybeInteger(row, "percent_bps"),
    flatOffPaise: maybeInteger(row, "flat_off_paise"),
    productIds: parseJson<string[]>(row.product_ids, []),
    startsAt: integer(row, "starts_at"),
    endsAt: integer(row, "ends_at"),
    isActive: flag(row, "is_active"),
    bannerImageUrl: text(row, "banner_image_url"),
    sortOrder: integer(row, "sort_order"),
  };
}

function campaignFromRow(row: Row): CampaignRow {
  return {
    id: text(row, "id"),
    name: text(row, "name"),
    slug: text(row, "slug"),
    status: row.status as CampaignRow["status"],
    publishedAt: maybeInteger(row, "published_at"),
    publishedBy: maybeText(row, "published_by"),
    startsAt: integer(row, "starts_at"),
    endsAt: integer(row, "ends_at"),
    theme: parseJson(row.theme, {}),
    hero: parseJson(row.hero, {}),
    sections: parseJson<unknown[]>(row.sections, []),
    // Older databases (before migration 0011) still load safely as no discount.
    discountPercent: integer(row, "discount_percent"),
    discountProductIds: parseJson<string[]>(row.discount_product_ids, []),
    discountCategoryIds: parseJson<string[]>(row.discount_category_ids, []),
    version: integer(row, "version"),
    updatedAt: integer(row, "updated_at"),
  };
}

function customerFromRow(row: Row): CustomerRow {
  return {
    uid: text(row, "uid"),
    name: text(row, "name"),
    phone: text(row, "phone"),
    role: row.role === "admin" ? "admin" : row.role === "developer" ? "developer" : "regular",
    isActive: flag(row, "is_active"),
    mustChangePassword: flag(row, "must_change_password"),
    createdAt: integer(row, "created_at"),
    updatedAt: integer(row, "updated_at"),
  };
}

function orderFromRow(row: Row): OrderRow {
  return {
    id: text(row, "id"),
    userId: text(row, "user_id"),
    customerName: text(row, "customer_name"),
    customerPhone: text(row, "customer_phone"),
    totalPaise: integer(row, "total_paise"),
    status: row.status as OrderStatus,
    pickupAt: integer(row, "pickup_at"),
    note: text(row, "note"),
    idempotencyKey: text(row, "idempotency_key"),
    createdAt: integer(row, "created_at"),
    updatedAt: integer(row, "updated_at"),
  };
}

export function customerToJson(customer: CustomerRow) {
  return {
    uid: customer.uid,
    name: customer.name,
    phone: customer.phone,
    role: customer.role,
    isActive: customer.isActive,
    mustChangePassword: customer.mustChangePassword,
    createdAt: iso(customer.createdAt),
    updatedAt: iso(customer.updatedAt),
  };
}

export function offerToJson(offer: Offer) {
  return { ...offer, startsAt: iso(offer.startsAt), endsAt: iso(offer.endsAt) };
}

export function campaignToJson(campaign: CampaignRow) {
  return {
    ...campaign,
    publishedAt: iso(campaign.publishedAt),
    startsAt: iso(campaign.startsAt),
    endsAt: iso(campaign.endsAt),
    updatedAt: iso(campaign.updatedAt),
  };
}

export async function getSettings(db: D1Database): Promise<{ settings: ShopSettings; version: number; updatedAt: number }> {
  const row = await db.prepare("SELECT payload, version, updated_at FROM settings WHERE id = 'shop'").first<Row>();
  if (!row) throw new Error("snapshot_not_found");
  return {
    settings: parseJson<ShopSettings>(row.payload, {} as ShopSettings),
    version: Number(row.version ?? 1),
    updatedAt: Number(row.updated_at ?? 0),
  };
}

export async function getCustomer(db: D1Database, uid: string): Promise<CustomerRow | null> {
  const row = await db.prepare("SELECT * FROM customers WHERE uid = ?").bind(uid).first<Row>();
  return row ? customerFromRow(row) : null;
}

export async function listCustomers(db: D1Database): Promise<CustomerRow[]> {
  const result = await db.prepare("SELECT * FROM customers ORDER BY created_at DESC, uid").all<Row>();
  return result.results.map(customerFromRow);
}

export async function listProducts(db: D1Database): Promise<Product[]> {
  const result = await db.prepare("SELECT * FROM products ORDER BY sort_order, id").all<Row>();
  return result.results.map(productFromRow);
}

export async function getProduct(db: D1Database, idOrSlug: string): Promise<Product | null> {
  const row = await db
    .prepare("SELECT * FROM products WHERE id = ? OR slug = ?")
    .bind(idOrSlug, idOrSlug)
    .first<Row>();
  return row ? productFromRow(row) : null;
}

export async function listCategories(db: D1Database): Promise<CategoryRow[]> {
  const result = await db.prepare("SELECT * FROM categories ORDER BY sort_order, id").all<Row>();
  return result.results.map(categoryFromRow);
}

export async function listOffers(db: D1Database): Promise<Offer[]> {
  const result = await db.prepare("SELECT * FROM offers ORDER BY sort_order, id").all<Row>();
  return result.results.map(offerFromRow);
}

export async function listCampaigns(db: D1Database): Promise<CampaignRow[]> {
  const result = await db.prepare("SELECT * FROM campaigns ORDER BY updated_at DESC, id").all<Row>();
  return result.results.map(campaignFromRow);
}

export async function getCampaign(db: D1Database, id: string): Promise<CampaignRow | null> {
  const row = await db.prepare("SELECT * FROM campaigns WHERE id = ?").bind(id).first<Row>();
  return row ? campaignFromRow(row) : null;
}

/** First published campaign whose half-open window [startsAt, endsAt) includes `atMs`. */
export async function findLiveCampaign(db: D1Database, atMs: number): Promise<CampaignRow | null> {
  const row = await db
    .prepare(
      `SELECT * FROM campaigns
       WHERE status = 'published' AND starts_at <= ? AND ends_at > ?
       ORDER BY updated_at DESC, id
       LIMIT 1`,
    )
    .bind(atMs, atMs)
    .first<Row>();
  return row ? campaignFromRow(row) : null;
}

export async function getOrder(db: D1Database, id: string): Promise<OrderRow | null> {
  const row = await db.prepare("SELECT * FROM orders WHERE id = ?").bind(id).first<Row>();
  return row ? orderFromRow(row) : null;
}

export async function listOrders(db: D1Database, uid?: string): Promise<OrderRow[]> {
  const statement = uid
    ? db.prepare("SELECT * FROM orders WHERE user_id = ? ORDER BY created_at DESC, id DESC").bind(uid)
    : db.prepare("SELECT * FROM orders ORDER BY created_at DESC, id DESC LIMIT 500");
  const result = await statement.all<Row>();
  return result.results.map(orderFromRow);
}

function orderItemFromRow(row: Row): OrderItemRow {
  return {
    productId: text(row, "product_id"),
    name: text(row, "name"),
    pricePaise: integer(row, "price_paise"),
    qty: integer(row, "qty"),
    lineTotalPaise: integer(row, "line_total_paise"),
  };
}

function statusEventFromRow(row: Row): StatusEvent {
  return {
    status: row.status as OrderStatus,
    at: integer(row, "at"),
    by: text(row, "actor_uid"),
  };
}

export async function orderItems(db: D1Database, orderId: string): Promise<OrderItemRow[]> {
  const result = await db
    .prepare("SELECT * FROM order_items WHERE order_id = ? ORDER BY id")
    .bind(orderId)
    .all<Row>();
  return result.results.map(orderItemFromRow);
}

export async function statusHistory(db: D1Database, orderId: string): Promise<StatusEvent[]> {
  const result = await db
    .prepare("SELECT status, at, actor_uid FROM status_history WHERE order_id = ? ORDER BY id")
    .bind(orderId)
    .all<Row>();
  return result.results.map(statusEventFromRow);
}

// D1 allows at most 100 bound parameters per statement.
const ORDER_DETAIL_BATCH_SIZE = 90;

function batchPlaceholders(count: number): string {
  return Array.from({ length: count }, () => "?").join(", ");
}

function orderIdChunks(orderIds: string[]): string[][] {
  const unique = [...new Set(orderIds)];
  const chunks: string[][] = [];
  for (let offset = 0; offset < unique.length; offset += ORDER_DETAIL_BATCH_SIZE) {
    chunks.push(unique.slice(offset, offset + ORDER_DETAIL_BATCH_SIZE));
  }
  return chunks;
}

/** Batch-loads order lines keyed by order id, preserving each order's line order. */
export async function orderItemsByOrder(
  db: D1Database,
  orderIds: string[],
): Promise<Map<string, OrderItemRow[]>> {
  const itemsByOrder = new Map<string, OrderItemRow[]>();
  const chunks = orderIdChunks(orderIds);
  if (chunks.length === 0) return itemsByOrder;
  const results = await Promise.all(
    chunks.map((ids) =>
      db
        .prepare(
          `SELECT order_id, product_id, name, price_paise, qty, line_total_paise
           FROM order_items
           WHERE order_id IN (${batchPlaceholders(ids.length)})
           ORDER BY order_id, id`,
        )
        .bind(...ids)
        .all<Row>(),
    ),
  );
  for (const result of results) {
    for (const row of result.results) {
      const orderId = text(row, "order_id");
      const item = orderItemFromRow(row);
      const existing = itemsByOrder.get(orderId);
      if (existing) existing.push(item);
      else itemsByOrder.set(orderId, [item]);
    }
  }
  return itemsByOrder;
}

/** Batch-loads status events keyed by order id, preserving each order's event order. */
export async function statusHistoryByOrder(
  db: D1Database,
  orderIds: string[],
): Promise<Map<string, StatusEvent[]>> {
  const historyByOrder = new Map<string, StatusEvent[]>();
  const chunks = orderIdChunks(orderIds);
  if (chunks.length === 0) return historyByOrder;
  const results = await Promise.all(
    chunks.map((ids) =>
      db
        .prepare(
          `SELECT order_id, status, at, actor_uid
           FROM status_history
           WHERE order_id IN (${batchPlaceholders(ids.length)})
           ORDER BY order_id, id`,
        )
        .bind(...ids)
        .all<Row>(),
    ),
  );
  for (const result of results) {
    for (const row of result.results) {
      const orderId = text(row, "order_id");
      const event = statusEventFromRow(row);
      const existing = historyByOrder.get(orderId);
      if (existing) existing.push(event);
      else historyByOrder.set(orderId, [event]);
    }
  }
  return historyByOrder;
}

function orderJson(order: OrderRow, items: OrderItemRow[], history: StatusEvent[]) {
  return {
    ...order,
    customerName: order.customerName,
    items,
    pickupAt: iso(order.pickupAt),
    statusHistory: history.map((event) => ({ ...event, at: iso(event.at) })),
    createdAt: iso(order.createdAt),
    updatedAt: iso(order.updatedAt),
  };
}

/** Serializes many orders with two batched queries instead of two per order. */
export async function ordersToJson(db: D1Database, orders: OrderRow[]) {
  if (orders.length === 0) return [];
  const orderIds = orders.map((order) => order.id);
  const [itemsByOrder, historyByOrder] = await Promise.all([
    orderItemsByOrder(db, orderIds),
    statusHistoryByOrder(db, orderIds),
  ]);
  return orders.map((order) =>
    orderJson(order, itemsByOrder.get(order.id) ?? [], historyByOrder.get(order.id) ?? []),
  );
}

export async function orderToJson(db: D1Database, order: OrderRow) {
  const [json] = await ordersToJson(db, [order]);
  return json;
}

export async function listAudit(db: D1Database, entity?: string): Promise<Array<Record<string, unknown>>> {
  const statement = entity
    ? db.prepare("SELECT * FROM audit WHERE entity = ? ORDER BY at DESC, id DESC LIMIT 500").bind(entity)
    : db.prepare("SELECT * FROM audit ORDER BY at DESC, id DESC LIMIT 500");
  const result = await statement.all<Row>();
  return result.results.map((row) => ({
    id: text(row, "id"),
    actorUid: text(row, "actor_uid"),
    actorName: text(row, "actor_name"),
    action: text(row, "action"),
    entity: text(row, "entity"),
    entityId: text(row, "entity_id"),
    summary: text(row, "summary"),
    device: text(row, "device"),
    at: iso(integer(row, "at")),
  }));
}

/** Every mutation writes its own audit row, built as a batch statement. */
export function auditStatement(db: D1Database, input: AuditInput, at = nowMs()): D1PreparedStatement {
  return db
    .prepare(
      `INSERT INTO audit (id, actor_uid, actor_name, action, entity, entity_id, summary, device, at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
    .bind(
      newId("aud"),
      input.actorUid,
      input.actorName,
      input.action,
      input.entity,
      input.entityId,
      input.summary,
      input.device ?? "web",
      at,
    );
}

/** Catalog/settings edits bump one shared content version for cache readers. */
export function bumpContentVersion(db: D1Database, at = nowMs()): D1PreparedStatement {
  return db
    .prepare("UPDATE settings SET version = version + 1, updated_at = ? WHERE id = 'shop'")
    .bind(at);
}
