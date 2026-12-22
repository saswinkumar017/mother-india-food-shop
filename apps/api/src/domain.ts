/**
 * Authoritative domain rules. Ported from apps/web/src/lib so the Worker and
 * the existing clients apply identical integer-paise mathematics.
 * All monetary values are integer paise; all timestamps are integer ms.
 */

export type OrderStatus = "placed" | "confirmed" | "ready" | "completed" | "cancelled" | "rejected";

/**
 * Three-state product availability. `isAvailable` remains on the wire for
 * older clients; only `available` may be ordered.
 */
export type ProductAvailability = "available" | "sold_out" | "temporarily_unavailable";

export interface Product {
  id: string;
  slug: string;
  name: string;
  nameTa: string;
  description: string;
  descriptionTa: string;
  categoryId: string;
  pricePaise: number;
  imageUrl: string;
  isAvailable: boolean;
  availability: ProductAvailability;
  sortOrder: number;
  tags: string[];
  isFeatured: boolean;
}

export interface Offer {
  id: string;
  title: string;
  titleTa: string;
  description: string;
  kind: "percent" | "flat";
  percentBps: number | null;
  flatOffPaise: number | null;
  productIds: string[];
  startsAt: number;
  endsAt: number;
  isActive: boolean;
  bannerImageUrl: string;
  sortOrder: number;
}

export function clampPaise(value: number): number {
  return Math.max(0, Math.round(value));
}

export function isActiveAt(offer: Offer, atMs: number): boolean {
  if (!offer.isActive) return false;
  return atMs >= offer.startsAt && atMs <= offer.endsAt;
}

/**
 * Shop calendar inputs in the admin clients are interpreted in the shop's
 * timezone (Asia/Kolkata) and converted to UTC instants before they reach the
 * API. All stored scheduling fields are epoch milliseconds, so comparisons in
 * the Worker are timezone-independent and deterministic.
 */
export const SHOP_TIME_ZONE = "Asia/Kolkata";

/** A published campaign's optional percentage discount on selected items. */
export interface CampaignDiscount {
  id: string;
  discountPercent: number;
  discountProductIds: string[];
  discountCategoryIds: string[];
}

/** Campaign windows are half-open [startsAt, endsAt) like a shop day. */
export function isCampaignLiveAt(
  campaign: { startsAt: number; endsAt: number },
  atMs: number,
): boolean {
  return atMs >= campaign.startsAt && atMs < campaign.endsAt;
}

/** Empty product and category scopes mean the whole menu is eligible. */
export function campaignDiscountApplies(product: Product, discount: CampaignDiscount): boolean {
  if (!Number.isFinite(discount.discountPercent) || discount.discountPercent <= 0) return false;
  const productIds = discount.discountProductIds ?? [];
  const categoryIds = discount.discountCategoryIds ?? [];
  if (productIds.length === 0 && categoryIds.length === 0) return true;
  return productIds.includes(product.id) || categoryIds.includes(product.categoryId);
}

/** Integer-paise percentage off with the same floor rule as public offers. */
export function campaignDiscountedPrice(pricePaise: number, discountPercent: number): number {
  const percent = Math.min(100, Math.max(0, Math.trunc(discountPercent)));
  return clampPaise(pricePaise - Math.floor((pricePaise * percent) / 100));
}

export function discountedPrice(pricePaise: number, offer: Offer): number {
  let next = pricePaise;
  if (offer.kind === "percent" && offer.percentBps !== null) {
    next = pricePaise - Math.floor((pricePaise * offer.percentBps) / 10000);
  } else if (offer.kind === "flat" && offer.flatOffPaise !== null) {
    next = pricePaise - offer.flatOffPaise;
  }
  return clampPaise(next);
}

export interface BestPriceResult {
  pricePaise: number;
  offerId: string | null;
  campaignId: string | null;
}

/**
 * One discount wins — the one producing the lowest line price. Offers and a
 * live campaign discount never stack; every customer sees the same price.
 * Ties keep the existing offer first, then the campaign, so the result is
 * deterministic regardless of map iteration order.
 */
export function bestPrice(
  product: Product,
  offers: Offer[],
  atMs: number = Date.now(),
  campaign: CampaignDiscount | null = null,
): BestPriceResult {
  const base = product.pricePaise;
  const scoped = offers.filter(
    (offer) =>
      isActiveAt(offer, atMs) && (offer.productIds.length === 0 || offer.productIds.includes(product.id)),
  );
  let pricePaise = base;
  let offerId: string | null = null;
  let campaignId: string | null = null;
  for (const offer of scoped) {
    const candidate = discountedPrice(base, offer);
    if (candidate < pricePaise) {
      pricePaise = candidate;
      offerId = offer.id;
      campaignId = null;
    }
  }
  if (campaign && campaignDiscountApplies(product, campaign)) {
    const candidate = campaignDiscountedPrice(base, campaign.discountPercent);
    if (candidate < pricePaise) {
      pricePaise = candidate;
      offerId = null;
      campaignId = campaign.id;
    }
  }
  return { pricePaise, offerId, campaignId };
}

export const allowedTransitions: Record<OrderStatus, OrderStatus[]> = {
  placed: ["confirmed", "cancelled", "rejected"],
  confirmed: ["ready", "cancelled", "rejected"],
  ready: ["completed", "rejected"],
  completed: [],
  cancelled: [],
  rejected: [],
};
