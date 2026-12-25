import { afterEach, describe, expect, it, vi } from "vitest";
import { getCampaignContent, getMenuContent, getOffersContent, getShopContent } from "@/lib/public-content";

afterEach(() => {
  vi.unstubAllGlobals();
});

function jsonResponse(payload: unknown) {
  return { ok: true, json: async () => ({ payload, version: 1, updatedAt: "2026-01-01T00:00:00Z" }) };
}

describe("public content loader", () => {
  it("fetches the public menu with revalidation and keeps catalogue prices", async () => {
    const fetchMock = vi.fn().mockResolvedValue(jsonResponse({
      categories: [],
      products: [{ id: "p1", name: "Laddu", pricePaise: 8200 }],
    }));
    vi.stubGlobal("fetch", fetchMock);

    const menu = await getMenuContent();

    expect(fetchMock).toHaveBeenCalledWith("https://mother-india-api-dev.robertgill1604.workers.dev/api/v1/content/menu", { next: { revalidate: 60 } });
    expect(menu.products[0]).toEqual({ id: "p1", name: "Laddu", pricePaise: 8200 });
  });

  it("reads shop settings fresh so admin updates propagate immediately", async () => {
    const fetchMock = vi.fn().mockResolvedValue(jsonResponse({
      name: "Mother India Food Shop",
      upiId: "fresh@okaxis",
    }));
    vi.stubGlobal("fetch", fetchMock);

    const shop = await getShopContent();

    expect(fetchMock).toHaveBeenCalledWith(
      "https://mother-india-api-dev.robertgill1604.workers.dev/api/v1/content/shop",
      { cache: "no-store" },
    );
    expect(shop.upiId).toBe("fresh@okaxis");
  });

  it("returns every live offer regardless of customer", async () => {
    vi.stubGlobal("fetch", vi.fn().mockResolvedValue(jsonResponse({
      offers: [
        {
          id: "o1", title: "Festival sweetness", description: "10% off",
          startsAt: "2020-01-01T00:00:00.000Z", endsAt: "2099-12-31T23:59:59.000Z", isActive: true,
        },
        {
          id: "expired", title: "Old offer", description: "Expired",
          startsAt: "2020-01-01T00:00:00.000Z", endsAt: "2020-12-31T23:59:59.000Z", isActive: true,
        },
      ],
    })));

    const payload = await getOffersContent();
    expect(payload.offers.map((offer) => offer.id)).toEqual(["o1"]);
  });

  it("falls back to bundled public seed content when the API is unavailable", async () => {
    vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new Error("offline")));

    const [menu, shop, campaign, offers] = await Promise.all([
      getMenuContent(),
      getShopContent(),
      getCampaignContent(),
      getOffersContent(),
    ]);

    expect(menu.products.some((product) => product.name === "Ghee Mysore Pak")).toBe(true);
    expect(shop.name).toBe("Mother India Food Shop");
    // A draft seed campaign is not public content.
    expect(campaign).toBeNull();
    expect(offers.offers.length).toBeGreaterThan(0);
  });

  it("keeps an explicitly empty published campaign instead of falling back", async () => {
    vi.stubGlobal("fetch", vi.fn().mockResolvedValue(jsonResponse(null)));
    await expect(getCampaignContent()).resolves.toBeNull();
  });

  it("falls back when the API returns a non-success status", async () => {
    vi.stubGlobal("fetch", vi.fn().mockResolvedValue({ ok: false, status: 503 }));
    const shop = await getShopContent();
    expect(shop.name).toBe("Mother India Food Shop");
  });
});
