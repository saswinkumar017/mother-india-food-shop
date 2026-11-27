import type { Audience, Offer, Product } from "@/lib/types";
import { clampPaise } from "@/lib/money";

export interface Viewer {
  isRegular: boolean;
}

export function isActiveAt(offer: Offer, at: Date): boolean {
  if (!offer.isActive) return false;
  const start = new Date(offer.startsAt).getTime();
  const end = new Date(offer.endsAt).getTime();
  const now = at.getTime();
  return now >= start && now <= end;
}

export function eligibleOffers(offers: Offer[], viewer: Viewer, at: Date = new Date()): Offer[] {
  return offers.filter((offer) => {
    if (!isActiveAt(offer, at)) return false;
    if (offer.audience === "regular" && !viewer.isRegular) return false;
    return true;
  });
}

/** Product base price for a viewer. Regular price is a ceiling, never a surcharge. */
export function productPrice(product: Product, viewer: Viewer): number {
  if (viewer.isRegular && product.regularPricePaise !== null) {
    return Math.min(product.pricePaise, product.regularPricePaise);
  }
  return product.pricePaise;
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

/**
 * One offer wins — the one that produces the lowest line price. Offers never
 * stack and a member-only offer is never applied for a guest.
 */
export function bestPrice(
  product: Product,
  offers: Offer[],
  viewer: Viewer,
  at: Date = new Date(),
): { pricePaise: number; offerId: string | null } {
  const base = productPrice(product, viewer);
  const scoped = eligibleOffers(offers, viewer, at).filter(
    (offer) => offer.productIds.length === 0 || offer.productIds.includes(product.id),
  );
  let pricePaise = base;
  let offerId: string | null = null;
  for (const offer of scoped) {
    const candidate = discountedPrice(base, offer);
    if (candidate < pricePaise) {
      pricePaise = candidate;
      offerId = offer.id;
    }
  }
  return { pricePaise, offerId };
}

export function audienceLabel(audience: Audience): string {
  return audience === "regular" ? "Regulars only" : "Everyone";
}
