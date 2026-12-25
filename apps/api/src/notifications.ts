import { iso, parseJson } from "./db";
import { ApiError } from "./errors";
import type { NotificationLink, NotificationLinkScreen } from "./fcm";

export type NotificationKind = "announcement" | "offer" | "festival";
export type NotificationAudience = "all" | "customer";
export type DeliveryStatus = "delivered" | "failed" | "skipped";

export interface NotificationRow {
  id: string;
  title: string;
  body: string;
  kind: NotificationKind;
  audience: NotificationAudience;
  targetUid: string | null;
  link: NotificationLink | null;
  createdBy: string;
  createdAt: number;
}

export interface NotificationWithRead extends NotificationRow {
  readAt: number | null;
}

export interface DeliveryCounts {
  total: number;
  delivered: number;
  failed: number;
  skipped: number;
}

export interface NotificationDeliveryView {
  deviceId: string;
  platform: string;
  status: DeliveryStatus;
  errorCode: string | null;
}

export interface FeedCursor {
  createdAt: number;
  id: string;
}

export interface PushTarget {
  id: string;
  userId: string;
  deviceId: string;
  token: string;
  platform: string;
  status: "active" | "stale";
}

export function emptyDeliveryCounts(): DeliveryCounts {
  return { total: 0, delivered: 0, failed: 0, skipped: 0 };
}

function parseLink(value: unknown): NotificationLink | null {
  const parsed = parseJson<unknown>(value, null);
  if (!parsed || typeof parsed !== "object") return null;
  const record = parsed as Record<string, unknown>;
  const screens: NotificationLinkScreen[] = [
    "notifications",
    "offers",
    "orders",
    "order",
    "offer",
    "campaign",
    "chat",
  ];
  if (typeof record.screen !== "string" || !screens.includes(record.screen as NotificationLinkScreen)) return null;
  const link: NotificationLink = { screen: record.screen as NotificationLinkScreen };
  if (typeof record.orderId === "string" && record.orderId) link.orderId = record.orderId;
  if (typeof record.offerId === "string" && record.offerId) link.offerId = record.offerId;
  if (typeof record.campaignId === "string" && record.campaignId) link.campaignId = record.campaignId;
  if (typeof record.customerUid === "string" && record.customerUid) link.customerUid = record.customerUid;
  return link;
}

export function notificationFromRow(row: Record<string, unknown>): NotificationRow {
  const audience: NotificationAudience = row.audience === "customer" ? "customer" : "all";
  const kind: NotificationKind =
    row.kind === "offer" || row.kind === "festival" ? row.kind : "announcement";
  return {
    id: String(row.id ?? ""),
    title: String(row.title ?? ""),
    body: String(row.body ?? ""),
    kind,
    audience,
    targetUid: row.target_uid === null || row.target_uid === undefined ? null : String(row.target_uid),
    link: parseLink(row.link_payload),
    createdBy: String(row.created_by ?? ""),
    createdAt: Number(row.created_at ?? 0),
  };
}

export function customerNotificationJson(row: NotificationWithRead) {
  return {
    id: row.id,
    title: row.title,
    body: row.body,
    kind: row.kind,
    link: row.link,
    createdAt: iso(row.createdAt),
    read: row.readAt !== null,
    readAt: iso(row.readAt),
  };
}

export function adminNotificationJson(row: NotificationRow, counts: DeliveryCounts) {
  return {
    id: row.id,
    title: row.title,
    body: row.body,
    kind: row.kind,
    audience: row.audience,
    targetUserId: row.targetUid,
    link: row.link,
    createdBy: row.createdBy,
    createdAt: iso(row.createdAt),
    deliveryTotal: counts.total,
    deliveredCount: counts.delivered,
    failedCount: counts.failed,
    skippedCount: counts.skipped,
  };
}

export function encodeFeedCursor(cursor: FeedCursor): string {
  const json = JSON.stringify({ t: cursor.createdAt, i: cursor.id });
  const bytes = new TextEncoder().encode(json);
  let binary = "";
  for (let i = 0; i < bytes.length; i += 1) binary += String.fromCharCode(bytes[i]!);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function decodeFeedCursor(raw: string): FeedCursor {
  try {
    if (!/^[A-Za-z0-9_-]{1,512}$/.test(raw)) throw new Error("bad_cursor");
    const normalized = raw.replace(/-/g, "+").replace(/_/g, "/");
    const padded = normalized + "=".repeat((4 - (normalized.length % 4)) % 4);
    const binary = atob(padded);
    const bytes = Uint8Array.from(binary, (char) => char.charCodeAt(0));
    const parsed = JSON.parse(new TextDecoder().decode(bytes)) as { t?: unknown; i?: unknown };
    if (
      typeof parsed.t !== "number" ||
      !Number.isInteger(parsed.t) ||
      parsed.t < 0 ||
      typeof parsed.i !== "string" ||
      !/^[A-Za-z0-9._:-]{1,200}$/.test(parsed.i)
    ) {
      throw new Error("bad_cursor");
    }
    return { createdAt: parsed.t, id: parsed.i };
  } catch {
    throw new ApiError(400, "validation_error", "Invalid cursor");
  }
}

export async function listCustomerNotifications(
  db: D1Database,
  uid: string,
  limit: number,
  cursor: FeedCursor | null,
): Promise<{ notifications: ReturnType<typeof customerNotificationJson>[]; nextCursor: string | null }> {
  const baseSelect = `
    SELECT n.*, r.read_at AS read_at
    FROM notifications n
    LEFT JOIN notification_reads r ON r.notification_id = n.id AND r.user_id = ?`;
  const order = " ORDER BY n.created_at DESC, n.id DESC LIMIT ?";
  const statement = cursor
    ? db
        .prepare(
          `${baseSelect}
           WHERE (n.audience = 'all' OR n.target_uid = ?)
             AND (n.created_at < ? OR (n.created_at = ? AND n.id < ?))
           ${order}`,
        )
        .bind(uid, uid, cursor.createdAt, cursor.createdAt, cursor.id, limit + 1)
    : db
        .prepare(`${baseSelect} WHERE (n.audience = 'all' OR n.target_uid = ?) ${order}`)
        .bind(uid, uid, limit + 1);

  const result = await statement.all<Record<string, unknown>>();
  const hasMore = result.results.length > limit;
  const pageRows = hasMore ? result.results.slice(0, limit) : result.results;
  const rows: NotificationWithRead[] = pageRows.map((row) => ({
    ...notificationFromRow(row),
    readAt: row.read_at === null || row.read_at === undefined ? null : Number(row.read_at),
  }));
  const last = rows[rows.length - 1];
  return {
    notifications: rows.map(customerNotificationJson),
    nextCursor: hasMore && last ? encodeFeedCursor({ createdAt: last.createdAt, id: last.id }) : null,
  };
}

export async function countUnread(db: D1Database, uid: string): Promise<number> {
  const row = await db
    .prepare(
      `SELECT COUNT(*) AS n
       FROM notifications n
       WHERE (n.audience = 'all' OR n.target_uid = ?)
         AND NOT EXISTS (
           SELECT 1 FROM notification_reads r
           WHERE r.notification_id = n.id AND r.user_id = ?
         )`,
    )
    .bind(uid, uid)
    .first<{ n: number }>();
  return Number(row?.n ?? 0);
}

export async function getNotification(db: D1Database, id: string): Promise<NotificationRow | null> {
  const row = await db.prepare("SELECT * FROM notifications WHERE id = ?").bind(id).first<Record<string, unknown>>();
  return row ? notificationFromRow(row) : null;
}

export async function getNotificationCounts(db: D1Database, id: string): Promise<DeliveryCounts> {
  const row = await db
    .prepare(
      `SELECT
         COUNT(*) AS total,
         COALESCE(SUM(CASE WHEN status = 'delivered' THEN 1 ELSE 0 END), 0) AS delivered,
         COALESCE(SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END), 0) AS failed,
         COALESCE(SUM(CASE WHEN status = 'skipped' THEN 1 ELSE 0 END), 0) AS skipped
       FROM notification_deliveries
       WHERE notification_id = ?`,
    )
    .bind(id)
    .first<Record<string, unknown>>();
  return {
    total: Number(row?.total ?? 0),
    delivered: Number(row?.delivered ?? 0),
    failed: Number(row?.failed ?? 0),
    skipped: Number(row?.skipped ?? 0),
  };
}

export async function listNotificationDeliveries(
  db: D1Database,
  notificationId: string,
): Promise<NotificationDeliveryView[]> {
  const result = await db
    .prepare(
      `SELECT device_id, platform, status, error_code
       FROM notification_deliveries
       WHERE notification_id = ?
       ORDER BY device_id, id`,
    )
    .bind(notificationId)
    .all<Record<string, unknown>>();
  return result.results.map((row) => ({
    deviceId: String(row.device_id ?? ""),
    platform: String(row.platform ?? ""),
    status: row.status as DeliveryStatus,
    errorCode: row.error_code === null || row.error_code === undefined ? null : String(row.error_code),
  }));
}

export async function listAdminNotifications(
  db: D1Database,
  limit = 100,
): Promise<ReturnType<typeof adminNotificationJson>[]> {
  const result = await db
    .prepare(
      `SELECT n.*,
         (SELECT COUNT(*) FROM notification_deliveries d WHERE d.notification_id = n.id) AS delivery_total,
         (SELECT COUNT(*) FROM notification_deliveries d WHERE d.notification_id = n.id AND d.status = 'delivered') AS delivered_count,
         (SELECT COUNT(*) FROM notification_deliveries d WHERE d.notification_id = n.id AND d.status = 'failed') AS failed_count,
         (SELECT COUNT(*) FROM notification_deliveries d WHERE d.notification_id = n.id AND d.status = 'skipped') AS skipped_count
       FROM notifications n
       ORDER BY n.created_at DESC, n.id DESC
       LIMIT ?`,
    )
    .bind(limit)
    .all<Record<string, unknown>>();
  return result.results.map((row) =>
    adminNotificationJson(notificationFromRow(row), {
      total: Number(row.delivery_total ?? 0),
      delivered: Number(row.delivered_count ?? 0),
      failed: Number(row.failed_count ?? 0),
      skipped: Number(row.skipped_count ?? 0),
    }),
  );
}

function pushTargetFromRow(row: Record<string, unknown>): PushTarget {
  return {
    id: String(row.id ?? ""),
    userId: String(row.user_id ?? ""),
    deviceId: String(row.device_id ?? ""),
    token: String(row.token ?? ""),
    platform: String(row.platform ?? ""),
    status: row.status === "stale" ? "stale" : "active",
  };
}

const PUSH_TARGET_SELECT = `
  SELECT dt.id, dt.user_id, dt.device_id, dt.token, dt.platform, dt.status
  FROM device_tokens dt
  JOIN customers c ON c.uid = dt.user_id`;

/**
 * Push targets for a notification. Stale tokens are included so the send records
 * a skipped outcome instead of retrying FCM forever; only active customers are
 * eligible. Tokens are returned to the caller for FCM only and never serialized.
 */
export async function listPushTargets(
  db: D1Database,
  audience: NotificationAudience,
  targetUid: string | null,
): Promise<PushTarget[]> {
  const statement =
    audience === "all"
      ? db
          .prepare(`${PUSH_TARGET_SELECT} WHERE c.is_active = 1 AND c.role = 'regular' ORDER BY dt.device_id, dt.id`)
      : db
          .prepare(`${PUSH_TARGET_SELECT} WHERE dt.user_id = ? AND c.is_active = 1 ORDER BY dt.device_id, dt.id`)
          .bind(targetUid ?? "");
  const result = await statement.all<Record<string, unknown>>();
  return result.results.map(pushTargetFromRow);
}

/** Active admin devices that should receive a customer-to-shop chat push. */
export async function listAdminPushTargets(db: D1Database): Promise<PushTarget[]> {
  const result = await db
    .prepare(`${PUSH_TARGET_SELECT} WHERE c.is_active = 1 AND c.role IN ('admin', 'developer') ORDER BY dt.device_id, dt.id`)
    .all<Record<string, unknown>>();
  return result.results.map(pushTargetFromRow);
}
