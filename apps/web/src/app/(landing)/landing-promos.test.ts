import { describe, expect, it } from "vitest";
import type { Offer } from "@/lib/types";
import { cleanCopy, inWindow, publicPromoRows } from "./landing-promos";

const NOW = Date.parse("2026-12-14T12:00:00.000Z");

function offer(overrides: Partial<Offer> = {}): Offer {
  return {
    id: "o1",
    title: "Festival sweetness",
    titleTa: "பண்டிகை இனிப்பு",
    description: "10% off our sweet counter.",
    kind: "percent",
    percentBps: 1000,
    flatOffPaise: null,
    productIds: [],
    startsAt: "2026-12-01T00:00:00.000Z",
    endsAt: "2026-12-31T23:59:59.000Z",
    isActive: true,
    bannerImageUrl: "",
    sortOrder: 0,
    ...overrides,
  };
}

describe("promo windows", () => {
  it("requires zoned bounds and a half-open window", () => {
    expect(inWindow(offer(), NOW)).toBe(true);
    expect(inWindow(offer({ startsAt: "2026-12-14T12:00:00.000Z" }), NOW)).toBe(true);
    expect(inWindow(offer({ endsAt: "2026-12-14T12:00:00.000Z" }), NOW)).toBe(false);
    expect(inWindow(offer({ startsAt: "2026-12-15T00:00:00.000Z" }), NOW)).toBe(false);
    expect(inWindow(offer({ startsAt: "2026-12-01T00:00:00" }), NOW)).toBe(false);
    expect(inWindow(offer({ endsAt: "not-a-date" }), NOW)).toBe(false);
  });

  it("rejects QA and placeholder copy", () => {
    expect(cleanCopy("Festival sweetness")).toBe(true);
    expect(cleanCopy("QA Winter Test")).toBe(false);
    expect(cleanCopy("QA winter headline")).toBe(false);
    expect(cleanCopy("placeholder offer")).toBe(false);
    expect(cleanCopy("Lorem ipsum")).toBe(false);
    expect(cleanCopy("dummy")).toBe(false);
    expect(cleanCopy("   ")).toBe(false);
  });

  it("shows only active, in-window rows with clean copy", () => {
    const rows = publicPromoRows(
      [
        offer(),
        offer({ id: "public", title: "Festival sweets" }),
        offer({ id: "inactive", isActive: false }),
        offer({ id: "expired", endsAt: "2026-12-01T00:00:00.000Z" }),
        offer({ id: "future", startsAt: "2027-01-01T00:00:00.000Z" }),
        offer({ id: "qa", title: "QA Winter Test" }),
      ],
      NOW,
    );

    expect(rows).toEqual([
      {
        id: "o1",
        title: "Festival sweetness",
        description: "10% off our sweet counter.",
        startsAt: "2026-12-01T00:00:00.000Z",
        endsAt: "2026-12-31T23:59:59.000Z",
      },
      {
        id: "public",
        title: "Festival sweets",
        description: "10% off our sweet counter.",
        startsAt: "2026-12-01T00:00:00.000Z",
        endsAt: "2026-12-31T23:59:59.000Z",
      },
    ]);
  });

  it("carries a missing description as an empty string", () => {
    const [row] = publicPromoRows([offer({ description: "" })], NOW);
    expect(row.description).toBe("");
  });
});
