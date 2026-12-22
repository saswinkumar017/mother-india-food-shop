import { describe, expect, it } from "vitest";
import {
  bestPrice,
  campaignDiscountedPrice,
  campaignDiscountApplies,
  isActiveAt,
  isCampaignLiveAt,
  type CampaignDiscount,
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
  imageUrl: "",
  isAvailable: true,
  availability: "available",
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

describe("domain", () => {
  it("applies one active offer to every customer at server time", () => {
    const active = offer({ id: "o-active", percentBps: 1000 });
    const expired = offer({ id: "o-expired", percentBps: 5000, endsAt: 2_000 });
    const inactive = offer({ id: "o-off", flatOffPaise: 5000, isActive: false });
    const offers = [active, expired, inactive];
    expect(isActiveAt(active, 3_000)).toBe(true);
    expect(isActiveAt(expired, 3_000)).toBe(false);
    expect(bestPrice(product, offers, 3_000)).toEqual({
      pricePaise: 10800,
      offerId: "o-active",
      campaignId: null,
    });
    expect(bestPrice(product, offers, 1_500)).toEqual({
      pricePaise: 6000,
      offerId: "o-expired",
      campaignId: null,
    });
    expect(bestPrice(product, offers, 9_500)).toEqual({
      pricePaise: 12000,
      offerId: null,
      campaignId: null,
    });
  });

  it("never stacks offers and picks the lowest resulting price", () => {
    const tenPercent = offer({ id: "o-percent", percentBps: 1000 });
    const flat = offer({ id: "o-flat", kind: "flat", percentBps: null, flatOffPaise: 3000 });
    const otherProduct = offer({ id: "o-other", flatOffPaise: 9000, productIds: ["p-other"] });
    expect(bestPrice(product, [tenPercent, flat, otherProduct], 3_000)).toEqual({
      pricePaise: 9000,
      offerId: "o-flat",
      campaignId: null,
    });
  });
});

function campaignDiscount(overrides: Partial<CampaignDiscount> = {}): CampaignDiscount {
  return {
    id: "cmp-christmas",
    discountPercent: 10,
    discountProductIds: [],
    discountCategoryIds: [],
    ...overrides,
  };
}

describe("campaign discount pricing", () => {
  it("uses half-open live windows so the end instant is already over", () => {
    const window = { startsAt: 1_000, endsAt: 2_000 };
    expect(isCampaignLiveAt(window, 999)).toBe(false);
    expect(isCampaignLiveAt(window, 1_000)).toBe(true);
    expect(isCampaignLiveAt(window, 1_999)).toBe(true);
    expect(isCampaignLiveAt(window, 2_000)).toBe(false);
  });

  it("floors percentage discounts on integer paise", () => {
    expect(campaignDiscountedPrice(12_000, 5)).toBe(11_400);
    expect(campaignDiscountedPrice(12_000, 10)).toBe(10_800);
    expect(campaignDiscountedPrice(12_000, 15)).toBe(10_200);
    // 999 paise at 5% floors the 49.95 paise discount to 49.
    expect(campaignDiscountedPrice(999, 5)).toBe(950);
    expect(campaignDiscountedPrice(12_000, 0)).toBe(12_000);
    expect(campaignDiscountedPrice(12_000, 100)).toBe(0);
  });

  it("scopes discounts to selected products, categories, or the whole menu", () => {
    expect(campaignDiscountApplies(product, campaignDiscount())).toBe(true);
    expect(
      campaignDiscountApplies(product, campaignDiscount({ discountProductIds: ["p-laddu"] })),
    ).toBe(true);
    expect(
      campaignDiscountApplies(product, campaignDiscount({ discountProductIds: ["p-other"] })),
    ).toBe(false);
    expect(
      campaignDiscountApplies(product, campaignDiscount({ discountCategoryIds: ["cat-sweets"] })),
    ).toBe(true);
    expect(
      campaignDiscountApplies(product, campaignDiscount({ discountCategoryIds: ["cat-snacks"] })),
    ).toBe(false);
    // An explicit scope must match; only an empty scope means "everything".
    expect(
      campaignDiscountApplies(
        product,
        campaignDiscount({ discountProductIds: ["p-other"], discountCategoryIds: ["cat-snacks"] }),
      ),
    ).toBe(false);
    expect(campaignDiscountApplies(product, campaignDiscount({ discountPercent: 0 }))).toBe(false);
  });

  it("applies a campaign discount when it beats the base price", () => {
    expect(bestPrice(product, [], 3_000, campaignDiscount())).toEqual({
      pricePaise: 10_800,
      offerId: null,
      campaignId: "cmp-christmas",
    });
  });

  it("keeps the cheaper offer and never stacks the campaign on top", () => {
    const tenPercentOffer = offer({ id: "o-percent", percentBps: 1000 });
    const campaign = campaignDiscount({ discountPercent: 15 });
    expect(bestPrice(product, [tenPercentOffer], 3_000, campaign)).toEqual({
      pricePaise: 10_200,
      offerId: null,
      campaignId: "cmp-christmas",
    });
    expect(bestPrice(product, [tenPercentOffer], 3_000, campaignDiscount({ discountPercent: 5 }))).toEqual({
      pricePaise: 10_800,
      offerId: "o-percent",
      campaignId: null,
    });
  });

  it("keeps the offer on an exact tie so overlap stays deterministic", () => {
    const tenPercentOffer = offer({ id: "o-percent", percentBps: 1000 });
    expect(bestPrice(product, [tenPercentOffer], 3_000, campaignDiscount({ discountPercent: 10 }))).toEqual({
      pricePaise: 10_800,
      offerId: "o-percent",
      campaignId: null,
    });
  });

  it("ignores a campaign discount for products outside its scope", () => {
    const campaign = campaignDiscount({ discountProductIds: ["p-other"] });
    expect(bestPrice(product, [], 3_000, campaign)).toEqual({
      pricePaise: 12_000,
      offerId: null,
      campaignId: null,
    });
  });
});
