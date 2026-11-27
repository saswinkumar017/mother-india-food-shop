import { settlementDiscount } from "@/lib/money";

export type SettlementMode = "full" | "partial";

export interface SettlementResult {
  discountPaise: number;
  paidPaise: number;
  balanceAfterPaise: number;
}

/**
 * Full settlement earns the configured discount; a partial payment never does.
 * The client never supplies a discount amount — only the mode and, for partial
 * payments, the amount actually handed over.
 */
export function calculateSettlement(
  balancePaise: number,
  rateBps: number,
  mode: SettlementMode,
  paidPaise?: number,
): SettlementResult {
  if (balancePaise <= 0) throw new Error("balance_already_zero");
  if (mode === "full") {
    const discountPaise = settlementDiscount(balancePaise, rateBps);
    return {
      discountPaise,
      paidPaise: balancePaise - discountPaise,
      balanceAfterPaise: 0,
    };
  }
  if (paidPaise === undefined || paidPaise <= 0 || paidPaise >= balancePaise) {
    throw new Error("invalid_partial_amount");
  }
  return {
    discountPaise: 0,
    paidPaise,
    balanceAfterPaise: balancePaise - paidPaise,
  };
}
