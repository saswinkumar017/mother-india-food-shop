import { findLiveCampaign, listCampaigns, newId, type CampaignRow, type Env } from "./db";
import type { CampaignDiscount } from "./domain";
import { sendFcmPush, type FcmPushPayload, type FcmResult, type NotificationLink } from "./fcm";
import { listPushTargets } from "./notifications";

/**
 * Campaign scheduling and automated customer-visible change pushes.
 *
 * Pricing and transitions share one clock convention: epoch milliseconds, with
 * live windows half-open [startsAt, endsAt). Admin clients convert shop-time
 * (Asia/Kolkata) dates to UTC instants before saving.
 *
 * Every customer-visible change writes an outbox row in the same D1 batch as
 * the campaign update. Push work happens after commit, so a push outage never
 * rolls back or hides a campaign.
 */

export type CampaignTransition =
  | "activated"
  | "started"
  | "edited"
  | "deactivated"
  | "reset"
  | "expired";

export interface CampaignEventInput {
  campaign: CampaignRow;
  revision: number;
  transition: CampaignTransition;
  dedupeKey: string;
  at: number;
}

export type CampaignPushSender = (
  env: Env,
  token: string,
  payload: FcmPushPayload,
  atMs: number,
) => Promise<FcmResult>;

export interface CampaignOutboxSummary {
  processed: number;
  delivered: number;
  skipped: number;
  retried: number;
  failed: number;
}

export interface CampaignTransitionSummary {
  started: number;
  expired: number;
}

const MAX_ATTEMPTS = 6;
const MAX_RETRY_DELAY_MS = 15 * 60_000;
const OUTBOX_CLAIM_LEASE_MS = 2 * 60_000;

export function campaignToDiscount(campaign: CampaignRow): CampaignDiscount {
  return {
    id: campaign.id,
    discountPercent: Number(campaign.discountPercent ?? 0),
    discountProductIds: campaign.discountProductIds ?? [],
    discountCategoryIds: campaign.discountCategoryIds ?? [],
  };
}

export async function liveCampaignAt(
  db: D1Database,
  atMs: number,
): Promise<CampaignRow | null> {
  // Filter the published/active window and ordering in SQL instead of loading
  // every campaign (including drafts and expired history) on each price read.
  return findLiveCampaign(db, atMs);
}

export async function liveCampaignDiscountAt(
  db: D1Database,
  atMs: number,
): Promise<CampaignDiscount | null> {
  const campaign = await liveCampaignAt(db, atMs);
  return campaign ? campaignToDiscount(campaign) : null;
}

function canonical(value: unknown): string {
  if (value === null || typeof value !== "object") return JSON.stringify(value) ?? "null";
  if (Array.isArray(value)) return `[${value.map(canonical).join(",")}]`;
  const record = value as Record<string, unknown>;
  return `{${Object.keys(record)
    .sort()
    .map((key) => `${JSON.stringify(key)}:${canonical(record[key])}`)
    .join(",")}}`;
}

const materialFields: Array<keyof CampaignRow> = [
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
];

/** True only when a customer would see a different campaign or price. */
export function campaignMaterialChanged(before: CampaignRow, after: CampaignRow): boolean {
  return materialFields.some((field) => canonical(before[field]) !== canonical(after[field]));
}

export function campaignEventCopy(
  campaign: CampaignRow,
  transition: CampaignTransition,
): { title: string; body: string; link: NotificationLink } {
  const name = campaign.name.trim() || "A new campaign";
  const percent = Math.min(100, Math.max(0, Math.trunc(Number(campaign.discountPercent) || 0)));
  const discountNote = percent > 0 ? ` with ${percent}% off selected items` : "";
  const link: NotificationLink = { screen: "campaign", campaignId: campaign.id };
  switch (transition) {
    case "activated":
    case "started":
      return {
        title: `${name} is live`,
        body: `${name} is on now${discountNote}. Tap to see the menu and prices.`,
        link,
      };
    case "edited":
      return {
        title: `${name} has new updates`,
        body: "The campaign page was updated. Tap to see the latest offers and prices.",
        link,
      };
    case "deactivated":
      return {
        title: `${name} has ended`,
        body: "The shop is back to its regular menu and prices.",
        link,
      };
    case "reset":
      return {
        title: `${name} was reset`,
        body: "The campaign changes and discounts were removed. Regular menu and prices are back.",
        link,
      };
    case "expired":
      return {
        title: `${name} has ended`,
        body: "The campaign ran through its end date. Regular menu and prices are back.",
        link,
      };
  }
}

export function campaignEventStatement(db: D1Database, input: CampaignEventInput): D1PreparedStatement {
  const copy = campaignEventCopy(input.campaign, input.transition);
  return db
    .prepare(
      `INSERT OR IGNORE INTO campaign_event_outbox
         (id, dedupe_key, campaign_id, campaign_name, revision, transition, title, body,
          link_payload, status, attempts, available_at, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', 0, ?, ?)`,
    )
    .bind(
      newId("cev"),
      input.dedupeKey,
      input.campaign.id,
      input.campaign.name,
      input.revision,
      input.transition,
      copy.title,
      copy.body,
      JSON.stringify(copy.link),
      input.at,
      input.at,
    );
}

export function campaignTransitionMarkStatement(
  db: D1Database,
  campaignId: string,
  transition: "started" | "expired",
  effectiveAt: number,
  at: number,
): D1PreparedStatement {
  return db
    .prepare(
      `INSERT OR IGNORE INTO campaign_transition_marks
         (campaign_id, transition, effective_at, created_at)
       VALUES (?, ?, ?, ?)`,
    )
    .bind(campaignId, transition, effectiveAt, at);
}

export function campaignRetryDelayMs(attempts: number): number {
  return Math.min(MAX_RETRY_DELAY_MS, 30_000 * 2 ** Math.max(0, attempts - 1));
}

interface MarkRow {
  campaign_id: string;
  transition: string;
  effective_at: number;
}

/**
 * Computes the next batch of scheduled transitions: a published campaign that
 * reaches startsAt gets one "started" alert; one that reaches endsAt is moved
 * back to draft (restoring the default shop theme/prices) and gets one
 * "expired" alert if it had been live. No admin app needs to be open.
 */
export async function computeCampaignTransitions(
  db: D1Database,
  atMs: number,
): Promise<{ statements: D1PreparedStatement[]; started: number; expired: number }> {
  const marksResult = await db
    .prepare("SELECT campaign_id, transition, effective_at FROM campaign_transition_marks")
    .all<MarkRow>();
  const marks = new Set(
    marksResult.results.map((row) => `${row.campaign_id}:${row.transition}:${row.effective_at}`),
  );
  const campaigns = await listCampaigns(db);
  const statements: D1PreparedStatement[] = [];
  let started = 0;
  let expired = 0;

  for (const campaign of campaigns) {
    if (campaign.status !== "published") continue;
    const startedKey = `${campaign.id}:started:${campaign.startsAt}`;
    const expiredKey = `${campaign.id}:expired:${campaign.endsAt}`;

    if (!marks.has(startedKey) && atMs >= campaign.startsAt && atMs < campaign.endsAt) {
      marks.add(startedKey);
      statements.push(
        campaignTransitionMarkStatement(db, campaign.id, "started", campaign.startsAt, atMs),
        campaignEventStatement(db, {
          campaign,
          revision: campaign.version,
          transition: "started",
          dedupeKey: `started:${campaign.id}:${campaign.startsAt}`,
          at: atMs,
        }),
      );
      started += 1;
    }

    if (atMs >= campaign.endsAt && !marks.has(expiredKey)) {
      const wasStarted = marks.has(startedKey);
      marks.add(expiredKey);
      const nextVersion = campaign.version + 1;
      statements.push(
        db
          .prepare(
            "UPDATE campaigns SET status = 'draft', published_at = NULL, version = ?, updated_at = ? WHERE id = ? AND status = 'published'",
          )
          .bind(nextVersion, atMs, campaign.id),
        campaignTransitionMarkStatement(db, campaign.id, "expired", campaign.endsAt, atMs),
      );
      if (wasStarted) {
        statements.push(
          campaignEventStatement(db, {
            campaign,
            revision: nextVersion,
            transition: "expired",
            dedupeKey: `expired:${campaign.id}:${campaign.endsAt}`,
            at: atMs,
          }),
        );
        expired += 1;
      }
    }
  }

  return { statements, started, expired };
}

export async function runCampaignTransitions(
  env: Env,
  atMs: number,
): Promise<CampaignTransitionSummary> {
  const { statements, started, expired } = await computeCampaignTransitions(env.DB, atMs);
  if (statements.length > 0) await env.DB.batch(statements);
  return { started, expired };
}

interface OutboxRow {
  id: string;
  dedupe_key: string;
  campaign_id: string;
  campaign_name: string;
  revision: number;
  transition: CampaignTransition;
  title: string;
  body: string;
  link_payload: string | null;
  status: "pending" | "done";
  attempts: number;
  available_at: number;
  last_error: string | null;
  notification_id: string | null;
  created_at: number;
  processed_at: number | null;
}

interface DeliveryTokenRow {
  device_token_id: string;
}

interface AttemptOutcome {
  deviceTokenId: string;
  deviceId: string;
  platform: string;
  status: "delivered" | "failed" | "skipped";
  errorCode: string | null;
  stale: boolean;
}

function parseStoredLink(raw: string | null): NotificationLink | null {
  if (!raw) return null;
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
    dedupe_key: String(row.dedupe_key ?? ""),
    campaign_id: String(row.campaign_id ?? ""),
    campaign_name: String(row.campaign_name ?? ""),
    revision: Number(row.revision ?? 0),
    transition: String(row.transition ?? "edited") as CampaignTransition,
    title: String(row.title ?? ""),
    body: String(row.body ?? ""),
    link_payload: row.link_payload === null || row.link_payload === undefined ? null : String(row.link_payload),
    status: row.status === "done" ? "done" : "pending",
    attempts: Number(row.attempts ?? 0),
    available_at: Number(row.available_at ?? 0),
    last_error: row.last_error === null || row.last_error === undefined ? null : String(row.last_error),
    notification_id:
      row.notification_id === null || row.notification_id === undefined ? null : String(row.notification_id),
    created_at: Number(row.created_at ?? 0),
    processed_at:
      row.processed_at === null || row.processed_at === undefined ? null : Number(row.processed_at),
  };
}

async function processOutboxEvent(
  env: Env,
  event: OutboxRow,
  atMs: number,
  sender: CampaignPushSender,
  maxAttempts: number,
): Promise<{ processed: number; delivered: number; skipped: number; retried: number; failed: number }> {
  const db = env.DB;
  const notificationId = event.notification_id || `cmp-${event.id}`;
  const link = parseStoredLink(event.link_payload);

  // Store the in-app notification once. Retries reuse this row and its id.
  await db
    .prepare(
      `INSERT OR IGNORE INTO notifications
         (id, title, body, kind, audience, target_uid, link_payload, created_by, created_at)
       VALUES (?, ?, ?, 'offer', 'all', NULL, ?, 'campaign-automation', ?)`,
    )
    .bind(notificationId, event.title, event.body, event.link_payload, event.created_at)
    .run();

  const targets = await listPushTargets(db, "all", null);
  const deliveredRows = await db
    .prepare(
      "SELECT device_token_id FROM notification_deliveries WHERE notification_id = ? AND status = 'delivered'",
    )
    .bind(notificationId)
    .all<DeliveryTokenRow>();
  const alreadyDelivered = new Set(deliveredRows.results.map((row) => row.device_token_id));
  const pendingTargets = targets.filter((target) => !alreadyDelivered.has(target.id));

  const payload: FcmPushPayload = {
    notificationId,
    title: event.title,
    body: event.body,
    kind: "offer",
    link,
  };
  const outcomes: AttemptOutcome[] = [];
  for (let offset = 0; offset < pendingTargets.length; offset += 6) {
    const chunk = pendingTargets.slice(offset, offset + 6);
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
        let result: FcmResult;
        try {
          result = await sender(env, target.token, payload, atMs);
        } catch {
          result = { ok: false, errorCode: "push_failed" };
        }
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
          notificationId,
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
        `UPDATE campaign_event_outbox
         SET status = ?, attempts = ?, available_at = ?, last_error = ?,
             notification_id = ?, processed_at = ?
         WHERE id = ? AND status = 'pending'`,
      )
      .bind(
        done ? "done" : "pending",
        nextAttempts,
        done ? event.available_at : atMs + campaignRetryDelayMs(nextAttempts),
        failures > 0 ? "push_failed" : null,
        notificationId,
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
 * Delivers pending campaign events to opted-in devices (active regular
 * customers with registered tokens). Already-delivered devices are skipped on
 * retry and the outbox row is marked done only after all remaining pushes
 * succeed (or the retry limit is reached).
 */
export async function processCampaignOutbox(
  env: Env,
  atMs: number,
  sender: CampaignPushSender = sendFcmPush,
  options: { maxAttempts?: number } = {},
): Promise<CampaignOutboxSummary> {
  const maxAttempts = Math.max(1, options.maxAttempts ?? MAX_ATTEMPTS);
  const rows = await env.DB.prepare(
    "SELECT * FROM campaign_event_outbox WHERE status = 'pending' AND available_at <= ? ORDER BY created_at, id LIMIT 25",
  )
    .bind(atMs)
    .all<Record<string, unknown>>();
  const summary: CampaignOutboxSummary = {
    processed: 0,
    delivered: 0,
    skipped: 0,
    retried: 0,
    failed: 0,
  };

  for (const raw of rows.results) {
    const event = normalizeOutboxRow(raw);
    // Claim the row with a short lease so two overlapping cron/request
    // processors never deliver the same event at once. A crashed processor
    // leaves the row pending and the lease expires into a normal retry.
    const claim = await env.DB.prepare(
      `UPDATE campaign_event_outbox SET available_at = ?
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
      // Never let one bad event stop the queue or fail the cron.
      summary.retried += 1;
      try {
        const nextAttempts = event.attempts + 1;
        const exhausted = nextAttempts >= maxAttempts;
        await env.DB.prepare(
          `UPDATE campaign_event_outbox
           SET status = ?, attempts = ?, available_at = ?, last_error = ?, processed_at = ?
           WHERE id = ? AND status = 'pending'`,
        )
          .bind(
            exhausted ? "done" : "pending",
            nextAttempts,
            atMs + campaignRetryDelayMs(nextAttempts),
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

/** Scheduled job entry point: run campaign transitions, then deliver pushes. */
export async function runCampaignMaintenance(
  env: Env,
  atMs: number,
  sender: CampaignPushSender = sendFcmPush,
): Promise<{ transitions: CampaignTransitionSummary; outbox: CampaignOutboxSummary }> {
  const transitions = await runCampaignTransitions(env, atMs);
  const outbox = await processCampaignOutbox(env, atMs, sender);
  return { transitions, outbox };
}
