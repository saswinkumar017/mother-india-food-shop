import { describe, expect, it } from "vitest";
import { bestPrice } from "@/lib/pricing";
import { seedOffers, seedProducts } from "@/lib/seed";
import type { Offer } from "@/lib/types";

const at = new Date("2026-06-01T10:00:00+05:30");
const product = seedProducts.find((item) => item.id === "ghee-mysore-pak")!;

describe("pricing", () => {
  it("applies the same active offer to every customer", () => {
    const result = bestPrice(product, seedOffers, at);
    expect(result.offerId).toBe("festival-public");
    expect(result.pricePaise).toBe(10350);
  });

  it("never stacks offers — the lowest single offer wins", () => {
    const stacked: Offer[] = [
      { ...seedOffers[0], id: "a", percentBps: 1000, productIds: [] },
      { ...seedOffers[0], id: "b", percentBps: 2000, productIds: [] },
    ];
    const result = bestPrice(product, stacked, at);
    expect(result.offerId).toBe("b");
    expect(result.pricePaise).toBe(9200);
  });

  it("ignores offers outside their schedule", () => {
    const expired = { ...seedOffers[0], endsAt: "2020-01-02T00:00:00+05:30" };
    const result = bestPrice(product, [expired], at);
    expect(result.offerId).toBeNull();
    expect(result.pricePaise).toBe(11500);
  });
});
