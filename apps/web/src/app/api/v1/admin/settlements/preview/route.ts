import type { NextRequest } from "next/server";
import { fail, fromError, ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { deriveBalance } from "@/lib/ledger";
import { calculateSettlement, type SettlementMode } from "@/lib/settlement";
import { getShop, ledgerFor } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/** The server shows the math; the client never computes a discount. */
export async function GET(request: NextRequest) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const userId = request.nextUrl.searchParams.get("userId") ?? "";
    const mode = (request.nextUrl.searchParams.get("mode") ?? "full") as SettlementMode;
    const paidRaw = request.nextUrl.searchParams.get("paidPaise");
    const paidPaise = paidRaw ? Number(paidRaw) : undefined;
    const balance = deriveBalance(ledgerFor(userId));
    const rate = getShop().payload.discountRateBps;
    const preview = balance > 0 ? calculateSettlement(balance, rate, mode, paidPaise) : null;
    return ok({ balancePaise: balance, discountRateBps: rate, preview });
  } catch (error) {
    return fromError(error);
  }
}
