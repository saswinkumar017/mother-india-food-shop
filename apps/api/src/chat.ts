import { chatPushCopy, chatPushLink, chatPushOutboxStatement } from "./chat_push";
import { getCustomer, iso, newId, type CustomerRow } from "./db";
import { ApiError } from "./errors";
import { decodeFeedCursor, encodeFeedCursor, type FeedCursor } from "./notifications";

export type ChatRole = "customer" | "admin";

export interface ChatMessageRow {
  id: string;
  customerUid: string;
  senderUid: string;
  senderRole: ChatRole;
  body: string;
  createdAt: number;
  customerReadAt: number | null;
  adminReadAt: number | null;
  customerAckAt: number | null;
  adminAckAt: number | null;
}

export interface ChatConversationView {
  id: string;
  customerUid: string;
  customerName?: string;
  customerPhone?: string;
  customerRole?: string;
  customerActive?: boolean;
  nickname?: string;
  unreadCount: number;
  lastMessage: string;
  lastMessageAt: string | null;
  createdAt: string;
  updatedAt: string;
}

export interface ChatThreadPage {
  conversation: ChatConversationView;
  messages: ReturnType<typeof chatMessageJson>[];
  nextCursor: string | null;
  syncCursor: string | null;
  hasMore: boolean;
}

type Row = Record<string, unknown>;

/** Temporary relay retention after both devices acknowledged a message. */
export const CHAT_RETENTION_MS = 30 * 24 * 60 * 60 * 1000;
export const CHAT_MAX_BODY = 4000;
export const CHAT_MAX_NICKNAME = 40;
export const CHAT_PAGE_LIMIT = 50;

function num(value: unknown): number | null {
  if (value === null || value === undefined) return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

export function chatMessageFromRow(row: Row): ChatMessageRow {
  return {
    id: String(row.id ?? ""),
    customerUid: String(row.customer_uid ?? ""),
    senderUid: String(row.sender_uid ?? ""),
    senderRole: row.sender_role === "admin" ? "admin" : "customer",
    body: String(row.body ?? ""),
    createdAt: Number(row.created_at ?? 0),
    customerReadAt: num(row.customer_read_at),
    adminReadAt: num(row.admin_read_at),
    customerAckAt: num(row.customer_ack_at),
    adminAckAt: num(row.admin_ack_at),
  };
}

/**
 * `readAt` is viewer-relative so a client can render one consistent state:
 * for my own message it is the other side's read time; for an incoming
 * message it is when this viewer read it.
 */
export function chatMessageJson(message: ChatMessageRow, viewerRole: ChatRole) {
  const own = message.senderRole === viewerRole;
  const readAt = own
    ? viewerRole === "admin"
      ? message.customerReadAt
      : message.adminReadAt
    : viewerRole === "admin"
      ? message.adminReadAt
      : message.customerReadAt;
  return {
    id: message.id,
    conversationId: message.customerUid,
    senderUid: message.senderUid,
    senderRole: message.senderRole,
    body: message.body,
    createdAt: iso(message.createdAt),
    readAt: iso(readAt),
  };
}

export function conversationCursor(message: ChatMessageRow): FeedCursor {
  return { createdAt: message.createdAt, id: message.id };
}

export function encodeChatCursor(message: ChatMessageRow): string {
  return encodeFeedCursor(conversationCursor(message));
}

/** Prune only messages both sides acknowledged and retained long enough. */
export async function pruneChatMessages(db: D1Database, at: number): Promise<void> {
  const cutoff = at - CHAT_RETENTION_MS;
  await db
    .prepare(
      `DELETE FROM chat_messages
       WHERE customer_ack_at IS NOT NULL
         AND admin_ack_at IS NOT NULL
         AND MAX(customer_ack_at, admin_ack_at) < ?`,
    )
    .bind(cutoff)
    .run();
}

export async function ensureConversation(db: D1Database, customerUid: string, at: number): Promise<void> {
  await db
    .prepare(
      `INSERT INTO chat_conversations (customer_uid, created_at, updated_at, last_message_at, last_message_preview)
       VALUES (?, ?, ?, NULL, '')
       ON CONFLICT(customer_uid) DO NOTHING`,
    )
    .bind(customerUid, at, at)
    .run();
}

/** Admin-only nickname stored alongside the customer's conversation. */
export async function setConversationNickname(
  db: D1Database,
  customerUid: string,
  nickname: string,
  at: number,
): Promise<void> {
  await ensureConversation(db, customerUid, at);
  await db
    .prepare("UPDATE chat_conversations SET admin_nickname = ? WHERE customer_uid = ?")
    .bind(nickname, customerUid)
    .run();
}

function conversationFromRow(row: Row, role: ChatRole): ChatConversationView {
  const lastMessageAt = num(row.last_message_at);
  const view: ChatConversationView = {
    id: String(row.customer_uid ?? ""),
    customerUid: String(row.customer_uid ?? ""),
    unreadCount: Number(row.unread_count ?? 0),
    lastMessage: String(row.last_message_preview ?? ""),
    lastMessageAt: iso(lastMessageAt),
    createdAt: iso(Number(row.created_at ?? 0)) ?? new Date(0).toISOString(),
    updatedAt: iso(Number(row.updated_at ?? 0)) ?? new Date(0).toISOString(),
  };
  if (role === "admin") {
    view.customerName = String(row.customer_name ?? "");
    view.customerPhone = String(row.customer_phone ?? "");
    view.customerRole = String(row.customer_role ?? "regular");
    view.customerActive = Number(row.customer_active ?? 0) === 1;
    view.nickname = String(row.admin_nickname ?? "").trim();
  }
  return view;
}

export async function getConversationView(
  db: D1Database,
  customerUid: string,
  role: ChatRole,
): Promise<ChatConversationView | null> {
  const unreadColumn = role === "admin" ? "admin_read_at" : "customer_read_at";
  const unreadSender = role === "admin" ? "customer" : "admin";
  const row = await db
    .prepare(
      `SELECT conv.*, c.name AS customer_name, c.phone AS customer_phone,
              c.role AS customer_role, c.is_active AS customer_active,
              (SELECT COUNT(*) FROM chat_messages m
                WHERE m.customer_uid = conv.customer_uid
                  AND m.sender_role = ?
                  AND m.${unreadColumn} IS NULL) AS unread_count
       FROM chat_conversations conv
       JOIN customers c ON c.uid = conv.customer_uid
       WHERE conv.customer_uid = ?`,
    )
    .bind(unreadSender, customerUid)
    .first<Row>();
  return row ? conversationFromRow(row, role) : null;
}

export async function listConversationsForAdmin(db: D1Database): Promise<ChatConversationView[]> {
  const result = await db
    .prepare(
      `SELECT conv.*, c.name AS customer_name, c.phone AS customer_phone,
              c.role AS customer_role, c.is_active AS customer_active,
              (SELECT COUNT(*) FROM chat_messages m
                WHERE m.customer_uid = conv.customer_uid
                  AND m.sender_role = 'customer'
                  AND m.admin_read_at IS NULL) AS unread_count
       FROM chat_conversations conv
       JOIN customers c ON c.uid = conv.customer_uid
       ORDER BY COALESCE(conv.last_message_at, conv.updated_at) DESC, conv.customer_uid
       LIMIT 200`,
    )
    .all<Row>();
  return result.results.map((row) => conversationFromRow(row, "admin"));
}

function parseQueryCursor(raw: string | undefined, label: string): FeedCursor | null {
  if (raw === undefined) return null;
  try {
    return decodeFeedCursor(raw);
  } catch {
    throw new ApiError(400, "validation_error", `Invalid ${label} cursor`);
  }
}

export function parseChatLimit(raw: string | undefined): number {
  if (raw === undefined) return CHAT_PAGE_LIMIT;
  if (!/^\d{1,3}$/.test(raw)) throw new ApiError(400, "validation_error", "limit must be a number");
  const limit = Number(raw);
  if (limit < 1 || limit > 100) throw new ApiError(400, "validation_error", "limit must be between 1 and 100");
  return limit;
}

export interface ThreadQuery {
  after?: string;
  before?: string;
  limit?: string;
}

/**
 * One conversation's messages. `after` is the incremental sync direction
 * (oldest-to-newest, since the caller's cursor); a missing cursor returns the
 * latest page in ascending order, and `before` pages further back locally.
 */
export async function readThreadPage(
  db: D1Database,
  customerUid: string,
  viewerRole: ChatRole,
  query: ThreadQuery,
): Promise<{ messages: ChatMessageRow[]; nextCursor: string | null; syncCursor: string | null; hasMore: boolean }> {
  if (query.after !== undefined && query.before !== undefined) {
    throw new ApiError(400, "validation_error", "Use either after or before, not both");
  }
  const limit = parseChatLimit(query.limit);
  const after = parseQueryCursor(query.after, "after");
  const before = parseQueryCursor(query.before, "before");

  if (after) {
    const result = await db
      .prepare(
        `SELECT * FROM chat_messages
         WHERE customer_uid = ?
           AND (created_at > ? OR (created_at = ? AND id > ?))
         ORDER BY created_at ASC, id ASC
         LIMIT ?`,
      )
      .bind(customerUid, after.createdAt, after.createdAt, after.id, limit + 1)
      .all<Row>();
    const hasMore = result.results.length > limit;
    const rows = (hasMore ? result.results.slice(0, limit) : result.results).map(chatMessageFromRow);
    const last = rows[rows.length - 1];
    return {
      messages: rows,
      nextCursor: null,
      syncCursor: last ? encodeChatCursor(last) : encodeFeedCursor(after),
      hasMore,
    };
  }

  const statement = before
    ? db
        .prepare(
          `SELECT * FROM chat_messages
           WHERE customer_uid = ?
             AND (created_at < ? OR (created_at = ? AND id < ?))
           ORDER BY created_at DESC, id DESC
           LIMIT ?`,
        )
        .bind(customerUid, before.createdAt, before.createdAt, before.id, limit + 1)
    : db
        .prepare(
          `SELECT * FROM chat_messages
           WHERE customer_uid = ?
           ORDER BY created_at DESC, id DESC
           LIMIT ?`,
        )
        .bind(customerUid, limit + 1);
  const result = await statement.all<Row>();
  const hasMore = result.results.length > limit;
  const rows = (hasMore ? result.results.slice(0, limit) : result.results).map(chatMessageFromRow).reverse();
  const oldest = rows[0];
  const newest = rows[rows.length - 1];
  return {
    messages: rows,
    nextCursor: hasMore && oldest ? encodeChatCursor(oldest) : null,
    syncCursor: newest ? encodeChatCursor(newest) : null,
    hasMore: false,
  };
}

function cleanBody(raw: string): string {
  const body = raw.trim();
  if (body.length === 0) throw new ApiError(400, "validation_error", "Message cannot be empty");
  if (body.length > CHAT_MAX_BODY) {
    throw new ApiError(400, "validation_error", `Message must be ${CHAT_MAX_BODY} characters or fewer`);
  }
  return body;
}

/**
 * Store a client-identified message idempotently. The id is generated on the
 * sender device before the first attempt, so retries and lost responses reuse
 * the same row instead of duplicating the message. The sender's ack is set at
 * insert because the sender only posts after saving locally.
 */
export async function insertChatMessage(
  db: D1Database,
  input: {
    id: string;
    customerUid: string;
    senderUid: string;
    senderRole: ChatRole;
    body: string;
    at: number;
    /** Customer display name for the admin push copy; loaded when omitted. */
    customerName?: string;
  },
): Promise<{ message: ChatMessageRow; replayed: boolean }> {
  const body = cleanBody(input.body);
  await ensureConversation(db, input.customerUid, input.at);

  const existing = await db.prepare("SELECT * FROM chat_messages WHERE id = ?").bind(input.id).first<Row>();
  if (existing) {
    const row = chatMessageFromRow(existing);
    if (row.customerUid !== input.customerUid || row.senderUid !== input.senderUid || row.body !== body) {
      throw new ApiError(409, "chat_message_conflict", "Message id is already used by another message");
    }
    return { message: row, replayed: true };
  }

  // Keep per-thread timestamps strictly increasing so two messages written in
  // the same millisecond still have a deterministic send order and cursor.
  const latest = await db
    .prepare("SELECT MAX(created_at) AS t FROM chat_messages WHERE customer_uid = ?")
    .bind(input.customerUid)
    .first<{ t: number | null }>();
  const at = Math.max(input.at, Number(latest?.t ?? 0) + 1);
  const customerAck = input.senderRole === "customer" ? at : null;
  const customerName =
    input.customerName ?? (await getCustomer(db, input.customerUid))?.name ?? "";
  const pushCopy = chatPushCopy(customerName, input.senderRole, body);
  const pushLink = chatPushLink(input.senderRole, input.customerUid);
  const adminAck = input.senderRole === "admin" ? at : null;
  const results = await db.batch([
    db
      .prepare(
        `INSERT INTO chat_messages
           (id, customer_uid, sender_uid, sender_role, body, created_at,
            customer_read_at, admin_read_at, customer_ack_at, admin_ack_at)
         VALUES (?, ?, ?, ?, ?, ?, NULL, NULL, ?, ?)
         ON CONFLICT(id) DO NOTHING`,
      )
      .bind(input.id, input.customerUid, input.senderUid, input.senderRole, body, at, customerAck, adminAck),
    chatPushOutboxStatement(db, {
      id: newId("cpw"),
      messageId: input.id,
      customerUid: input.customerUid,
      senderUid: input.senderUid,
      senderRole: input.senderRole,
      messageBody: body,
      title: pushCopy.title,
      body: pushCopy.body,
      link: pushLink,
      at,
    }),
  ]);

  if (Number(results[0]?.meta?.changes ?? 0) === 0) {
    const raced = await db.prepare("SELECT * FROM chat_messages WHERE id = ?").bind(input.id).first<Row>();
    if (!raced) throw new ApiError(500, "internal_error", "Message could not be stored");
    const row = chatMessageFromRow(raced);
    if (row.customerUid !== input.customerUid || row.senderUid !== input.senderUid || row.body !== body) {
      throw new ApiError(409, "chat_message_conflict", "Message id is already used by another message");
    }
    return { message: row, replayed: true };
  }

  await db
    .prepare(
      `UPDATE chat_conversations
       SET updated_at = ?, last_message_at = ?, last_message_preview = ?
       WHERE customer_uid = ?`,
    )
    .bind(at, at, body.slice(0, 200), input.customerUid)
    .run();

  const stored = await db.prepare("SELECT * FROM chat_messages WHERE id = ?").bind(input.id).first<Row>();
  if (!stored) throw new ApiError(500, "internal_error", "Message could not be read back");
  return { message: chatMessageFromRow(stored), replayed: false };
}

export async function markThreadRead(
  db: D1Database,
  customerUid: string,
  viewerRole: ChatRole,
  at: number,
): Promise<number> {
  const statement =
    viewerRole === "admin"
      ? db
          .prepare(
            `UPDATE chat_messages
             SET admin_read_at = ?, admin_ack_at = COALESCE(admin_ack_at, ?)
             WHERE customer_uid = ? AND sender_role = 'customer' AND admin_read_at IS NULL`,
          )
          .bind(at, at, customerUid)
      : db
          .prepare(
            `UPDATE chat_messages
             SET customer_read_at = ?, customer_ack_at = COALESCE(customer_ack_at, ?)
             WHERE customer_uid = ? AND sender_role = 'admin' AND customer_read_at IS NULL`,
          )
          .bind(at, at, customerUid);
  const result = await statement.run();
  return Number(result.meta?.changes ?? 0);
}

export async function acknowledgeMessages(
  db: D1Database,
  customerUid: string,
  viewerRole: ChatRole,
  ids: string[],
  at: number,
): Promise<number> {
  if (ids.length === 0) return 0;
  const placeholders = ids.map(() => "?").join(", ");
  const statement =
    viewerRole === "admin"
      ? db
          .prepare(
            `UPDATE chat_messages SET admin_ack_at = COALESCE(admin_ack_at, ?)
             WHERE customer_uid = ? AND id IN (${placeholders}) AND admin_ack_at IS NULL`,
          )
          .bind(at, customerUid, ...ids)
      : db
          .prepare(
            `UPDATE chat_messages SET customer_ack_at = COALESCE(customer_ack_at, ?)
             WHERE customer_uid = ? AND id IN (${placeholders}) AND customer_ack_at IS NULL`,
          )
          .bind(at, customerUid, ...ids);
  const result = await statement.run();
  return Number(result.meta?.changes ?? 0);
}

export async function requireChatCustomer(db: D1Database, uid: string): Promise<CustomerRow> {
  const customer = await getCustomer(db, uid);
  if (!customer) throw new ApiError(404, "customer_not_found", "Customer not found");
  return customer;
}
