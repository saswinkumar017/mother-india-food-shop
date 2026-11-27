import { describe, expect, it } from "vitest";
import { formatINR, rupeesToPaise, settlementDiscount } from "@/lib/money";

describe("money", () => {
  it("stores rupees as integer paise", () => {
    expect(rupeesToPaise(450)).toBe(45000);
    expect(rupeesToPaise(1.01)).toBe(101);
  });

  it("formats with en-IN grouping", () => {
    expect(formatINR(200000)).toContain("2,000.00");
  });

  it("floors the settlement discount", () => {
    expect(settlementDiscount(200000, 1000)).toBe(20000);
    expect(settlementDiscount(10001, 1000)).toBe(1000);
    expect(settlementDiscount(0, 1000)).toBe(0);
  });
});
