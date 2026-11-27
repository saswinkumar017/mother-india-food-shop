import type { NextRequest } from "next/server";
import { fail, ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { getCustomer, ledgerFor, ordersFor } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET(request: NextRequest, context: { params: Promise<{ uid: string }> }) {
  const session = await getSession(request);
  if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
  const { uid } = await context.params;
  const customer = getCustomer(uid);
  if (!customer) return fail("not_found", "Customer not found", 404);
  return ok({ customer, ledger: ledgerFor(uid), orders: ordersFor(uid) });
}
