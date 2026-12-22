import { cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { CampaignsPanel } from "@/components/admin/campaigns-panel";
import type { Campaign } from "@/lib/types";

const mocks = vi.hoisted(() => ({
  api: vi.fn(),
}));

vi.mock("@/components/session-provider", () => ({
  useSession: () => ({ api: mocks.api }),
}));

const campaigns: Campaign[] = [
  {
    id: "camp-christmas",
    name: "Christmas at the counter",
    slug: "christmas-at-the-counter",
    status: "published",
    publishedAt: "2026-12-01T00:00:00.000Z",
    publishedBy: "u-admin",
    startsAt: "2026-12-01T00:00:00.000Z",
    endsAt: "2026-12-31T18:29:59.000Z",
    theme: { primary: "#0B3D2E", accent: "#D4AF37", surface: "#14503C", onSurface: "#FBF3E3" },
    hero: { title: "Christmas at the counter", subtitle: "Cakes, cookies and gift boxes", imageUrl: "/images/hero.jpg", ctaLabel: "See the menu", ctaHref: "/menu" },
    sections: [{ type: "textBlock", title: "Warm", body: "Baked daily" }],
    discountPercent: 10,
    discountProductIds: [],
    discountCategoryIds: ["cat-bakery"],
    version: 3,
    updatedAt: "2026-12-01T00:00:00.000Z",
  },
  {
    id: "camp-new-year",
    name: "New Year",
    slug: "new-year",
    status: "draft",
    publishedAt: null,
    publishedBy: null,
    startsAt: "2026-12-28T00:00:00.000Z",
    endsAt: "2027-01-05T18:29:59.000Z",
    theme: { primary: "#7e1d2d", accent: "#d99a1e", surface: "#fbf3e3", onSurface: "#2a1a13" },
    hero: { title: "New Year", subtitle: "", imageUrl: "", ctaLabel: "Menu", ctaHref: "/menu" },
    sections: [],
    discountPercent: 0,
    discountProductIds: [],
    discountCategoryIds: [],
    version: 1,
    updatedAt: "2026-12-02T00:00:00.000Z",
  },
];

const catalog = {
  categories: [{ id: "cat-bakery", name: "Bakery" }],
  products: [
    { id: "sweet-bread-320", name: "Sweet Bread 320 g" },
    { id: "butter-rusk", name: "Butter Rusk" },
  ],
};

function jsonResponse(body: unknown, status = 200) {
  return {
    ok: status >= 200 && status < 300,
    status,
    json: async () => body,
  } as Response;
}

function bodyOf(call: unknown[]): Record<string, unknown> {
  const init = call[1] as RequestInit | undefined;
  return JSON.parse(String(init?.body ?? "{}")) as Record<string, unknown>;
}

beforeEach(() => {
  mocks.api.mockReset();
  let list = campaigns;
  mocks.api.mockImplementation(async (path: string, init?: RequestInit) => {
    if (path === "/admin/campaigns" && !init?.method) return jsonResponse({ campaigns: list });
    if (path === "/catalog") return jsonResponse(catalog);
    if (path === "/admin/campaigns" && init?.method === "POST") {
      const body = JSON.parse(String(init.body)) as Record<string, unknown>;
      const created: Campaign = {
        ...campaigns[1],
        ...(body as Partial<Campaign>),
        id: "camp-created",
        status: (body.status as Campaign["status"]) ?? "draft",
      };
      list = [...campaigns, created];
      return jsonResponse({ item: created }, 201);
    }
    if (path.startsWith("/admin/campaigns/") && init?.method === "PATCH") {
      return jsonResponse({ item: campaigns[0] });
    }
    if (path.startsWith("/admin/campaigns/") && init?.method === "POST") {
      return jsonResponse({ item: campaigns[0] });
    }
    return jsonResponse({ error: "not_found" }, 404);
  });
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

describe("CampaignsPanel", () => {
  it("lists campaigns with shop-time schedule, discount and lifecycle controls", async () => {
    render(<CampaignsPanel />);
    expect(await screen.findByText("Christmas at the counter")).toBeTruthy();
    expect(screen.getByText("10% off - 1 category")).toBeTruthy();
    expect(screen.getByTestId("campaign-row-camp-christmas").textContent).toContain("Live");
    expect(screen.getByTestId("campaign-row-camp-new-year").textContent).toContain("Draft");
    expect(screen.getByTestId("campaign-row-camp-christmas").textContent).toContain("Dec");
    expect(screen.getAllByRole("button", { name: "Reset" })).toHaveLength(1);
  });

  it("edits a scoped campaign discount and sends only editable fields", async () => {
    render(<CampaignsPanel />);
    await screen.findByText("Christmas at the counter");
    fireEvent.click(screen.getAllByRole("button", { name: "Edit" })[0]);

    const percent = screen.getByLabelText("Percent off") as HTMLInputElement;
    expect(percent.value).toBe("10");
    fireEvent.change(percent, { target: { value: "12" } });
    fireEvent.change(screen.getByLabelText("Applies to"), { target: { value: "products" } });
    await waitFor(() => expect(screen.getAllByText("Sweet Bread 320 g").length).toBeGreaterThan(0));
    fireEvent.click(screen.getByLabelText("Sweet Bread 320 g"));
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));

    await waitFor(() => {
      const patch = mocks.api.mock.calls.find(([path, init]) => path === "/admin/campaigns/camp-christmas" && (init as RequestInit)?.method === "PATCH");
      expect(patch).toBeTruthy();
      const body = bodyOf(patch!);
      expect(body.discountPercent).toBe(12);
      expect(body.discountProductIds).toEqual(["sweet-bread-320"]);
      expect(body.discountCategoryIds).toEqual([]);
      expect(body).not.toHaveProperty("id");
      expect(body).not.toHaveProperty("status");
      expect(body).not.toHaveProperty("version");
      expect(body.startsAt).toBe("2026-12-01T00:00:00.000Z");
    });
    expect(await screen.findByRole("status")).toHaveProperty("textContent", "Campaign saved.");
  });

  it("shows a validation error instead of saving an invalid campaign", async () => {
    render(<CampaignsPanel />);
    await screen.findByText("Christmas at the counter");
    fireEvent.click(screen.getAllByRole("button", { name: "Edit" })[0]);
    fireEvent.change(screen.getByLabelText("Percent off"), { target: { value: "101" } });
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));
    expect(await screen.findByRole("alert")).toHaveProperty("textContent", "Enter a whole-number discount between 0 and 100.");
    expect(mocks.api.mock.calls.some(([path, init]) => path === "/admin/campaigns/camp-christmas" && (init as RequestInit)?.method === "PATCH")).toBe(false);
  });

  it("creates a draft with a generated slug, then publishes a draft", async () => {
    render(<CampaignsPanel />);
    await screen.findByText("Christmas at the counter");
    fireEvent.click(screen.getByRole("button", { name: "New campaign" }));
    fireEvent.change(screen.getByLabelText("Campaign name"), { target: { value: "Pongal Specials" } });
    fireEvent.change(screen.getByLabelText("Headline"), { target: { value: "Pongal at the counter" } });
    fireEvent.click(screen.getByRole("button", { name: "Save draft" }));

    await waitFor(() => {
      const post = mocks.api.mock.calls.find(([path, init]) => path === "/admin/campaigns" && (init as RequestInit)?.method === "POST");
      expect(post).toBeTruthy();
      const body = bodyOf(post!);
      expect(body.name).toBe("Pongal Specials");
      expect(body.slug).toBe("pongal-specials");
      expect(body.status).toBe("draft");
      expect(body.discountPercent).toBe(0);
      expect(body.discountProductIds).toEqual([]);
      expect(body.discountCategoryIds).toEqual([]);
    });

    const createdRow = await screen.findByTestId("campaign-row-camp-created");
    fireEvent.click(within(createdRow).getByRole("button", { name: "Publish" }));
    await waitFor(() => {
      const action = mocks.api.mock.calls.find(([path, init]) => String(path).endsWith("/publish") && (init as RequestInit)?.method === "POST");
      expect(action).toBeTruthy();
    });
    expect(await screen.findByRole("status")).toHaveProperty("textContent", "Campaign published.");
  });

  it("creates and publishes in one action when requested", async () => {
    render(<CampaignsPanel />);
    await screen.findByText("Christmas at the counter");
    fireEvent.click(screen.getByRole("button", { name: "New campaign" }));
    fireEvent.change(screen.getByLabelText("Campaign name"), { target: { value: "Diwali" } });
    fireEvent.change(screen.getByLabelText("Headline"), { target: { value: "Lights and sweets" } });
    fireEvent.click(screen.getByRole("button", { name: "Create & publish" }));
    await waitFor(() => {
      const post = mocks.api.mock.calls.find(([path, init]) => path === "/admin/campaigns" && (init as RequestInit)?.method === "POST");
      expect(post).toBeTruthy();
      expect(bodyOf(post!).status).toBe("published");
    });
    expect(await screen.findByRole("status")).toHaveProperty("textContent", "Campaign created and published.");
  });

  it("unpublishes and resets a live campaign after confirmation", async () => {
    vi.spyOn(window, "confirm").mockReturnValue(true);
    render(<CampaignsPanel />);
    await screen.findByText("Christmas at the counter");
    fireEvent.click(screen.getByRole("button", { name: "Unpublish" }));
    await waitFor(() => expect(mocks.api.mock.calls.some(([path]) => path === "/admin/campaigns/camp-christmas/unpublish")).toBe(true));

    fireEvent.click(screen.getByRole("button", { name: "Reset" }));
    await waitFor(() => expect(mocks.api.mock.calls.some(([path]) => path === "/admin/campaigns/camp-christmas/reset")).toBe(true));
    expect(await screen.findByRole("status")).toHaveProperty("textContent", "Campaign reset to draft with no discount.");
  });

  it("surfaces a server error without closing the form", async () => {
    render(<CampaignsPanel />);
    await screen.findByText("Christmas at the counter");
    mocks.api.mockImplementation(async (path: string, init?: RequestInit) => {
      if (path === "/admin/campaigns" && !init?.method) return jsonResponse({ campaigns });
      if (path === "/catalog") return jsonResponse(catalog);
      return jsonResponse({ error: "validation_error", message: "End date must be after the start date" }, 400);
    });
    fireEvent.click(screen.getAllByRole("button", { name: "Edit" })[0]);
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));
    expect(await screen.findByRole("alert")).toHaveProperty("textContent", "End date must be after the start date");
    expect(screen.getByRole("button", { name: "Save changes" })).toBeTruthy();
  });
});
