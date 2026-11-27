import type { NextRequest } from "next/server";
import { ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { deriveBalance } from "@/lib/ledger";
import { getCustomer, ledgerFor, ordersFor } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET(request: NextRequest) {
  const session = await getSession(request);
  const customer = getCustomer(session.uid);
  const entries = ledgerFor(session.uid);
  return ok({
    session,
    customer: customer ?? null,
    balancePaise: deriveBalance(entries),
    ledger: entries,
    orders: ordersFor(session.uid),
  });
}
