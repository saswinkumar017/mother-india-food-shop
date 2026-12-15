import { describe, expect, it } from "vitest";
import { BASE_GROUPS, BASE_MENU, buildLandingData } from "./landing-data";
import type { MenuPayload, Product } from "@/lib/types";

function product(overrides: Partial<Product> = {}): Product {
  return {
    id: "p1",
    slug: "home-murukku",
    name: "Special Home Murukku",
    nameTa: "ஸ்பெஷல் ஹோம் முறுக்கு",
    description: "",
    descriptionTa: "",
    categoryId: "c1",
    pricePaise: 12500,
    regularPricePaise: null,
    imageUrl: "",
    isAvailable: true,
    sortOrder: 0,
    tags: [],
    isFeatured: false,
    ...overrides,
  };
}

const emptyMenu: MenuPayload = { categories: [], products: [] };

describe("landing data", () => {
  it("keeps the 21-item reference counter when the live menu is empty", () => {
    const data = buildLandingData(emptyMenu);

    expect(data.products).toHaveLength(21);
    expect(data.products).toHaveLength(BASE_MENU.length);
    expect(data.groups).toHaveLength(3);
    expect(data.groups.map((group) => group.id)).toEqual(BASE_GROUPS.map((group) => group.id));
    expect(data.groups.map((group) => group.items.length)).toEqual([7, 8, 6]);
    expect(data.groups.map((group) => group.lead.refSlug)).toEqual([
      "ashoka-halwa",
      "butter-murukku",
      "rose-milk",
    ]);
    expect(data.products.every((item) => item.live === false && item.href === "/menu")).toBe(true);
  });

  it("overlays a live price and route through the reference slug aliases", () => {
    const data = buildLandingData({ categories: [], products: [product()] });
    const murukku = data.products.find((item) => item.refSlug === "butter-murukku")!;

    expect(murukku.live).toBe(true);
    expect(murukku.slug).toBe("home-murukku");
    expect(murukku.pricePaise).toBe(12500);
    expect(murukku.href).toBe("/menu/home-murukku");
    // The approved landing name stays, even though the live listing markets it differently.
    expect(murukku.name).toBe("Butter murukku");
  });

  it("keeps the reference value when no live product matches", () => {
    const data = buildLandingData({
      categories: [],
      products: [product({ slug: "badam-milk", name: "Ice Cold Badam Milk", pricePaise: 5000 })],
    });
    const badam = data.products.find((item) => item.refSlug === "badam-milk")!;
    const rasMalai = data.products.find((item) => item.refSlug === "ras-malai")!;

    expect(badam.pricePaise).toBe(5000);
    expect(badam.name).toBe("Badam milk");
    expect(rasMalai.live).toBe(false);
    expect(rasMalai.pricePaise).toBe(6000);
    expect(rasMalai.href).toBe("/menu");
  });

  it("ignores unavailable live rows and recomputes group minimums", () => {
    const data = buildLandingData({
      categories: [],
      products: [
        product({ slug: "ashoka-halwa", pricePaise: 99000 }),
        product({
          slug: "butter-murukku",
          pricePaise: 100,
          isAvailable: false,
        }),
      ],
    });
    const ashoka = data.products.find((item) => item.refSlug === "ashoka-halwa")!;
    const murukku = data.products.find((item) => item.refSlug === "butter-murukku")!;
    const snacks = data.groups.find((group) => group.id === "snacks")!;

    expect(ashoka.pricePaise).toBe(99000);
    expect(murukku.live).toBe(false);
    expect(murukku.pricePaise).toBe(12000);
    expect(snacks.minPricePaise).toBe(10000);
  });
});
