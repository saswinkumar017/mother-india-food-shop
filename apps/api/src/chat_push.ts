import { newId, type Env } from "./db";
import { sendFcmPush, type FcmPushPayload, type FcmResult, type NotificationLink } from "./fcm";
import { listAdminPushTargets, listPushTargets } from "./notifications";

/**
 * Chat-message push delivery.
 *
 * A new chat message writes one outbox row keyed by the immutable message id
 * in the same D1 batch as the message row. Push attempts happen after commit
 * (immediately via the request's ExecutionContext and on the scheduled cron as
 * a safety net), so a push outage never blocks or fails sending a chat message.
 *
 * Recipients:
 * - customer -> shop: every active admin account's registered devices, with a
 *   deep link to that customer's admin thread.
 * - admin -> customer: only the conversation customer's active devices, with a
 *   deep link to the customer's chat.
 *
 * Chat pushes are deliberately separate from `notifications`: they are not
 * broadcast history and do not inflate the customer notification center.
 */

const MAX_ATTEMPTS = 6;
const MAX_RETRY_DELAY_MS = 15 * 60_000;
const OUTBOX_CLAIM_LEASE_MS = 2 * 60_000;
const TITLE_NAME_MAX = 60;
const BODY_PREVIEW_MAX = 140;

export type ChatPushSender = (
  env: Env,
  token: string,
  payload: FcmPushPayload,
  atMs: number,
) => Promise<FcmResult>;

export interface ChatOutboxSummary {
  processed: number;
  delivered: number;
  skipped: number;
  retried: number;
  failed: number;
}

export interface ChatPushEventInput {
  id: string;
  messageId: string;
  customerUid: string;
  senderUid: string;
  senderRole: "customer" | "admin";
  messageBody: string;
  title: string;
  body: string;
  link: NotificationLink;
  at: number;
}

function normalizeText(raw: string): string {
  return raw.replace(/\s+/g, " ").trim();
}

function truncatePreview(text: string, maxLength: number): string {
  if (text.length <= maxLength) return text;
  return `${text.slice(0, Math.max(0, maxLength - 1)).trimEnd()}…`;
}

export function chatPushPreview(rawBody: string): string {
  return truncatePreview(normalizeText(rawBody), BODY_PREVIEW_MAX);
}

export function chatPushCopy(
  customerName: string,
  senderRole: "customer" | "admin",
  messageBody: string,
): { title: string; body: string } {
  if (senderRole === "customer") {
    const name = truncatePreview(normalizeText(customerName), TITLE_NAME_MAX);
    return {
      title: name ? `New message from ${name}` : "New customer message",
      body: chatPushPreview(messageBody),
    };
  }
  return {
    title: "New message from Mother India Food Shop",
    body: chatPushPreview(messageBody),
  };
}

export function chatPushLink(senderRole: "customer" | "admin", customerUid: string): NotificationLink {
  return senderRole === "customer" ? { screen: "chat", customerUid } : { screen: "chat" };
}

/**
 * Queue a push for a newly stored message. The conditional insert makes the
 * statement safe to batch beside `INSERT ... ON CONFLICT(id) DO NOTHING`:
 * a conflicting message id with different content can never create a push for
 * someone else's row. `message_id` is unique, so an existing event is kept.
 */
export function chatPushOutboxStatement(db: D1Database, input: ChatPushEventInput): D1PreparedStatement {
  return db
    .prepare(
      `INSERT OR IGNORE INTO chat_push_outbox
         (id, message_id, customer_uid, sender_role, title, body, link_payload,
          status, attempts, available_at, created_at)
       SELECT ?, ?, ?, ?, ?, ?, ?, 'pending', 0, ?, ?
       WHERE EXISTS (
         SELECT 1 FROM chat_messages
         WHERE id = ? AND customer_uid = ? AND sender_uid = ? AND sender_role = ? AND body = ?
       )`,
    )
    .bind(
      input.id,
      input.messageId,
      input.customerUid,
      input.senderRole,
      input.title,
      input.body,
      JSON.stringify(input.link),
      input.at,
      input.at,
      input.messageId,
      input.customerUid,
      input.senderUid,
      input.senderRole,
      input.messageBody,
    );
}

export function chatPushRetryDelayMs(attempts: number): number {
  return Math.min(MAX_RETRY_DELAY_MS, 30_000 * 2 ** Math.max(0, attempts - 1));
}

interface OutboxRow {
  id: string;
  message_id: string;
  customer_uid: string;
  sender_role: "customer" | "admin";
  title: string;
  body: string;
  link_payload: string;
  status: "pending" | "done";
  attempts: number;
  available_at: number;
  last_error: string | null;
  created_at: number;
  processed_at: number | null;
}

interface AttemptOutcome {
  userId: string;
  deviceTokenId: string;
  deviceId: string;
  platform: string;
  status: "delivered" | "failed" | "skipped";
  errorCode: string | null;
  stale: boolean;
}

function parseStoredLink(raw: string): NotificationLink | null {
  try {
    const value = JSON.parse(raw) as Partial<NotificationLink> | null;
    if (!value || typeof value.screen !== "string") return null;
    return value as NotificationLink;
  } catch {
    return null;
  }
}

function normalizeOutboxRow(row: Record<string, unknown>): OutboxRow {
  return {
    id: String(row.id ?? ""),
    message_id: String(row.message_id ?? ""),
    customer_uid: String(row.customer_uid ?? ""),
    sender_role: row.sender_role === "admin" ? "admin" : "customer",
    title: String(row.title ?? ""),
    body: String(row.body ?? ""),
    link_payload: String(row.link_payload ?? ""),
    status: row.status === "done" ? "done" : "pending",
    attempts: Number(row.attempts ?? 0),
    available_at: Number(row.available_at ?? 0),
    last_error: row.last_error === null || row.last_error === undefined ? null : String(row.last_error),
    created_at: Number(row.created_at ?? 0),
    processed_at:
      row.processed_at === null || row.processed_at === undefined ? null : Number(row.processed_at),
  };
}

async function processOutboxEvent(
  env: Env,
  event: OutboxRow,
  atMs: number,
  sender: ChatPushSender,
  maxAttempts: number,
): Promise<ChatOutboxSummary> {
  const db = env.DB;
  const targets =
    event.sender_role === "customer"
      ? await listAdminPushTargets(db)
      : await listPushTargets(db, "customer", event.customer_uid);
  const deliveredRows = await db
    .prepare("SELECT device_token_id FROM chat_push_deliveries WHERE outbox_id = ? AND status = 'delivered'")
    .bind(event.id)
    .all<{ device_token_id: string }>();
  const alreadyDelivered = new Set(deliveredRows.results.map((row) => row.device_token_id));
  const pendingTargets = targets.filter((target) => !alreadyDelivered.has(target.id));

  const payload: FcmPushPayload = {
    notificationId: event.message_id,
    title: event.title,
    body: event.body,
    kind: "chat",
    link: parseStoredLink(event.link_payload),
  };
  const outcomes: AttemptOutcome[] = [];
  for (let offset = 0; offset < pendingTargets.length; offset += 6) {
    const chunk = pendingTargets.slice(offset, offset + 6);
    const results = await Promise.all(
      chunk.map(async (target): Promise<AttemptOutcome> => {
        if (target.status === "stale") {
          return {
            userId: target.userId,
            deviceTokenId: target.id,
            deviceId: target.deviceId,
            platform: target.platform,
            status: "skipped",
            errorCode: "token_stale",
            stale: false,
          };
        }
        let result: FcmResult;
        try {
          result = await sender(env, target.token, payload, atMs);
        } catch {
          result = { ok: false, errorCode: "push_failed" };
        }
        return {
          userId: target.userId,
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

  let delivered = 0;
  let skipped = 0;
  let failures = 0;
  for (const outcome of outcomes) {
    if (outcome.status === "delivered") delivered += 1;
    else if (outcome.status === "skipped") skipped += 1;
    else failures += 1;
  }

  const nextAttempts = event.attempts + 1;
  const exhausted = failures > 0 && nextAttempts >= maxAttempts;
  const done = failures === 0 || exhausted;
  const statements: D1PreparedStatement[] = [];
  for (const outcome of outcomes) {
    statements.push(
      db
        .prepare(
          `INSERT INTO chat_push_deliveries
             (id, outbox_id, user_id, device_token_id, device_id, platform, status, error_code, attempted_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(outbox_id, device_token_id) DO UPDATE SET
             status = excluded.status,
             error_code = excluded.error_code,
             attempted_at = excluded.attempted_at`,
        )
        .bind(
          newId("cdl"),
          event.id,
          outcome.userId,
          outcome.deviceTokenId,
          outcome.deviceId,
          outcome.platform,
          outcome.status,
          outcome.errorCode,
          atMs,
        ),
    );
    if (outcome.stale) {
      statements.push(
        db
          .prepare(
            "UPDATE device_tokens SET status = 'stale', stale_at = ?, last_error = ? WHERE id = ? AND status = 'active'",
          )
          .bind(atMs, outcome.errorCode ?? "token_invalid", outcome.deviceTokenId),
      );
    }
  }
  statements.push(
    db
      .prepare(
        `UPDATE chat_push_outbox
         SET status = ?, attempts = ?, available_at = ?, last_error = ?, processed_at = ?
         WHERE id = ? AND status = 'pending'`,
      )
      .bind(
        done ? "done" : "pending",
        nextAttempts,
        done ? event.available_at : atMs + chatPushRetryDelayMs(nextAttempts),
        failures > 0 ? "push_failed" : null,
        done ? atMs : null,
        event.id,
      ),
  );
  await db.batch(statements);

  return {
    processed: done ? 1 : 0,
    delivered,
    skipped,
    retried: done ? 0 : 1,
    failed: failures,
  };
}

/**
 * Deliver pending chat pushes. Already-delivered devices are skipped on retry
 * and the outbox row is marked done only once every remaining target succeeds
 * (or the retry limit is reached). Callable directly from tests with a fake
 * sender, mirroring the campaign outbox processor.
 */
export async function processChatPushOutbox(
  env: Env,
  atMs: number,
  sender: ChatPushSender = sendFcmPush,
  options: { maxAttempts?: number } = {},
): Promise<ChatOutboxSummary> {
  const maxAttempts = Math.max(1, options.maxAttempts ?? MAX_ATTEMPTS);
  const rows = await env.DB.prepare(
    "SELECT * FROM chat_push_outbox WHERE status = 'pending' AND available_at <= ? ORDER BY created_at, id LIMIT 25",
  )
    .bind(atMs)
    .all<Record<string, unknown>>();
  const summary: ChatOutboxSummary = {
    processed: 0,
    delivered: 0,
    skipped: 0,
    retried: 0,
    failed: 0,
  };

  for (const raw of rows.results) {
    const event = normalizeOutboxRow(raw);
    // Short claim lease so overlapping request/cron drains never send one
    // event twice; a crashed processor's lease expires into a normal retry.
    const claim = await env.DB.prepare(
      `UPDATE chat_push_outbox SET available_at = ?
       WHERE id = ? AND status = 'pending' AND available_at <= ?`,
    )
      .bind(atMs + OUTBOX_CLAIM_LEASE_MS, event.id, atMs)
      .run();
    if (Number(claim.meta?.changes ?? 0) !== 1) continue;
    try {
      const result = await processOutboxEvent(env, event, atMs, sender, maxAttempts);
      summary.processed += result.processed;
      summary.delivered += result.delivered;
      summary.skipped += result.skipped;
      summary.retried += result.retried;
      summary.failed += result.failed;
    } catch {
      summary.retried += 1;
      try {
        const nextAttempts = event.attempts + 1;
        const exhausted = nextAttempts >= maxAttempts;
        await env.DB.prepare(
          `UPDATE chat_push_outbox
           SET status = ?, attempts = ?, available_at = ?, last_error = ?, processed_at = ?
           WHERE id = ? AND status = 'pending'`,
        )
          .bind(
            exhausted ? "done" : "pending",
            nextAttempts,
            atMs + chatPushRetryDelayMs(nextAttempts),
            "processing_error",
            exhausted ? atMs : null,
            event.id,
          )
          .run();
      } catch {
        // The next cron pass will pick the still-pending row up again.
      }
    }
  }
  return summary;
}
