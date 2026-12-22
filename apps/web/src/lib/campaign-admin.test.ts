import { describe, expect, it } from "vitest";
import {
  blankCampaignForm,
  buildCampaignPayload,
  campaignDiscountLabel,
  campaignSlugFrom,
  formFromCampaign,
  formatShopSchedule,
  fromShopInput,
  toShopInput,
  type CampaignFormState,
} from "@/lib/campaign-admin";
import type { Campaign } from "@/lib/types";

function campaign(overrides: Partial<Campaign> = {}): Campaign {
  return {
    id: "camp-1",
    name: "Christmas at the counter",
    slug: "christmas-at-the-counter",
    status: "published",
    publishedAt: null,
    publishedBy: null,
    startsAt: "2026-12-01T00:00:00.000Z",
    endsAt: "2026-12-31T18:29:59.000Z",
    theme: { primary: "#0B3D2E", accent: "#D4AF37", surface: "#14503C", onSurface: "#FBF3E3" },
    hero: { title: "Christmas", subtitle: "Cakes", imageUrl: "/images/hero.jpg", ctaLabel: "Menu", ctaHref: "/menu" },
    sections: [],
    discountPercent: 0,
    discountProductIds: [],
    discountCategoryIds: [],
    version: 2,
    updatedAt: "2026-12-01T00:00:00.000Z",
    ...overrides,
  };
}

function validForm(overrides: Partial<CampaignFormState> = {}): CampaignFormState {
  return {
    ...formFromCampaign(campaign()),
    discountPercent: "10",
    discountScope: "all",
    ...overrides,
  };
}

describe("campaign shop-time helpers", () => {
  it("converts ISO timestamps to and from Asia/Kolkata datetime-local values", () => {
    expect(toShopInput("2026-12-01T00:00:00.000Z")).toBe("2026-12-01T05:30");
    expect(toShopInput("2026-12-31T20:00:00.000Z")).toBe("2027-01-01T01:30");
    expect(fromShopInput("2026-12-01T05:30")).toBe("2026-12-01T00:00:00.000Z");
    expect(fromShopInput("2027-01-01T01:30")).toBe("2026-12-31T20:00:00.000Z");
    expect(fromShopInput("not a date")).toBe("");
    expect(toShopInput("not a date")).toBe("");
  });

  it("formats the schedule in shop time", () => {
    const label = formatShopSchedule({ startsAt: "2026-12-01T00:00:00.000Z", endsAt: "2026-12-31T18:29:59.000Z" });
    expect(label).toContain("Dec");
    expect(label).toContain("2026");
    expect(label).toContain(" - ");
    expect(formatShopSchedule({ startsAt: "", endsAt: "" })).toBe("Schedule not set");
  });
});

describe("campaign discount helpers", () => {
  it("describes no discount, whole-menu discounts and scoped discounts", () => {
    expect(campaignDiscountLabel(campaign())).toBe("No discount");
    expect(campaignDiscountLabel(campaign({ discountPercent: 10 }))).toBe("10% off - whole menu");
    expect(campaignDiscountLabel(campaign({ discountPercent: 15, discountCategoryIds: ["cat-a", "cat-b"] }))).toBe("15% off - 2 categories");
    expect(campaignDiscountLabel(campaign({ discountPercent: 5, discountProductIds: ["p-1"] }))).toBe("5% off - 1 product");
  });

  it("derives a stable slug", () => {
    expect(campaignSlugFrom("  Festival of Sweets! ")).toBe("festival-of-sweets");
    expect(campaignSlugFrom("!!!")).toBe("");
  });
});

describe("campaign form payload", () => {
  it("builds the editable payload and drops stale scope ids", () => {
    const result = buildCampaignPayload(validForm({
      name: " New Year ",
      slug: "",
      discountPercent: "15",
      discountScope: "products",
      discountProductIds: ["p-2", "p-1", "p-2"],
      discountCategoryIds: ["cat-a"],
      sectionsText: JSON.stringify([{ type: "textBlock", title: "Hi", body: "There" }]),
    }));
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.payload.name).toBe("New Year");
    expect(result.payload.slug).toBe("new-year");
    expect(result.payload.startsAt).toBe("2026-12-01T00:00:00.000Z");
    expect(result.payload.discountPercent).toBe(15);
    expect(result.payload.discountProductIds).toEqual(["p-1", "p-2"]);
    expect(result.payload.discountCategoryIds).toEqual([]);
    expect(result.payload.sections).toHaveLength(1);
    expect(result.payload).not.toHaveProperty("status");
    expect(result.payload).not.toHaveProperty("id");
    expect(result.payload).not.toHaveProperty("version");
  });

  it("clears both scope lists when the discount is zero", () => {
    const result = buildCampaignPayload(validForm({
      discountPercent: "0",
      discountScope: "categories",
      discountCategoryIds: ["cat-a"],
    }));
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.payload.discountPercent).toBe(0);
    expect(result.payload.discountProductIds).toEqual([]);
    expect(result.payload.discountCategoryIds).toEqual([]);
  });

  it("rejects bad percentages, empty scopes, bad dates and bad JSON", () => {
    for (const percent of ["101", "-1", "10.5", "ten"]) {
      const result = buildCampaignPayload(validForm({ discountPercent: percent }));
      expect(result.ok).toBe(false);
      if (!result.ok) expect(result.error).toBe("Enter a whole-number discount between 0 and 100.");
    }
    const noProducts = buildCampaignPayload(validForm({ discountScope: "products", discountProductIds: [] }));
    expect(noProducts).toEqual({ ok: false, error: "Choose at least one product for the discount, or apply it to the whole menu." });
    const noCategories = buildCampaignPayload(validForm({ discountScope: "categories", discountCategoryIds: [] }));
    expect(noCategories).toEqual({ ok: false, error: "Choose at least one category for the discount, or apply it to the whole menu." });
    const backwards = buildCampaignPayload(validForm({ startsLocal: "2026-12-31T10:00", endsLocal: "2026-12-01T10:00" }));
    expect(backwards).toEqual({ ok: false, error: "The end date must be after the start date." });
    const badJson = buildCampaignPayload(validForm({ sectionsText: "{not json" }));
    expect(badJson.ok).toBe(false);
    const notList = buildCampaignPayload(validForm({ sectionsText: "{\"type\":\"banner\"}" }));
    expect(notList).toEqual({ ok: false, error: "Sections must be a JSON list." });
  });

  it("starts a blank campaign in shop time and keeps the default palette", () => {
    const blank = blankCampaignForm(new Date("2026-12-10T00:00:00.000Z"));
    expect(blank.startsLocal).toBe("2026-12-10T05:30");
    expect(blank.endsLocal).toBe("2027-01-09T05:30");
    expect(blank.theme.primary).toBe("#7e1d2d");
    expect(blank.discountPercent).toBe("");
    expect(blank.sectionsText).toBe("[]");
  });
});
