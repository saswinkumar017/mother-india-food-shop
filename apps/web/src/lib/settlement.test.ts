import { describe, expect, it } from "vitest";
import { calculateSettlement } from "@/lib/settlement";

describe("settlement math", () => {
  it("applies 10% on a full close", () => {
    expect(calculateSettlement(200000, 1000, "full")).toEqual({ discountPaise: 20000, paidPaise: 180000, balanceAfterPaise: 0 });
  });

  it("rounds the discount down", () => {
    expect(calculateSettlement(10001, 1000, "full").discountPaise).toBe(1000);
  });

  it("earns no discount on a partial payment", () => {
    expect(calculateSettlement(200000, 1000, "partial", 50000)).toEqual({ discountPaise: 0, paidPaise: 50000, balanceAfterPaise: 150000 });
  });

  it("rejects a zero balance and an invalid partial amount", () => {
    expect(() => calculateSettlement(0, 1000, "full")).toThrow("balance_already_zero");
    expect(() => calculateSettlement(200000, 1000, "partial", 200000)).toThrow("invalid_partial_amount");
    expect(() => calculateSettlement(200000, 1000, "partial", 0)).toThrow("invalid_partial_amount");
  });
});
