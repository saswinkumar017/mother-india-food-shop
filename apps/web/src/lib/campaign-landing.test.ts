import { describe, expect, it } from "vitest";
import { landingCampaignView } from "./campaign-landing";
import type { Campaign } from "./types";

const NOW = Date.parse("2026-12-31T10:00:00Z");

function campaign(overrides: Partial<Campaign> = {}): Campaign {
  return {
    id: "cmp_1",
    name: "New Year 2027",
    slug: "new-year-2027",
    status: "published",
    publishedAt: "2026-12-30T00:00:00Z",
    publishedBy: "admin",
    startsAt: "2026-12-30T18:30:00Z",
    endsAt: "2027-01-02T18:29:00Z",
    theme: { primary: "#7e1d2d", accent: "#d99a1e", surface: "#fbf3e3", onSurface: "#2a1a13" },
    hero: {
      title: "Vanakkam, Woraiyur!",
      subtitle: "Sweet beginnings at Woraiyur.",
      imageUrl: "/images/banquet-clean.webp",
      ctaLabel: "Explore menu",
      ctaHref: "/menu",
    },
    sections: [],
    discountPercent: 0,
    discountProductIds: [],
    discountCategoryIds: [],
    version: 1,
    updatedAt: "2026-12-30T00:00:00Z",
    ...overrides,
  };
}

describe("landingCampaignView", () => {
  it("returns null without a live published campaign", () => {
    expect(landingCampaignView(null, NOW)).toBeNull();
    expect(landingCampaignView(campaign({ status: "draft" }), NOW)).toBeNull();
    expect(landingCampaignView(campaign({ startsAt: "2027-01-01T00:00:00Z" }), NOW)).toBeNull();
    expect(landingCampaignView(campaign({ endsAt: "2026-12-30T00:00:00Z" }), NOW)).toBeNull();
  });

  it("derives the New Year badge, bar copy and celebration effect", () => {
    const view = landingCampaignView(campaign({ discountPercent: 10 }), NOW);
    expect(view).not.toBeNull();
    expect(view?.badge).toBe("New Year 2027");
    expect(view?.celebration).toBe("new-year");
    expect(view?.barText).toContain("10% off selected items");
    expect(view?.barText).toContain("Sweet beginnings at Woraiyur.");
    expect(view?.theme.primary).toBe("#7e1d2d");
  });

  it("keeps generic festival campaigns non-celebratory and uses their own name", () => {
    const view = landingCampaignView(
      campaign({ name: "Pongal counter", slug: "pongal", hero: { ...campaign().hero, title: "Pongal" } }),
      NOW,
    );
    expect(view?.badge).toBe("Pongal counter");
    expect(view?.celebration).toBe("festive");
  });
});
