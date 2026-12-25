import { seedCampaign, seedCategories, seedOffers, seedProducts, seedShop } from "@/lib/seed";
import type { Campaign, MenuPayload, OffersPayload, ShopPayload } from "@/lib/types";

/**
 * Server-only public content loader. Public pages read the shared API instead
 * of the local store; bundled seed data is a build/offline fallback.
 */
const DEFAULT_WORKER_API_BASE_URL = "https://mother-india-api-dev.robertgill1604.workers.dev";
const API_BASE = (process.env.NEXT_PUBLIC_API_BASE_URL || DEFAULT_WORKER_API_BASE_URL).replace(/\/$/, "");
const REVALIDATE_SECONDS = 60;

type PublicDoc = "menu" | "shop" | "campaign" | "offers";

function seedMenu(): MenuPayload {
  return {
    categories: seedCategories.map((category) => ({ ...category })),
    products: seedProducts.map((product) => ({ ...product })),
  };
}

function seedCampaignContent(): Campaign | null {
  return seedCampaign.status === "published" ? { ...seedCampaign } : null;
}

/**
 * The content snapshot does not filter offers by schedule.
 * Expired or inactive offers must never reach public pages, so the
 * loader re-checks the window here.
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
  return {
    offers: seedOffers.filter(isLiveOffer),
  };
}

async function fetchPublicContent<T>(doc: PublicDoc, fallback: () => T): Promise<T> {
  try {
    // Shop settings (UPI, phone, hours, address) are edited live from admin.
    // This small document is read fresh on every request so saved changes
    // reach public pages immediately instead of waiting for revalidation.
    const requestInit = doc === "shop"
      ? { cache: "no-store" as const }
      : { next: { revalidate: REVALIDATE_SECONDS } };
    const response = await fetch(`${API_BASE}/api/v1/content/${doc}`, requestInit);
    if (!response.ok) return fallback();
    const snapshot = await response.json() as { payload?: unknown };
    if (!("payload" in snapshot)) return fallback();

    const payload: unknown = snapshot.payload;
    if (doc === "menu") {
      const menu = payload as MenuPayload | null;
      if (!menu || !Array.isArray(menu.categories) || !Array.isArray(menu.products)) return fallback();
      return menu as T;
    }
    if (doc === "shop") {
      const shop = payload as ShopPayload | null;
      if (!shop || typeof shop !== "object" || !shop.name) return fallback();
    }
    if (doc === "offers") {
      const offers = payload as OffersPayload | null;
      if (!offers || !Array.isArray(offers.offers)) return fallback();
      return { offers: offers.offers.filter(isLiveOffer) } as unknown as T;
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
