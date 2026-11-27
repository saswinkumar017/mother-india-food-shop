import { describe, expect, it } from "vitest";
import { bestPrice, eligibleOffers, productPrice } from "@/lib/pricing";
import { seedOffers, seedProducts } from "@/lib/seed";
import type { Offer } from "@/lib/types";

const at = new Date("2026-06-01T10:00:00+05:30");
const product = seedProducts.find((item) => item.id === "wheat-halwa")!;

describe("pricing", () => {
  it("gives guests the base price", () => {
    expect(productPrice(product, { isRegular: false })).toBe(10000);
  });

  it("gives regulars the lower member price", () => {
    expect(productPrice(product, { isRegular: true })).toBe(9000);
  });

  it("hides member-only offers from guests", () => {
    const offers = eligibleOffers(seedOffers, { isRegular: false }, at);
    expect(offers.every((offer) => offer.audience === "public")).toBe(true);
  });

  it("never stacks offers — the lowest single offer wins", () => {
    const stacked: Offer[] = [
      { ...seedOffers[0], id: "a", percentBps: 1000, productIds: [] },
      { ...seedOffers[0], id: "b", percentBps: 2000, productIds: [] },
    ];
    const result = bestPrice(product, stacked, { isRegular: false }, at);
    expect(result.offerId).toBe("b");
    expect(result.pricePaise).toBe(8000);
  });

  it("lets a member-only offer apply for a regular only", () => {
    const member = seedOffers.find((offer) => offer.audience === "regular")!;
    const guest = bestPrice(product, [member], { isRegular: false }, at);
    const regular = bestPrice(product, [member], { isRegular: true }, at);
    expect(guest.offerId).toBeNull();
    expect(regular.pricePaise).toBeLessThan(9000);
  });
});
