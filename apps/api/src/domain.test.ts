import { describe, expect, it } from "vitest";
import {
  bestPrice,
  calculateSettlement,
  deriveBalance,
  oldestUnpaidAt,
  settlementDiscount,
  type LedgerEntry,
  type Offer,
  type Product,
} from "./domain";

const product: Product = {
  id: "p-laddu",
  slug: "laddu",
  name: "Laddu",
  nameTa: "",
  description: "",
  descriptionTa: "",
  categoryId: "cat-sweets",
  pricePaise: 12000,
  regularPricePaise: 11000,
  imageUrl: "",
  isAvailable: true,
  sortOrder: 1,
  tags: [],
  isFeatured: true,
};

function offer(overrides: Partial<Offer> = {}): Offer {
  return {
    id: "o-test",
    title: "Test",
    titleTa: "",
    description: "",
    audience: "public",
    kind: "percent",
    percentBps: 1000,
    flatOffPaise: null,
    productIds: [],
    startsAt: 1_000,
    endsAt: 9_000,
    isActive: true,
    bannerImageUrl: "",
    sortOrder: 0,
    ...overrides,
  };
}

function entry(overrides: Partial<LedgerEntry> = {}): LedgerEntry {
  return {
    id: "lgr-1",
    userId: "dev-regular-a",
    type: "charge",
    orderId: "ord-1",
    chargePaise: 200009,
    discountPaise: 0,
    paidPaise: 0,
    balanceAfterPaise: 200009,
    method: null,
    note: "",
    createdBy: "dev-admin",
    createdByDevice: "web",
    createdAt: 1_000,
    ...overrides,
  };
}

describe("domain", () => {
  it("floors settlement discount and never discounts a partial payment", () => {
    expect(settlementDiscount(150009, 1000)).toBe(15000);
    expect(settlementDiscount(200009, 1000)).toBe(20000);
    expect(calculateSettlement(150009, 1000, "full")).toEqual({
      discountPaise: 15000,
      paidPaise: 135009,
      balanceAfterPaise: 0,
    });
    expect(calculateSettlement(150009, 1000, "partial", 50000)).toEqual({
      discountPaise: 0,
      paidPaise: 50000,
      balanceAfterPaise: 100009,
    });
    expect(() => calculateSettlement(0, 1000, "full")).toThrow("balance_already_zero");
    expect(() => calculateSettlement(1000, 1000, "partial", 1000)).toThrow("invalid_partial_amount");
  });

  it("uses one eligible offer at server time and hides regular offers from guests", () => {
    const active = offer({ id: "o-active", percentBps: 1000 });
    const expired = offer({ id: "o-expired", percentBps: 5000, endsAt: 2_000 });
    const member = offer({ id: "o-member", audience: "regular", kind: "flat", percentBps: null, flatOffPaise: 5000 });
    const offers = [active, expired, member];
    expect(bestPrice(product, offers, { isRegular: false }, 3_000)).toEqual({
      pricePaise: 10800,
      offerId: "o-active",
    });
    expect(bestPrice(product, offers, { isRegular: true }, 3_000)).toEqual({
      pricePaise: 6000,
      offerId: "o-member",
    });
    expect(bestPrice(product, offers, { isRegular: false }, 1_500)).toEqual({
      pricePaise: 6000,
      offerId: "o-expired",
    });
    expect(bestPrice(product, offers, { isRegular: false }, 2_500)).toEqual({
      pricePaise: 10800,
      offerId: "o-active",
    });
  });

  it("derives balance and tracks the oldest unpaid charge after a partial payment", () => {
    const first = entry({ id: "lgr-1", createdAt: 1_000 });
    const second = entry({ id: "lgr-2", createdAt: 2_000, chargePaise: 10_000, orderId: "ord-2" });
    const payment = entry({
      id: "lgr-3",
      type: "settlement",
      createdAt: 3_000,
      chargePaise: 0,
      paidPaise: 5_000,
      orderId: null,
    });
    expect(deriveBalance([first, second, payment])).toBe(205009);
    expect(oldestUnpaidAt([first, second, payment])).toBe(1_000);
    const clear = entry({
      id: "lgr-4",
      type: "settlement",
      createdAt: 4_000,
      chargePaise: 0,
      discountPaise: 0,
      paidPaise: 205009,
      balanceAfterPaise: 0,
      orderId: null,
    });
    expect(deriveBalance([first, second, payment, clear])).toBe(0);
    expect(oldestUnpaidAt([first, second, payment, clear])).toBeNull();
  });
});
