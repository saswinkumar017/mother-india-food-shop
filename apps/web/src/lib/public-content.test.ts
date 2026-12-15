import { afterEach, describe, expect, it, vi } from "vitest";
import { getCampaignContent, getMenuContent, getShopContent } from "@/lib/public-content";

afterEach(() => {
  vi.unstubAllGlobals();
});

function jsonResponse(payload: unknown) {
  return { ok: true, json: async () => ({ payload, version: 1, updatedAt: "2026-01-01T00:00:00Z" }) };
}

describe("public content loader", () => {
  it("fetches the public menu with revalidation and strips member prices", async () => {
    const fetchMock = vi.fn().mockResolvedValue(jsonResponse({
      categories: [],
      products: [{ id: "p1", name: "Laddu", regularPricePaise: 8200 }],
    }));
    vi.stubGlobal("fetch", fetchMock);

    const menu = await getMenuContent();

    expect(fetchMock).toHaveBeenCalledWith("http://127.0.0.1:8787/api/v1/content/menu", { next: { revalidate: 60 } });
    expect(menu.products[0].regularPricePaise).toBeNull();
  });

  it("falls back to bundled public seed content when the API is unavailable", async () => {
    vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new Error("offline")));

    const [menu, shop, campaign] = await Promise.all([getMenuContent(), getShopContent(), getCampaignContent()]);

    expect(menu.products.some((product) => product.name === "Ghee Mysore Pak")).toBe(true);
    expect(menu.products.every((product) => product.regularPricePaise === null)).toBe(true);
    expect(shop.name).toBe("Mother India Food Shop");
    // A draft seed campaign is not public content.
    expect(campaign).toBeNull();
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
