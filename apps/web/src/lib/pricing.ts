import type { Offer, Product } from "@/lib/types";
import { clampPaise } from "@/lib/money";

export function isActiveAt(offer: Offer, at: Date): boolean {
  if (!offer.isActive) return false;
  const start = new Date(offer.startsAt).getTime();
  const end = new Date(offer.endsAt).getTime();
  const now = at.getTime();
  return now >= start && now <= end;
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
 * stack and every active offer applies to every customer alike.
 */
export function bestPrice(
  product: Product,
  offers: Offer[],
  at: Date = new Date(),
): { pricePaise: number; offerId: string | null } {
  const scoped = offers.filter(
    (offer) =>
      isActiveAt(offer, at) &&
      (offer.productIds.length === 0 || offer.productIds.includes(product.id)),
  );
  let pricePaise = product.pricePaise;
  let offerId: string | null = null;
  for (const offer of scoped) {
    const candidate = discountedPrice(product.pricePaise, offer);
    if (candidate < pricePaise) {
      pricePaise = candidate;
      offerId = offer.id;
    }
  }
  return { pricePaise, offerId };
}
