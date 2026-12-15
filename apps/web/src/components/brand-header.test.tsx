import { fireEvent, render, screen } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { BrandHeader } from "./brand-header";

const session = vi.hoisted(() => ({
  value: {
    role: "admin" as "guest" | "regular" | "admin",
    name: "Owner",
    ready: true,
    signOutUser: vi.fn(async () => undefined),
  },
}));

const route = vi.hoisted(() => ({ value: "/account" }));

vi.mock("@/components/session-provider", () => ({ useSession: () => session.value }));
vi.mock("next/navigation", () => ({ usePathname: () => route.value }));

beforeEach(() => {
  session.value = { role: "admin", name: "Owner", ready: true, signOutUser: vi.fn(async () => undefined) };
  route.value = "/account";
});

describe("BrandHeader", () => {
  it("shows an admin console link and a labelled sign-out for admins", () => {
    render(<BrandHeader variant="site" />);
    expect(screen.getByLabelText(/Admin console/i).getAttribute("href")).toBe("/admin");
    expect(screen.getByRole("button", { name: "Sign out" })).toBeTruthy();
  });

  it("shows the account name for regular customers", () => {
    session.value = { ...session.value, role: "regular", name: "Avery" };
    render(<BrandHeader variant="site" />);
    expect(screen.getByLabelText(/Your account — Avery/i).getAttribute("href")).toBe("/account");
    expect(screen.getByText("Avery")).toBeTruthy();
  });

  it("shows Sign in only after auth resolves, and never while resolving", () => {
    session.value = { ...session.value, role: "guest", name: "Guest", ready: false };
    const { rerender } = render(<BrandHeader variant="site" />);
    expect(screen.queryByRole("link", { name: "Sign in" })).toBeNull();
    expect(screen.getByRole("status", { name: "Checking sign-in status" })).toBeTruthy();

    session.value = { ...session.value, ready: true };
    rerender(<BrandHeader variant="site" />);
    expect(screen.getByRole("link", { name: "Sign in" }).getAttribute("href")).toBe("/login");
  });

  it("derives the active nav item from the pathname", () => {
    route.value = "/menu/ashoka-halwa";
    render(<BrandHeader variant="site" />);
    expect(screen.getByRole("link", { name: "Our menu" }).getAttribute("aria-current")).toBe("page");
    expect(screen.getByRole("link", { name: "Offers" }).getAttribute("aria-current")).toBeNull();
    expect(screen.getByRole("link", { name: "Home" }).getAttribute("aria-current")).toBeNull();
  });

  it("opens a mobile panel with account and sign-out rows", () => {
    render(<BrandHeader variant="site" />);
    fireEvent.click(screen.getByRole("button", { name: "Open menu" }));
    expect(screen.getByRole("button", { name: "Close menu" }).getAttribute("aria-expanded")).toBe("true");
    const panel = document.getElementById("nav");
    expect(panel?.textContent).toContain("Admin console");
    expect(panel?.textContent).toContain("Sign out");
  });

  it("keeps the landing vocabulary and bilingual controls", () => {
    render(<BrandHeader variant="landing" />);
    expect(screen.getByRole("link", { name: /Our menu/ })).toBeTruthy();
    expect(screen.getByRole("link", { name: /Visit us/ })).toBeTruthy();
    expect(screen.getByRole("button", { name: /தமிழ்/ })).toBeTruthy();
  });
});
