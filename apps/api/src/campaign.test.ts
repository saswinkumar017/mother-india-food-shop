import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";
import {
  campaignEventStatement,
  liveCampaignAt,
  liveCampaignDiscountAt,
  processCampaignOutbox,
  runCampaignMaintenance,
} from "./campaigns";
import { getCampaign } from "./db";
import { buildFcmMessage, type FcmPushPayload } from "./fcm";
import type { CampaignPushSender } from "./campaigns";

const BASE = "https://api.local";
type Json = Record<string, any>;

interface RequestOptions {
  method?: string;
  body?: unknown;
  uid?: string;
  key?: string;
}

async function request(path: string, options: RequestOptions = {}): Promise<{ status: number; body: Json }> {
  const headers: Record<string, string> = {};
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
    env as unknown as Env,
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
  const row = await env.DB.prepare(sql).bind(...params).first<{ n: number }>();
  return Number(row?.n ?? 0);
}

function registerDevice(uid: string, deviceId: string, token: string, platform = "android") {
  return request("/api/v1/devices", {
    method: "POST",
    uid,
    body: { deviceId, token, platform },
  });
}

const THEME = { primary: "#0B3D2E", accent: "#D4AF37", surface: "#14503C", onSurface: "#FBF3E3" };

function campaignBody(overrides: Json = {}): Json {
  const now = Date.now();
  return {
    name: "Pongal counter",
    slug: `pongal-${now}-${Math.random().toString(36).slice(2, 8)}`,
    status: "draft",
    startsAt: new Date(now - 60_000).toISOString(),
    endsAt: new Date(now + 3_600_000).toISOString(),
    theme: THEME,
    hero: {
      title: "Pongal at the counter",
      subtitle: "Fresh sweets and savouries",
      imageUrl: "/images/hero-festive-sweets.jpg",
      ctaLabel: "See the menu",
      ctaHref: "/menu",
    },
    sections: [],
    discountPercent: 0,
    discountProductIds: [],
    discountCategoryIds: [],
    ...overrides,
  };
}

function createCampaign(key: string, body: Json, uid = "dev-admin") {
  return request("/api/v1/admin/campaigns", { method: "POST", uid, key, body });
}

function patchCampaign(id: string, key: string, body: Json) {
  return request(`/api/v1/admin/campaigns/${id}`, { method: "PATCH", uid: "dev-admin", key, body });
}

function campaignAction(id: string, action: "publish" | "unpublish" | "reset", key: string) {
  return request(`/api/v1/admin/campaigns/${id}/${action}`, { method: "POST", uid: "dev-admin", key });
}

async function priceOf(productId: string): Promise<{ pricePaise: number; offerId: string | null; campaignId: string | null }> {
  const response = await request("/api/v1/prices");
  return response.body.prices[productId];
}

interface SentPush {
  token: string;
  payload: FcmPushPayload;
  atMs: number;
}

function fakeSender(result: (token: string, payload: FcmPushPayload) => { ok: boolean; errorCode?: string; stale?: boolean } = () => ({ ok: true })): {
  sent: SentPush[];
  sender: CampaignPushSender;
} {
  const sent: SentPush[] = [];
  const sender: CampaignPushSender = async (_env, token, payload, atMs) => {
    sent.push({ token, payload, atMs });
    return result(token, payload);
  };
  return { sent, sender };
}

async function outboxRows(): Promise<Json[]> {
  const result = await env.DB.prepare("SELECT * FROM campaign_event_outbox ORDER BY created_at, id").all<Json>();
  return result.results;
}

describe("campaign pricing", () => {
  it("applies a live campaign percentage discount to scoped products, categories or the whole menu", async () => {
    // coconut-bun-300 (6500 paise) is not covered by any seed offer; home-murukku (12000) likewise.
    expect(await priceOf("coconut-bun-300")).toEqual({ pricePaise: 6500, offerId: null, campaignId: null });

    const scoped = await createCampaign(
      "c-price-1",
      campaignBody({
        status: "published",
        name: "Bakery week",
        discountPercent: 10,
        discountProductIds: ["coconut-bun-300"],
      }),
    );
    expect(scoped.status, JSON.stringify(scoped.body)).toBe(201);
    const scopedId = scoped.body.item.id as string;
    expect(await priceOf("coconut-bun-300")).toEqual({ pricePaise: 5850, offerId: null, campaignId: scopedId });
    expect(await priceOf("home-murukku")).toEqual({ pricePaise: 12000, offerId: null, campaignId: null });

    // Replacing the live campaign with a category-scoped one switches prices in one publish action.
    const byCategory = await createCampaign(
      "c-price-2",
      campaignBody({
        status: "published",
        name: "Bakery category days",
        discountPercent: 5,
        discountCategoryIds: ["cat-bakery"],
      }),
    );
    expect(byCategory.status, JSON.stringify(byCategory.body)).toBe(201);
    const categoryId = byCategory.body.item.id as string;
    expect((await priceOf("coconut-bun-300"))).toEqual({ pricePaise: 6175, offerId: null, campaignId: categoryId });
    // Savouries were covered by the old whole-menu campaign; they are now back to base price.
    expect((await priceOf("home-murukku"))).toEqual({ pricePaise: 12000, offerId: null, campaignId: null });

    // Empty scopes mean the whole menu.
    expect((await campaignAction(categoryId, "reset", "c-price-reset")).status).toBe(200);
    const wholeMenu = await createCampaign(
      "c-price-3",
      campaignBody({ status: "published", name: "Everything 15", discountPercent: 15 }),
    );
    const wholeId = wholeMenu.body.item.id as string;
    expect((await priceOf("home-murukku"))).toEqual({ pricePaise: 10200, offerId: null, campaignId: wholeId });
    expect((await priceOf("coconut-bun-300")).campaignId).toBe(wholeId);
  });

  it("never stacks a campaign discount with an offer and keeps the cheaper price", async () => {
    // sweet-bread-320 (5500) has a flat Rs 10 offer -> 4500. 15% off is 4675, so the offer wins.
    const modest = await createCampaign(
      "c-price-offer",
      campaignBody({ status: "published", name: "Bread days", discountPercent: 15 }),
    );
    expect(modest.status).toBe(201);
    expect(await priceOf("sweet-bread-320")).toEqual({ pricePaise: 4500, offerId: "o-bakery-morning", campaignId: null });

    // 25% off (4125) beats the flat offer, and the two are never combined.
    const strong = await createCampaign(
      "c-price-offer-2",
      campaignBody({ status: "published", name: "Big bread days", discountPercent: 25 }),
    );
    const strongId = strong.body.item.id as string;
    const price = await priceOf("sweet-bread-320");
    expect(price).toEqual({ pricePaise: 4125, offerId: null, campaignId: strongId });
  });

  it("uses the discounted price for new orders and records it on the order lines", async () => {
    const created = await createCampaign(
      "c-order-price",
      campaignBody({ status: "published", name: "Bun offer", discountPercent: 10, discountProductIds: ["coconut-bun-300"] }),
    );
    expect(created.status).toBe(201);
    const order = await request("/api/v1/orders", {
      method: "POST",
      uid: "dev-regular-a",
      key: "c-order-1",
      body: {
        userId: "dev-regular-a",
        items: [{ productId: "coconut-bun-300", qty: 2 }],
        pickupAt: new Date(Date.now() + 3_600_000).toISOString(),
        note: "",
      },
    });
    expect(order.status, JSON.stringify(order.body)).toBe(201);
    expect(order.body.order.items[0].pricePaise).toBe(5850);
    expect(order.body.order.items[0].lineTotalPaise).toBe(11700);
    expect(order.body.order.totalPaise).toBe(11700);

    // An order placed after deactivation is back to the base price.
    await campaignAction(created.body.item.id, "unpublish", "c-order-unpub");
    const later = await request("/api/v1/orders", {
      method: "POST",
      uid: "dev-regular-a",
      key: "c-order-2",
      body: {
        userId: "dev-regular-a",
        items: [{ productId: "coconut-bun-300", qty: 1 }],
        pickupAt: new Date(Date.now() + 3_600_000).toISOString(),
        note: "",
      },
    });
    expect(later.status).toBe(201);
    expect(later.body.order.totalPaise).toBe(6500);
  });
});

describe("campaign lifecycle and automated push", () => {
  it("keeps drafts silent and emits one alert for a live publish", async () => {
    expect((await registerDevice("dev-regular-a", "a-phone", "tok-a-phone")).status).toBe(201);
    expect((await registerDevice("dev-regular-b", "b-phone", "tok-b-phone")).status).toBe(201);
    // Admins never receive customer push. An inactive account cannot register a
    // device through the API, so simulate one that was deactivated after registering.
    expect((await registerDevice("dev-admin", "admin-phone", "tok-admin-phone")).status).toBe(201);
    const seeded = Date.now();
    await env.DB.prepare(
      `INSERT INTO device_tokens (id, user_id, device_id, token, platform, status, last_seen_at, created_at)
       VALUES ('dev-pending-device', 'dev-pending', 'pending-phone', 'tok-pending-phone', 'android', 'active', ?, ?)`,
    )
      .bind(seeded, seeded)
      .run();

    const before = (await request("/api/v1/content/campaign")).body.payload;
    expect(before.id).toBe("camp-festival");

    const draft = await createCampaign(
      "c-draft",
      campaignBody({ status: "draft", name: "Draft festival", discountPercent: 20 }),
    );
    expect(draft.status).toBe(201);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(0);
    // Saving a draft never changes what customers currently see.
    const stillLive = (await request("/api/v1/content/campaign")).body.payload;
    expect(stillLive.id).toBe("camp-festival");
    expect(stillLive.id).not.toBe(draft.body.item.id);

    const published = await createCampaign(
      "c-live",
      campaignBody({ status: "published", name: "Pongal live", discountPercent: 10 }),
    );
    expect(published.status, JSON.stringify(published.body)).toBe(201);
    const id = published.body.item.id as string;
    expect(published.body.item.discountPercent).toBe(10);

    const rows = await outboxRows();
    expect(rows).toHaveLength(1);
    expect(rows[0]!.transition).toBe("activated");
    expect(rows[0]!.status).toBe("pending");
    expect(rows[0]!.dedupe_key).toBe(`activated:${id}:1`);

    const content = await request("/api/v1/content/campaign");
    expect(content.body.payload.id).toBe(id);
    expect(content.body.payload.discountPercent).toBe(10);

    const fake = fakeSender();
    const summary = await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(summary).toMatchObject({ processed: 1, delivered: 2, failed: 0, retried: 0 });
    expect(fake.sent.map((item) => item.token).sort()).toEqual(["tok-a-phone", "tok-b-phone"]);
    for (const item of fake.sent) {
      expect(item.payload.link).toEqual({ screen: "campaign", campaignId: id });
      expect(item.payload.title).toBe("Pongal live is live");
      expect(item.payload.body).toContain("10% off");
    }
    // FCM data payload carries the routing id for campaign taps.
    const message = buildFcmMessage("tok-a-phone", fake.sent[0]!.payload);
    expect(message.message.data).toMatchObject({ screen: "campaign", campaignId: id });

    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notification_deliveries WHERE status = 'delivered'")).toBe(2);
    expect((await outboxRows())[0]!.status).toBe("done");

    // Retry/drain passes never re-send a completed event or add a second notification.
    const again = await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(again.processed).toBe(0);
    expect(fake.sent).toHaveLength(2);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);

    // Customers see the in-app notification with the campaign link.
    const feed = await request("/api/v1/notifications", { uid: "dev-regular-a" });
    expect(feed.status).toBe(200);
    expect(feed.body.notifications).toHaveLength(1);
    expect(feed.body.notifications[0].link).toEqual({ screen: "campaign", campaignId: id });
    expect((await request("/api/v1/notifications/unread-count", { uid: "dev-regular-b" })).body.unreadCount).toBe(1);
    // Admins can read shop announcements in-app, but they are never push targets (asserted above).
    expect(fake.sent.map((item) => item.token)).not.toContain("tok-admin-phone");
    expect(fake.sent.map((item) => item.token)).not.toContain("tok-pending-phone");
  });

  it("re-publish, unchanged saves, internal-only edits and failed saves emit nothing", async () => {
    const created = await createCampaign(
      "c-noop-1",
      campaignBody({ status: "published", name: "Quiet festival", discountPercent: 10 }),
    );
    expect(created.status).toBe(201);
    const id = created.body.item.id as string;
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE created_by != 'campaign-automation'")).toBe(0);

    // Publishing an already published campaign is a no-op.
    const republish = await campaignAction(id, "publish", "c-noop-repub");
    expect(republish.status).toBe(200);
    expect(republish.body.campaign.version).toBe(1);

    // Saving identical values (same formatting/order) changes no revision and emits nothing.
    const same = await patchCampaign(id, "c-noop-same", {
      name: "Quiet festival",
      discountPercent: 10,
      discountProductIds: [],
      discountCategoryIds: [],
    });
    expect(same.status, JSON.stringify(same.body)).toBe(200);
    expect(same.body.item.version).toBe(1);

    // Lifecycle/internal fields are rejected from PATCH input rather than becoming events.
    const internalOnly = await patchCampaign(id, "c-noop-internal", { status: "draft", version: 99 });
    expect(internalOnly.status).toBe(200);
    expect(internalOnly.body.item.status).toBe("published");
    expect(internalOnly.body.item.version).toBe(1);

    // Invalid saves fail and leave the campaign, revision and outbox untouched.
    const badPercent = await patchCampaign(id, "c-noop-bad1", { discountPercent: 250 });
    expect(badPercent.status).toBe(400);
    const badDates = await patchCampaign(id, "c-noop-bad2", {
      startsAt: new Date(Date.now() + 7_200_000).toISOString(),
      endsAt: new Date(Date.now() + 3_600_000).toISOString(),
    });
    expect(badDates.status).toBe(400);

    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox WHERE transition != 'activated'")).toBe(0);
    const row = await getCampaign(env.DB, id);
    expect(row?.version).toBe(1);
    expect(row?.status).toBe("published");
    expect(row?.discountPercent).toBe(10);

    // Editing a draft never alerts either.
    const draft = await createCampaign("c-noop-draft", campaignBody({ name: "Draft only" }));
    const draftId = draft.body.item.id as string;
    expect((await patchCampaign(draftId, "c-noop-draft-edit", { discountPercent: 15 })).status).toBe(200);
    expect((await patchCampaign(draftId, "c-noop-draft-edit2", { name: "Draft renamed" })).status).toBe(200);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox WHERE campaign_id = ?", draftId)).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(1);
  });

  it("emits one alert for a material live edit and replaces prices with the new revision", async () => {
    const fake = fakeSender();
    const created = await createCampaign(
      "c-edit-1",
      campaignBody({ status: "published", name: "Live edit", discountPercent: 5 }),
    );
    const id = created.body.item.id as string;
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(6175);
    await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(fake.sent).toHaveLength(0); // no opted-in devices registered in this fixture

    const patched = await patchCampaign(id, "c-edit-patch", { discountPercent: 15 });
    expect(patched.status, JSON.stringify(patched.body)).toBe(200);
    expect(patched.body.item.version).toBe(2);
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(5525);

    const rows = await outboxRows();
    expect(rows.map((row) => row.dedupe_key)).toEqual([`activated:${id}:1`, `edited:${id}:2`]);
    const summary = await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(summary.processed).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(2);
    const feed = await request("/api/v1/notifications", { uid: "dev-regular-a" });
    expect(feed.body.notifications[0].body).toContain("updated");
  });

  it("combines replacing a live campaign with a new publish into one alert", async () => {
    const fake = fakeSender();
    const first = await createCampaign("c-combine-1", campaignBody({ status: "published", name: "First live", discountPercent: 10 }));
    const firstId = first.body.item.id as string;
    await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);

    const second = await createCampaign("c-combine-2", campaignBody({ status: "published", name: "Second live", discountPercent: 15 }));
    expect(second.status).toBe(201);
    const secondId = second.body.item.id as string;

    const rows = await outboxRows();
    expect(rows).toHaveLength(2); // only one new event for the whole replace action
    expect(rows[1]!.campaign_id).toBe(secondId);
    expect(rows[1]!.transition).toBe("activated");
    expect((await getCampaign(env.DB, firstId))?.status).toBe("draft");
    expect((await getCampaign(env.DB, secondId))?.status).toBe("published");
    expect((await priceOf("coconut-bun-300")).campaignId).toBe(secondId);

    await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(2);
  });

  it("turns a live campaign off with one alert when a future campaign replaces it", async () => {
    const fake = fakeSender();
    const now = Date.now();
    const live = await createCampaign("c-future-old", campaignBody({ status: "published", name: "Old live", discountPercent: 10 }));
    const liveId = live.body.item.id as string;
    await processCampaignOutbox(env, Date.now(), fake.sender);

    const future = await createCampaign(
      "c-future-new",
      campaignBody({
        status: "published",
        name: "Next month",
        startsAt: new Date(now + 86_400_000).toISOString(),
        endsAt: new Date(now + 172_800_000).toISOString(),
      }),
    );
    expect(future.status, JSON.stringify(future.body)).toBe(201);
    expect((await getCampaign(env.DB, liveId))?.status).toBe("draft");
    // Future-published campaign is hidden from customers until its start time.
    expect((await request("/api/v1/content/campaign")).body.payload).toBeNull();
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(6500);

    const rows = await outboxRows();
    expect(rows).toHaveLength(2);
    expect(rows[1]!.transition).toBe("deactivated");
    expect(rows[1]!.campaign_id).toBe(liveId);
    await processCampaignOutbox(env, Date.now(), fake.sender);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(2);
  });

  it("unpublishes and resets live campaigns with a single alert each, restoring prices", async () => {
    const live = await createCampaign("c-life-1", campaignBody({ status: "published", name: "Toggle live", discountPercent: 10 }));
    const liveId = live.body.item.id as string;
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(5850);

    const unpublished = await campaignAction(liveId, "unpublish", "c-life-unpub");
    expect(unpublished.status).toBe(200);
    expect(unpublished.body.campaign.status).toBe("draft");
    expect(unpublished.body.campaign.version).toBe(2);
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(6500);
    // Unpublishing an already-draft campaign is silent.
    expect((await campaignAction(liveId, "unpublish", "c-life-unpub-2")).status).toBe(200);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(2);
    expect((await outboxRows())[1]!.transition).toBe("deactivated");

    // Reset on a draft removes the discount silently.
    const resetDraft = await campaignAction(liveId, "reset", "c-life-reset-draft");
    expect(resetDraft.status).toBe(200);
    expect(resetDraft.body.campaign.discountPercent).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(2);

    // Publish again with a discount, then reset while live -> one "reset" alert.
    expect((await patchCampaign(liveId, "c-life-rearm", { discountPercent: 15 })).status).toBe(200);
    expect((await campaignAction(liveId, "publish", "c-life-pub-2")).status).toBe(200);
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(5525);
    const resetLive = await campaignAction(liveId, "reset", "c-life-reset-live");
    expect(resetLive.status).toBe(200);
    expect(resetLive.body.campaign.status).toBe("draft");
    expect(resetLive.body.campaign.discountPercent).toBe(0);
    expect(resetLive.body.campaign.discountProductIds).toEqual([]);
    expect(resetLive.body.campaign.discountCategoryIds).toEqual([]);
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(6500);
    const rows = await outboxRows();
    expect(rows.map((row) => row.transition)).toEqual(["activated", "deactivated", "activated", "reset"]);
  });

  it("rejects campaign management from regular customers and anonymous callers", async () => {
    const created = await createCampaign("c-auth-1", campaignBody({ status: "draft" }), "dev-regular-a");
    expect(created.status).toBe(403);
    const anon = await request("/api/v1/admin/campaigns", { method: "POST", key: "c-auth-anon", body: campaignBody() });
    expect(anon.status).toBe(401);
    const live = await createCampaign("c-auth-2", campaignBody({ status: "published", name: "Admin created" }));
    const id = live.body.item.id as string;
    const denied = await request(`/api/v1/admin/campaigns/${id}/reset`, {
      method: "POST",
      uid: "dev-regular-b",
      key: "c-auth-reset",
    });
    expect(denied.status).toBe(403);
    expect((await getCampaign(env.DB, id))?.status).toBe("published");
  });
});

describe("scheduled campaign transitions with the admin app closed", () => {
  it("starts and expires a scheduled campaign once each, without admin actions", async () => {
    expect((await registerDevice("dev-regular-a", "a-phone", "tok-sched-a")).status).toBe(201);
    expect((await registerDevice("dev-regular-b", "b-phone", "tok-sched-b")).status).toBe(201);
    const fake = fakeSender();
    const now = Date.now();
    const startsAt = now + 3_600_000;
    const endsAt = now + 7_200_000;
    // Take the seeded live campaign out of the picture so only the scheduled
    // campaign is in play for this scenario.
    expect((await getCampaign(env.DB, "camp-festival"))?.status).toBe("published");
    await env.DB.prepare("UPDATE campaigns SET status = 'draft' WHERE id = 'camp-festival'").run();

    const created = await createCampaign(
      "c-sched-create",
      campaignBody({
        status: "published",
        name: "Scheduled festival",
        startsAt: new Date(startsAt).toISOString(),
        endsAt: new Date(endsAt).toISOString(),
        discountPercent: 20,
        discountCategoryIds: ["cat-bakery"],
      }),
    );
    expect(created.status, JSON.stringify(created.body)).toBe(201);
    const id = created.body.item.id as string;
    // A future publish emits nothing yet.
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(0);

    // Before the start: nothing happens, no discount.
    const before = await runCampaignMaintenance(env, startsAt - 1, fake.sender);
    expect(before.transitions).toEqual({ started: 0, expired: 0 });
    expect(fake.sent).toHaveLength(0);
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(6500);

    // Cron at the start instant: one "started" alert and the discount goes live.
    const started = await runCampaignMaintenance(env, startsAt, fake.sender);
    expect(started.transitions).toEqual({ started: 1, expired: 0 });
    expect(started.outbox.processed).toBe(1);
    expect(fake.sent.map((item) => item.token).sort()).toEqual(["tok-sched-a", "tok-sched-b"]);
    expect(fake.sent[0]!.payload.link).toEqual({ screen: "campaign", campaignId: id });
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    // Time-injected checks mirror what /prices and /content/campaign compute at the simulated clock.
    expect(await liveCampaignAt(env.DB, startsAt - 1)).toBeNull();
    const liveAtStart = await liveCampaignAt(env.DB, startsAt);
    expect(liveAtStart?.id).toBe(id);
    expect(liveAtStart?.status).toBe("published");
    expect(await liveCampaignDiscountAt(env.DB, startsAt)).toEqual({
      id,
      discountPercent: 20,
      discountProductIds: [],
      discountCategoryIds: ["cat-bakery"],
    });

    // Running the job again at the same minute does not duplicate marks, events or pushes.
    const repeat = await runCampaignMaintenance(env, startsAt + 30_000, fake.sender);
    expect(repeat.transitions).toEqual({ started: 0, expired: 0 });
    expect(repeat.outbox.processed).toBe(0);
    expect(fake.sent).toHaveLength(2);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(1);

    // Cron after the end: auto-expires to draft, restores prices and sends one "expired" alert.
    const expired = await runCampaignMaintenance(env, endsAt, fake.sender);
    expect(expired.transitions).toEqual({ started: 0, expired: 1 });
    expect(expired.outbox.processed).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(2);
    expect(fake.sent).toHaveLength(4);
    const campaign = await getCampaign(env.DB, id);
    expect(campaign?.status).toBe("draft");
    expect(campaign?.publishedAt).toBeNull();
    expect(campaign?.version).toBe(2);
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(6500);
    // Once expired it is a draft and no longer resolves as live at any instant.
    expect(await liveCampaignAt(env.DB, endsAt)).toBeNull();
    expect(await liveCampaignDiscountAt(env.DB, endsAt)).toBeNull();
    expect(await liveCampaignAt(env.DB, endsAt - 1)).toBeNull();

    const expiredAgain = await runCampaignMaintenance(env, endsAt + 60_000, fake.sender);
    expect(expiredAgain.transitions).toEqual({ started: 0, expired: 0 });
    expect(expiredAgain.outbox.processed).toBe(0);
    expect(fake.sent).toHaveLength(4);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(2);
    const rows = await outboxRows();
    expect(rows.map((row) => row.transition)).toEqual(["started", "expired"]);

    // The expiry alert's link points at the now-ended campaign; customers can open the
    // notification without errors and reach the current (default) menu.
    const feed = await request("/api/v1/notifications", { uid: "dev-regular-a" });
    expect(feed.body.notifications.map((item: Json) => item.link)).toEqual([
      { screen: "campaign", campaignId: id },
      { screen: "campaign", campaignId: id },
    ]);
  });

  it("does not push retroactive alerts for campaigns live before automation", async () => {
    const fake = fakeSender();
    expect((await registerDevice("dev-regular-a", "a-phone", "tok-retro-a")).status).toBe(201);
    const now = Date.now();
    // The seeded camp-festival is published and live, with a start mark from migration 0011.
    const summary = await runCampaignMaintenance(env, now, fake.sender);
    expect(summary.transitions).toEqual({ started: 0, expired: 0 });
    expect(summary.outbox.processed).toBe(0);
    expect(fake.sent).toHaveLength(0);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(0);
    expect((await getCampaign(env.DB, "camp-festival"))?.status).toBe("published");
  });

  it("does not send a start alert for a published campaign that is already past its end", async () => {
    const fake = fakeSender();
    const now = Date.now();
    // Simulate a published row whose window passed while the Worker was unreachable.
    await env.DB.prepare(
      `INSERT INTO campaigns
         (id, name, slug, status, published_at, published_by, starts_at, ends_at, theme, hero, sections,
          discount_percent, discount_product_ids, discount_category_ids, version, updated_at)
       VALUES ('camp-missed', 'Missed window', 'missed-window', 'published', ?, 'dev-admin', ?, ?, ?, ?, '[]', 10, '[]', '[]', 1, ?)`,
    )
      .bind(now - 7_200_000, now - 7_200_000, now - 3_600_000, JSON.stringify(THEME), JSON.stringify(campaignBody().hero), now - 7_200_000)
      .run();
    const summary = await runCampaignMaintenance(env, now, fake.sender);
    expect(summary.transitions).toEqual({ started: 0, expired: 0 });
    expect(summary.outbox.processed).toBe(0);
    const row = await getCampaign(env.DB, "camp-missed");
    expect(row?.status).toBe("draft");
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(0);
  });

  it("removes campaign notifications, outbox rows and transition marks when a campaign is deleted", async () => {
    const fake = fakeSender();
    const created = await createCampaign(
      "c-delete-1",
      campaignBody({ status: "published", name: "Delete me", discountPercent: 10 }),
    );
    const id = created.body.item.id as string;
    await processCampaignOutbox(env, Date.now() + 1_000, fake.sender);
    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE created_by = 'campaign-automation'")).toBe(1);

    expect((await campaignAction(id, "unpublish", "c-delete-unpublish")).status).toBe(200);
    await processCampaignOutbox(env, Date.now() + 2_000, fake.sender);
    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE created_by = 'campaign-automation'")).toBe(2);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox WHERE campaign_id = ?", id)).toBe(2);

    await env.DB.prepare(
      "INSERT OR IGNORE INTO campaign_transition_marks (campaign_id, transition, effective_at, created_at) VALUES (?, 'started', ?, ?)",
    )
      .bind(id, Date.now() - 60_000, Date.now())
      .run();

    const deleted = await request(`/api/v1/admin/campaigns/${id}`, {
      method: "DELETE",
      uid: "dev-admin",
      key: "c-delete-remove",
    });
    expect(deleted.status).toBe(200);
    expect(deleted.body.deleted).toBe(true);
    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE created_by = 'campaign-automation'")).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox WHERE campaign_id = ?", id)).toBe(0);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_transition_marks WHERE campaign_id = ?", id)).toBe(0);
    expect(await getCampaign(env.DB, id)).toBeNull();
  });
});

describe("campaign outbox retry, dedupe and outage safety", () => {
  it("retries only failed devices, reuses the in-app notification and completes after backoff", async () => {
    expect((await registerDevice("dev-regular-a", "a-phone", "tok-retry-a")).status).toBe(201);
    expect((await registerDevice("dev-regular-b", "b-phone", "tok-retry-b")).status).toBe(201);
    const created = await createCampaign("c-retry-1", campaignBody({ status: "published", name: "Retry festival", discountPercent: 10 }));
    const id = created.body.item.id as string;
    // Start the simulated clock just after the request so the queued event is due.
    const now = Date.now() + 1_000;

    const attemptsA: string[] = [];
    const attemptsB: string[] = [];
    let bFails = true;
    const flaky: CampaignPushSender = async (_env, token) => {
      if (token === "tok-retry-a") {
        attemptsA.push(token);
        return { ok: true };
      }
      attemptsB.push(token);
      return bFails ? { ok: false, errorCode: "push_failed" } : { ok: true };
    };

    // First pass: A succeeds, B fails -> the event stays pending for a retry.
    const first = await processCampaignOutbox(env, now, flaky);
    expect(first).toMatchObject({ processed: 0, delivered: 1, failed: 1, retried: 1 });
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    const noteId = (await count("SELECT COUNT(*) AS n FROM notifications")) === 1
      ? (await env.DB.prepare("SELECT id FROM notifications").first<{ id: string }>())?.id
      : "";
    let outbox = await outboxRows();
    expect(outbox[0]!.status).toBe("pending");
    expect(outbox[0]!.attempts).toBe(1);
    expect(outbox[0]!.notification_id).toBe(noteId);
    const retryAt = Number(outbox[0]!.available_at);
    expect(retryAt).toBeGreaterThan(now);

    // Before the backoff instant nothing is attempted (no busy loop, no extra sends).
    const early = await processCampaignOutbox(env, now + 1_000, flaky);
    expect(early.processed).toBe(0);
    expect(attemptsA).toHaveLength(1);
    expect(attemptsB).toHaveLength(1);

    // A second pass at the backoff instant succeeds: only B is retried, A is not pushed again.
    bFails = false;
    const second = await processCampaignOutbox(env, retryAt, flaky);
    expect(second).toMatchObject({ processed: 1, delivered: 1, failed: 0, retried: 0 });
    expect(attemptsA).toHaveLength(1);
    expect(attemptsB).toHaveLength(2);
    // The same in-app notification row is reused, not duplicated.
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notifications WHERE id = ?", noteId)).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM notification_deliveries WHERE notification_id = ? AND status = 'delivered'", noteId)).toBe(2);
    outbox = await outboxRows();
    expect(outbox[0]!.status).toBe("done");
    expect(outbox[0]!.notification_id).toBe(noteId);

    // A finished event is never selected again by the cron.
    const later = await processCampaignOutbox(env, retryAt + 600_000, flaky);
    expect(later.processed).toBe(0);
    expect(attemptsB).toHaveLength(2);
  });

  it("gives up after the retry limit without losing the campaign or duplicating events", async () => {
    expect((await registerDevice("dev-regular-a", "a-phone", "tok-exhaust-a")).status).toBe(201);
    const created = await createCampaign("c-exhaust-1", campaignBody({ status: "published", name: "Outage festival", discountPercent: 10 }));
    const id = created.body.item.id as string;
    const now = Date.now() + 1_000;
    const alwaysFail: CampaignPushSender = async () => ({ ok: false, errorCode: "push_not_configured" });

    const first = await processCampaignOutbox(env, now, alwaysFail, { maxAttempts: 2 });
    expect(first).toMatchObject({ processed: 0, delivered: 0, failed: 1, retried: 1 });
    let outbox = await outboxRows();
    expect(outbox[0]!.status).toBe("pending");

    const retryAt = Number(outbox[0]!.available_at);
    const second = await processCampaignOutbox(env, retryAt, alwaysFail, { maxAttempts: 2 });
    expect(second).toMatchObject({ processed: 1, delivered: 0, failed: 1, retried: 0 });
    outbox = await outboxRows();
    expect(outbox[0]!.status).toBe("done");
    expect(outbox[0]!.attempts).toBe(2);

    // Push outage never undid the campaign or its pricing; the in-app notice exists once.
    expect((await getCampaign(env.DB, id))?.status).toBe("published");
    expect((await priceOf("coconut-bun-300")).pricePaise).toBe(5850);
    expect(await count("SELECT COUNT(*) AS n FROM notifications")).toBe(1);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(1);
  });

  it("deduplicates events by dedupe key at the database level", async () => {
    const now = Date.now();
    const created = await createCampaign("c-dedupe-1", campaignBody({ status: "published", name: "Dedupe festival", discountPercent: 10 }));
    const id = created.body.item.id as string;
    const row = await getCampaign(env.DB, id);
    expect(row).not.toBeNull();
    const before = await count("SELECT COUNT(*) AS n FROM campaign_event_outbox");
    // Re-inserting the exact same campaign/transition/revision key is ignored.
    await env.DB.batch([
      campaignEventStatement(env.DB, {
        campaign: row!,
        revision: row!.version,
        transition: "activated",
        dedupeKey: `activated:${id}:${row!.version}`,
        at: now,
      }),
    ]);
    expect(await count("SELECT COUNT(*) AS n FROM campaign_event_outbox")).toBe(before);
  });
});

describe("built-in New Year campaign", () => {
  const id = "camp-new-year-2027-midnight";

  async function ensureBuiltIn() {
    await env.DB.prepare(
      `INSERT OR IGNORE INTO campaigns
         (id, name, slug, status, starts_at, ends_at, theme, hero, sections, version, updated_at)
       VALUES (?, 'New Year 2027 - Midnight at the Counter', 'new-year-2027-midnight', 'draft',
         1735689600000, 4102444800000, '{}', '{}', '[]', 1, 1767225600000)`,
    )
      .bind(id)
      .run();
  }

  it("allows publish/unpublish but rejects edits and reset", async () => {
    await ensureBuiltIn();
    const patched = await patchCampaign(id, "c-ny-patch", { name: "Renamed" });
    expect(patched.status).toBe(409);
    expect(patched.body.error).toBe("campaign_read_only");
    const reset = await campaignAction(id, "reset", "c-ny-reset");
    expect(reset.status).toBe(409);
    expect(reset.body.error).toBe("campaign_read_only");

    const published = await campaignAction(id, "publish", "c-ny-publish");
    expect(published.status).toBe(200);
    expect(published.body.campaign.status).toBe("published");
    const unpublished = await campaignAction(id, "unpublish", "c-ny-unpublish");
    expect(unpublished.status).toBe(200);
    expect(unpublished.body.campaign.status).toBe("draft");
  });
});

describe("live campaign lookup", () => {
  it("filters published half-open windows in SQL and picks the latest updated row", async () => {
    const base = 2_000_000_000_000;
    await env.DB.prepare("UPDATE campaigns SET status = 'draft'").run();
    const insertCampaign = (
      id: string,
      status: "draft" | "published",
      startsAt: number,
      endsAt: number,
      updatedAt: number,
    ) =>
      env.DB.prepare(
        `INSERT INTO campaigns
           (id, name, slug, status, published_at, published_by, starts_at, ends_at, updated_at)
         VALUES (?, ?, ?, ?, NULL, NULL, ?, ?, ?)`,
      ).bind(id, id, id, status, startsAt, endsAt, updatedAt);
    await env.DB.batch([
      insertCampaign("camp-draft", "draft", base - 50, base + 50, base + 950),
      insertCampaign("camp-past", "published", base - 300, base - 100, base + 900),
      insertCampaign("camp-future", "published", base + 100, base + 300, base + 800),
      insertCampaign("camp-live-old", "published", base - 50, base + 50, base + 100),
      insertCampaign("camp-live-new", "published", base - 50, base + 50, base + 200),
      insertCampaign("camp-live-z", "published", base - 50, base + 50, base + 200),
    ]);

    expect((await liveCampaignAt(env.DB, base))?.id).toBe("camp-live-new");
    expect((await liveCampaignAt(env.DB, base - 50))?.id).toBe("camp-live-new");
    expect(await liveCampaignAt(env.DB, base + 50)).toBeNull();
    expect((await liveCampaignAt(env.DB, base + 100))?.id).toBe("camp-future");
    expect(await liveCampaignAt(env.DB, base + 300)).toBeNull();
  });
});
