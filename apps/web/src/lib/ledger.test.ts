import { describe, expect, it } from "vitest";
import { deriveBalance, oldestUnpaidAt, statement } from "@/lib/ledger";
import type { LedgerEntry } from "@/lib/types";

const row = (id: string, charge: number, discount: number, paid: number, createdAt: string): LedgerEntry => ({
  id, userId: "u", type: "charge", orderId: null, chargePaise: charge, discountPaise: discount,
  paidPaise: paid, balanceAfterPaise: 0, method: null, note: "", createdBy: "admin",
  createdByDevice: "web", createdAt,
});

const rows = [
  row("1", 10000, 0, 0, "2026-01-01T10:00:00Z"),
  row("2", 5000, 0, 0, "2026-01-02T10:00:00Z"),
  row("3", 0, 0, 8000, "2026-01-03T10:00:00Z"),
];

describe("ledger", () => {
  it("derives a balance from rows, never by mutation", () => {
    expect(deriveBalance(rows)).toBe(7000);
  });

  it("produces a statement with a running balance", () => {
    expect(statement(rows).map((line) => line.runningBalancePaise)).toEqual([10000, 15000, 7000]);
  });

  it("clears the oldest unpaid date at zero balance", () => {
    expect(oldestUnpaidAt(rows)).toBe("2026-01-01T10:00:00Z");
    expect(oldestUnpaidAt([...rows, row("4", 0, 0, 7000, "2026-01-04T10:00:00Z")])).toBeNull();
  });
});
