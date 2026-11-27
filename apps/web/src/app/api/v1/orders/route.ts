import type { NextRequest } from "next/server";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { clientKey, rateLimit } from "@/lib/rate-limit";
import { orderSchema } from "@/lib/schemas";
import { createOrder, ordersFor } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET(request: NextRequest) {
  const session = await getSession(request);
  if (session.role === "guest") return fail("unauthorized", "Sign in to see orders", 401);
  return ok({ orders: ordersFor(session.uid) });
}

export async function POST(request: NextRequest) {
  try {
    const session = await getSession(request);
    if (!session.isRegular && !session.isAdmin) return fail("forbidden_regular", "Regular customers only", 403);
    if (!rateLimit(clientKey(request, `orders:${session.uid}`), 6)) {
      return fail("rate_limited", "Too many orders. Try again shortly.", 429);
    }
    const key = request.headers.get("Idempotency-Key");
    if (!key) return fail("idempotency_key_required", "Idempotency-Key is required", 400);
    const body = await parse(request, orderSchema);
    const { order, replayed } = createOrder(
      { ...body, userId: session.uid, idempotencyKey: key },
      { uid: session.uid, name: session.name, device: session.device },
    );
    return ok({ order, replayed }, replayed ? 200 : 201);
  } catch (error) {
    return fromError(error);
  }
}
