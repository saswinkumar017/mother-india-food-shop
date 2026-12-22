import { cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { SettingsPanel } from "@/components/admin/settings-panel";
import type { ShopSettings } from "@/lib/types";

const mocks = vi.hoisted(() => ({
  api: vi.fn(),
}));

vi.mock("@/components/session-provider", () => ({
  useSession: () => ({ api: mocks.api }),
}));

const settings: ShopSettings = {
  name: "Mother India Food Shop",
  phone: "+91 86678 34495",
  address: "Woraiyur, Tiruchirappalli, Tamil Nadu 620003",
  hours: "Daily, 8:00 AM - 9:00 PM",
  mapUrl: "https://maps.google.com/?q=Mother+India+Food+Shop",
  appDownloadUrl: "/app",
  whatsappNumber: "8667834495",
  upiId: "shop@okaxis",
  defaultTheme: { primary: "#7e1d2d", accent: "#d99a1e", surface: "#fbf3e3", onSurface: "#2a1a13" },
};

function jsonResponse(body: unknown, status = 200) {
  return {
    ok: status >= 200 && status < 300,
    status,
    json: async () => body,
  } as Response;
}

function patchCall() {
  return mocks.api.mock.calls.find(
    ([path, init]) => path === "/admin/settings/shop" && (init as RequestInit | undefined)?.method === "PATCH",
  );
}

beforeEach(() => {
  mocks.api.mockReset();
  mocks.api.mockImplementation(async (path: string, init?: RequestInit) => {
    if (path === "/admin/settings" && !init?.method) return jsonResponse(settings);
    if (path === "/admin/settings/shop" && init?.method === "PATCH") {
      const body = JSON.parse(String(init.body)) as ShopSettings;
      return jsonResponse({ settings: body });
    }
    return jsonResponse({ error: "not_found" }, 404);
  });
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

describe("SettingsPanel", () => {
  it("shows only the six customer-facing shop fields in aligned groups", async () => {
    render(<SettingsPanel />);
    const nameInput = await screen.findByLabelText("Shop name");
    expect(nameInput).toHaveValue(settings.name);

    for (const label of [
      "Shop name",
      "Phone number",
      "WhatsApp number",
      "Address",
      "Opening hours",
      "UPI ID (optional)",
    ]) {
      expect(screen.getByLabelText(label)).toBeTruthy();
    }
    expect(screen.queryByLabelText("Map URL")).toBeNull();
    expect(screen.queryByLabelText("App download URL")).toBeNull();
    expect(screen.getByRole("heading", { name: "Shop details" })).toBeTruthy();
    expect(screen.getByRole("heading", { name: "Visit & payment" })).toBeTruthy();
  });

  it("validates required fields and the UPI ID before saving", async () => {
    render(<SettingsPanel />);
    const nameInput = await screen.findByLabelText("Shop name");

    fireEvent.change(nameInput, { target: { value: "   " } });
    fireEvent.click(screen.getByRole("button", { name: "Save settings" }));
    expect(await screen.findByRole("alert")).toHaveTextContent(
      "Shop name, phone number, WhatsApp number, address and opening hours are required.",
    );
    expect(patchCall()).toBeUndefined();

    fireEvent.change(nameInput, { target: { value: "Mother India Food Shop" } });
    fireEvent.change(screen.getByLabelText("UPI ID (optional)"), { target: { value: "not-a-vpa" } });
    fireEvent.click(screen.getByRole("button", { name: "Save settings" }));
    await waitFor(() =>
      expect(screen.getByRole("alert")).toHaveTextContent("Enter a UPI ID like name@bank (one @)."),
    );
    expect(patchCall()).toBeUndefined();
  });

  it("saves trimmed fields and keeps hidden settings intact", async () => {
    render(<SettingsPanel />);
    const nameInput = await screen.findByLabelText("Shop name");

    fireEvent.change(nameInput, { target: { value: "  Mother India Foods  " } });
    fireEvent.change(screen.getByLabelText("Phone number"), { target: { value: " +91 86678 34495 " } });
    fireEvent.change(screen.getByLabelText("WhatsApp number"), { target: { value: " 8667834495 " } });
    fireEvent.change(screen.getByLabelText("Address"), { target: { value: " 12 Main Road, Tiruchirappalli " } });
    fireEvent.change(screen.getByLabelText("Opening hours"), { target: { value: " Daily, 8:00 AM - 9:00 PM " } });
    fireEvent.change(screen.getByLabelText("UPI ID (optional)"), { target: { value: " shop@okaxis " } });
    fireEvent.click(screen.getByRole("button", { name: "Save settings" }));

    await waitFor(() => expect(patchCall()).toBeTruthy());
    const body = JSON.parse(String((patchCall()![1] as RequestInit).body)) as ShopSettings;
    expect(body.name).toBe("Mother India Foods");
    expect(body.phone).toBe("+91 86678 34495");
    expect(body.whatsappNumber).toBe("8667834495");
    expect(body.address).toBe("12 Main Road, Tiruchirappalli");
    expect(body.hours).toBe("Daily, 8:00 AM - 9:00 PM");
    expect(body.upiId).toBe("shop@okaxis");
    expect(body.mapUrl).toBe(settings.mapUrl);
    expect(body.appDownloadUrl).toBe(settings.appDownloadUrl);
    expect(body.defaultTheme).toEqual(settings.defaultTheme);

    expect(await screen.findByRole("status")).toHaveTextContent("Settings saved.");
    expect(screen.getByLabelText("Shop name")).toHaveValue("Mother India Foods");
  });

  it("surfaces a server error and keeps what the admin typed", async () => {
    render(<SettingsPanel />);
    const nameInput = await screen.findByLabelText("Shop name");
    fireEvent.change(nameInput, { target: { value: "Mother India Foods" } });
    mocks.api.mockImplementation(async (path: string, init?: RequestInit) => {
      if (path === "/admin/settings" && !init?.method) return jsonResponse(settings);
      return jsonResponse({ error: "server_error" }, 500);
    });

    fireEvent.click(screen.getByRole("button", { name: "Save settings" }));
    expect(await screen.findByRole("alert")).toHaveTextContent("Could not save settings.");
    expect(screen.getByLabelText("Shop name")).toHaveValue("Mother India Foods");
    await waitFor(() => expect(screen.getByRole("button", { name: "Save settings" })).toBeEnabled());
  });
});
