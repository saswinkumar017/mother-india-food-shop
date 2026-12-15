import { seedCampaign, seedCategories, seedOffers, seedProducts, seedShop } from "@/lib/seed";
import type { Campaign, MenuPayload, OffersPayload, Product, ShopPayload } from "@/lib/types";

/**
 * Server-only public content loader. Public pages read the shared API instead
 * of the local store; bundled seed data is a build/offline fallback.
 */
const API_BASE = (process.env.NEXT_PUBLIC_API_BASE_URL ?? "http://127.0.0.1:8787").replace(/\/$/, "");
const REVALIDATE_SECONDS = 60;

type PublicDoc = "menu" | "shop" | "campaign" | "offers";

/** Regular/member prices are authoritative data and never leave in public props. */
function publicProduct(product: Product): Product {
  return { ...product, regularPricePaise: null };
}

function seedMenu(): MenuPayload {
  return {
    categories: seedCategories.map((category) => ({ ...category })),
    products: seedProducts.map(publicProduct),
  };
}

function seedCampaignContent(): Campaign | null {
  return seedCampaign.status === "published" ? { ...seedCampaign } : null;
}

/**
 * The content snapshot filters offers by audience only, not by schedule.
 * Expired or inactive offers must never reach the landing page, so the
 * loader re-checks the window here (the API-side fix is recorded in the
 * landing redesign report).
 */
function isLiveOffer(offer: OffersPayload["offers"][number]): boolean {
  return offer.isActive !== false && isWithinSchedule(offer.startsAt, offer.endsAt);
}

/** True when `now` falls inside the [startsAt, endsAt] window (unparseable bounds are open). */
export function isWithinSchedule(startsAt: string, endsAt: string, now: number = Date.now()): boolean {
  const start = Date.parse(startsAt);
  const end = Date.parse(endsAt);
  if (!Number.isNaN(start) && now < start) return false;
  if (!Number.isNaN(end) && now > end) return false;
  return true;
}

function seedOffersContent(): OffersPayload {
  const live = seedOffers.filter(isLiveOffer);
  return {
    offers: live.filter((offer) => offer.audience === "public"),
    memberOfferCount: live.filter((offer) => offer.audience === "regular").length,
  };
}

async function fetchPublicContent<T>(doc: PublicDoc, fallback: () => T): Promise<T> {
  try {
    const response = await fetch(`${API_BASE}/api/v1/content/${doc}`, {
      next: { revalidate: REVALIDATE_SECONDS },
    });
    if (!response.ok) return fallback();
    const snapshot = await response.json() as { payload?: unknown };
    if (!("payload" in snapshot)) return fallback();

    const payload: unknown = snapshot.payload;
    if (doc === "menu") {
      const menu = payload as MenuPayload | null;
      if (!menu || !Array.isArray(menu.categories) || !Array.isArray(menu.products)) return fallback();
      return { ...menu, products: menu.products.map(publicProduct) } as unknown as T;
    }
    if (doc === "shop") {
      const shop = payload as ShopPayload | null;
      if (!shop || typeof shop !== "object" || !shop.name) return fallback();
    }
    if (doc === "offers") {
      const offers = payload as OffersPayload | null;
      if (!offers || !Array.isArray(offers.offers)) return fallback();
      // The snapshot filters by audience only loosely; re-check schedule AND
      // keep regular-only offers out of the public list (seed path parity).
      const live = offers.offers.filter(isLiveOffer);
      const memberCount = live.filter((offer) => offer.audience === "regular").length;
      return {
        offers: live.filter((offer) => offer.audience !== "regular"),
        // Prefer the schedule-filtered count computed here; the snapshot
        // count is unfiltered server-side, so only use it when the snapshot
        // carried no regular offers at all to count from.
        memberOfferCount: memberCount > 0 ? memberCount : (offers.memberOfferCount ?? 0),
      } as unknown as T;
    }
    return payload as T;
  } catch {
    return fallback();
  }
}

export function getMenuContent(): Promise<MenuPayload> {
  return fetchPublicContent<MenuPayload>("menu", seedMenu);
}

export function getShopContent(): Promise<ShopPayload> {
  return fetchPublicContent<ShopPayload>("shop", () => ({ ...seedShop }));
}

export function getCampaignContent(): Promise<Campaign | null> {
  return fetchPublicContent<Campaign | null>("campaign", seedCampaignContent);
}

export function getOffersContent(): Promise<OffersPayload> {
  return fetchPublicContent<OffersPayload>("offers", seedOffersContent);
}
