import type {
  Audience,
  LedgerEntry,
  Offer,
  OrderStatus,
  Product,
} from "./domain";

export interface Env {
  DB: D1Database;
  /** Supabase Auth configuration. Missing values deny JWT authentication. */
  SUPABASE_URL?: string;
  SUPABASE_JWKS_URL?: string;
  SUPABASE_ISSUER?: string;
  SUPABASE_AUDIENCE?: string;
  /**
   * Dev-only test identity header. Requires BOTH this flag and DEPLOY_ENV=local.
   * Neither variable is set in wrangler.jsonc, so deployments deny it.
   */
  ALLOW_DEV_AUTH?: string;
  DEPLOY_ENV?: string;
}

export interface ShopSettings {
  name: string;
  phone: string;
  address: string;
  hours: string;
  mapUrl: string;
  appDownloadUrl: string;
  whatsappNumber: string;
  discountRateBps: number;
  creditLimitPaise: number;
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
  role: "regular" | "admin";
  isActive: boolean;
  mustChangePassword: boolean;
  balancePaise: number;
  oldestUnpaidAt: number | null;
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
  ledgerEntryId: string | null;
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

function ledgerFromRow(row: Row): LedgerEntry {
  return {
    id: text(row, "id"),
    userId: text(row, "user_id"),
    type: row.type as LedgerEntry["type"],
    orderId: maybeText(row, "order_id"),
    chargePaise: integer(row, "charge_paise"),
    discountPaise: integer(row, "discount_paise"),
    paidPaise: integer(row, "paid_paise"),
    balanceAfterPaise: integer(row, "balance_after_paise"),
    method: (maybeText(row, "method") as LedgerEntry["method"]) ?? null,
    note: text(row, "note"),
    createdBy: text(row, "created_by"),
    createdByDevice: maybeText(row, "created_by_device"),
    createdAt: integer(row, "created_at"),
    idempotencyKey: maybeText(row, "idempotency_key"),
  };
}

function productFromRow(row: Row): Product {
  return {
    id: text(row, "id"),
    slug: text(row, "slug"),
    name: text(row, "name"),
    nameTa: text(row, "name_ta"),
    description: text(row, "description"),
    descriptionTa: text(row, "description_ta"),
    categoryId: text(row, "category_id"),
    pricePaise: integer(row, "price_paise"),
    regularPricePaise: maybeInteger(row, "regular_price_paise"),
    imageUrl: text(row, "image_url"),
    isAvailable: flag(row, "is_available"),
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
    audience: row.audience as Audience,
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
    version: integer(row, "version"),
    updatedAt: integer(row, "updated_at"),
  };
}

function customerFromRow(row: Row): CustomerRow {
  return {
    uid: text(row, "uid"),
    name: text(row, "name"),
    phone: text(row, "phone"),
    role: row.role === "admin" ? "admin" : "regular",
    isActive: flag(row, "is_active"),
    mustChangePassword: flag(row, "must_change_password"),
    balancePaise: integer(row, "balance_paise"),
    oldestUnpaidAt: maybeInteger(row, "oldest_unpaid_at"),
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
    ledgerEntryId: maybeText(row, "ledger_entry_id"),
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
    balancePaise: customer.balancePaise,
    hasBalance: customer.balancePaise > 0,
    oldestUnpaidAt: iso(customer.oldestUnpaidAt),
    mustChangePassword: customer.mustChangePassword,
    createdAt: iso(customer.createdAt),
    updatedAt: iso(customer.updatedAt),
  };
}

export function offerToJson(offer: Offer) {
  return { ...offer, startsAt: iso(offer.startsAt), endsAt: iso(offer.endsAt) };
}

export function ledgerToJson(entry: LedgerEntry) {
  return { ...entry, createdAt: iso(entry.createdAt) };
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

export async function balanceOf(db: D1Database, uid: string): Promise<number> {
  const row = await db
    .prepare(
      "SELECT COALESCE(SUM(charge_paise - discount_paise - paid_paise), 0) AS balance FROM ledger WHERE user_id = ?",
    )
    .bind(uid)
    .first<Row>();
  return Number(row?.balance ?? 0);
}

export async function ledgerFor(db: D1Database, uid: string): Promise<LedgerEntry[]> {
  const result = await db
    .prepare("SELECT * FROM ledger WHERE user_id = ? ORDER BY created_at, id")
    .bind(uid)
    .all<Row>();
  return result.results.map(ledgerFromRow);
}

export async function listLedger(db: D1Database): Promise<LedgerEntry[]> {
  const result = await db.prepare("SELECT * FROM ledger ORDER BY created_at DESC, id DESC LIMIT 500").all<Row>();
  return result.results.map(ledgerFromRow);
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

export async function orderItems(db: D1Database, orderId: string): Promise<OrderItemRow[]> {
  const result = await db
    .prepare("SELECT * FROM order_items WHERE order_id = ? ORDER BY id")
    .bind(orderId)
    .all<Row>();
  return result.results.map((row) => ({
    productId: text(row, "product_id"),
    name: text(row, "name"),
    pricePaise: integer(row, "price_paise"),
    qty: integer(row, "qty"),
    lineTotalPaise: integer(row, "line_total_paise"),
  }));
}

export async function statusHistory(db: D1Database, orderId: string): Promise<StatusEvent[]> {
  const result = await db
    .prepare("SELECT status, at, actor_uid FROM status_history WHERE order_id = ? ORDER BY id")
    .bind(orderId)
    .all<Row>();
  return result.results.map((row) => ({
    status: row.status as OrderStatus,
    at: integer(row, "at"),
    by: text(row, "actor_uid"),
  }));
}

export async function orderToJson(db: D1Database, order: OrderRow) {
  const items = await orderItems(db, order.id);
  const history = await statusHistory(db, order.id);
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
