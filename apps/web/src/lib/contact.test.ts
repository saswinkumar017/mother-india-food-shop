import { describe, expect, it } from "vitest";
import { contactActions, isPlaceholderPhone } from "./contact";

describe("isPlaceholderPhone", () => {
  it("flags missing, short and trailing-zero seed numbers", () => {
    expect(isPlaceholderPhone(null)).toBe(true);
    expect(isPlaceholderPhone(undefined)).toBe(true);
    expect(isPlaceholderPhone("")).toBe(true);
    expect(isPlaceholderPhone("+91 431 000 0000")).toBe(true);
    expect(isPlaceholderPhone("914310000000")).toBe(true);
    expect(isPlaceholderPhone("12345")).toBe(true);
  });

  it("accepts ordinary numbers", () => {
    expect(isPlaceholderPhone("+91 98765 43210")).toBe(false);
    expect(isPlaceholderPhone("0431 234 5678")).toBe(false);
  });
});

describe("contactActions", () => {
  it("hides call and WhatsApp for the seed placeholder pair", () => {
    const actions = contactActions("+91 431 000 0000", "914310000000");
    expect(actions.phoneIsReal).toBe(false);
    expect(actions.whatsappIsReal).toBe(false);
    expect(actions.telHref).toBeNull();
  });

  it("exposes call/WhatsApp only for a real published number", () => {
    const actions = contactActions("+91 98765 43210", "919876543210");
    expect(actions.phoneIsReal).toBe(true);
    expect(actions.whatsappIsReal).toBe(true);
    expect(actions.whatsappDigits).toBe("919876543210");
    expect(actions.telHref).toBe("tel:+919876543210");
  });

  it("requires at least 11 digits for WhatsApp even with a real phone", () => {
    const actions = contactActions("+91 98765 43210", "987654321");
    expect(actions.phoneIsReal).toBe(true);
    expect(actions.whatsappIsReal).toBe(false);
  });
});
