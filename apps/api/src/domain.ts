/**
 * Authoritative domain rules. Ported from apps/web/src/lib so the Worker and
 * the existing clients apply identical integer-paise mathematics.
 * All monetary values are integer paise; all timestamps are integer ms.
 */

export type Audience = "public" | "regular";
export type LedgerType = "charge" | "settlement" | "adjustment";
export type SettlementMode = "full" | "partial";
export type OrderStatus = "placed" | "confirmed" | "ready" | "completed" | "cancelled" | "rejected";

export interface Product {
  id: string;
  slug: string;
  name: string;
  nameTa: string;
  description: string;
  descriptionTa: string;
  categoryId: string;
  pricePaise: number;
  regularPricePaise: number | null;
  imageUrl: string;
  isAvailable: boolean;
  sortOrder: number;
  tags: string[];
  isFeatured: boolean;
}

export interface Offer {
  id: string;
  title: string;
  titleTa: string;
  description: string;
  audience: Audience;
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

export interface LedgerEntry {
  id: string;
  userId: string;
  type: LedgerType;
  orderId: string | null;
  chargePaise: number;
  discountPaise: number;
  paidPaise: number;
  balanceAfterPaise: number;
  method: "cash" | "upi" | null;
  note: string;
  createdBy: string;
  createdByDevice: string | null;
  createdAt: number;
  idempotencyKey?: string | null;
}

export interface StatementLine extends LedgerEntry {
  runningBalancePaise: number;
}

export interface Viewer {
  isRegular: boolean;
}

export interface SettlementResult {
  discountPaise: number;
  paidPaise: number;
  balanceAfterPaise: number;
}

/** Settlement discount is always floored. Rate is basis points: 1000 = 10%. */
export function settlementDiscount(balancePaise: number, rateBps: number): number {
  if (balancePaise <= 0) return 0;
  return Math.floor((balancePaise * rateBps) / 10000);
}

export function clampPaise(value: number): number {
  return Math.max(0, Math.round(value));
}

/**
 * Full settlement earns the configured discount; a partial payment never does.
 * The client never supplies a discount amount — only the mode and, for partial
 * payments, the amount actually handed over.
 */
export function calculateSettlement(
  balancePaise: number,
  rateBps: number,
  mode: SettlementMode,
  paidPaise?: number,
): SettlementResult {
  if (balancePaise <= 0) throw new Error("balance_already_zero");
  if (mode === "full") {
    const discountPaise = settlementDiscount(balancePaise, rateBps);
    return {
      discountPaise,
      paidPaise: balancePaise - discountPaise,
      balanceAfterPaise: 0,
    };
  }
  if (paidPaise === undefined || paidPaise <= 0 || paidPaise >= balancePaise) {
    throw new Error("invalid_partial_amount");
  }
  return {
    discountPaise: 0,
    paidPaise,
    balanceAfterPaise: balancePaise - paidPaise,
  };
}

export function isActiveAt(offer: Offer, atMs: number): boolean {
  if (!offer.isActive) return false;
  return atMs >= offer.startsAt && atMs <= offer.endsAt;
}

export function eligibleOffers(offers: Offer[], viewer: Viewer, atMs: number): Offer[] {
  return offers.filter((offer) => {
    if (!isActiveAt(offer, atMs)) return false;
    if (offer.audience === "regular" && !viewer.isRegular) return false;
    return true;
  });
}

/** Regular price is a ceiling, never a surcharge. */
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
 * One offer wins — the one producing the lowest line price. Offers never
 * stack and a member-only offer is never applied for a guest.
 */
export function bestPrice(
  product: Product,
  offers: Offer[],
  viewer: Viewer,
  atMs: number = Date.now(),
): { pricePaise: number; offerId: string | null } {
  const base = productPrice(product, viewer);
  const scoped = eligibleOffers(offers, viewer, atMs).filter(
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

/** Balance is always derived from append-only rows, never from a mutated number. */
export function deriveBalance(entries: LedgerEntry[]): number {
  return entries.reduce(
    (sum, entry) => sum + entry.chargePaise - entry.discountPaise - entry.paidPaise,
    0,
  );
}

export function statement(entries: LedgerEntry[]): StatementLine[] {
  const ordered = [...entries].sort((a, b) => a.createdAt - b.createdAt || a.id.localeCompare(b.id));
  let running = 0;
  return ordered.map((entry) => {
    running += entry.chargePaise - entry.discountPaise - entry.paidPaise;
    return { ...entry, runningBalancePaise: running };
  });
}

/**
 * Oldest charge not yet covered by payments/discounts (FIFO), or null when the
 * account is clear. Used for the customer's aging display; partial settlement
 * keeps this date.
 */
export function oldestUnpaidAt(entries: LedgerEntry[]): number | null {
  if (deriveBalance(entries) <= 0) return null;
  let credits = entries.reduce(
    (sum, entry) => sum + entry.discountPaise + entry.paidPaise,
    0,
  );
  // Manual adjustment charges also create an aging tab.
  const charges = entries
    .filter((entry) => entry.chargePaise > 0)
    .sort((a, b) => a.createdAt - b.createdAt || a.id.localeCompare(b.id));
  for (const charge of charges) {
    if (credits >= charge.chargePaise) {
      credits -= charge.chargePaise;
      continue;
    }
    return charge.createdAt;
  }
  return charges[0]?.createdAt ?? null;
}

export const allowedTransitions: Record<OrderStatus, OrderStatus[]> = {
  placed: ["confirmed", "cancelled", "rejected"],
  confirmed: ["ready", "cancelled", "rejected"],
  ready: ["completed", "rejected"],
  completed: [],
  cancelled: [],
  rejected: [],
};
