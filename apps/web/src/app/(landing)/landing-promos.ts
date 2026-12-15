import type { Offer } from "@/lib/types";

export type PromoRow = {
  id: string;
  title: string;
  description: string;
  startsAt: string;
  endsAt: string;
};

/**
 * The reference's public-feed guard. Bounds must be zoned ISO strings and the
 * current instant must satisfy start <= now < end; unparseable or unzoned rows
 * are unknown and never shown.
 */
export function inWindow(row: Pick<PromoRow, "startsAt" | "endsAt">, now: number): boolean {
  const start = Date.parse(row.startsAt);
  const end = Date.parse(row.endsAt);
  const zoned = (value: string) => /(?:Z|[+-]\d\d:\d\d)$/i.test(value);
  return (
    zoned(row.startsAt) &&
    zoned(row.endsAt) &&
    Number.isFinite(start) &&
    Number.isFinite(end) &&
    start <= now &&
    now < end
  );
}

/** QA, test, placeholder, lorem and dummy copy never reaches a public page. */
export function cleanCopy(text: string): boolean {
  return (
    Boolean(text.trim()) &&
    !/(?:qa|test|placeholder|lorem|dummy)/i.test(
      text.normalize("NFKC").replace(/[\u200b-\u200f\ufeff]/g, ""),
    )
  );
}

function safeFields(value: unknown): boolean {
  if (typeof value === "string") return !value.trim() || cleanCopy(value);
  if (value && typeof value === "object") return Object.values(value).every(safeFields);
  return true;
}

/** Mirrors visiblePromos(feed, now).offers for a public OffersPayload. */
export function publicPromoRows(offers: Offer[], now: number = Date.now()): PromoRow[] {
  return offers
    .filter(
      (offer) =>
        offer.audience === "public" &&
        offer.isActive === true &&
        inWindow(offer, now) &&
        cleanCopy(offer.title) &&
        safeFields([offer.title, offer.description, offer.titleTa]),
    )
    .map((offer) => ({
      id: offer.id,
      title: offer.title,
      description: offer.description || "",
      startsAt: offer.startsAt,
      endsAt: offer.endsAt,
    }));
}
