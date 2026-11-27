import type { NextRequest } from "next/server";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { clientKey, rateLimit } from "@/lib/rate-limit";
import { settlementSchema } from "@/lib/schemas";
import { createSettlement } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(request: NextRequest) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    if (!rateLimit(clientKey(request, `settlements:${session.uid}`), 10)) {
      return fail("rate_limited", "Too many settlements. Try again shortly.", 429);
    }
    const key = request.headers.get("Idempotency-Key");
    if (!key) return fail("idempotency_key_required", "Idempotency-Key is required", 400);
    const body = await parse(request, settlementSchema);
    const { entry, replayed } = createSettlement(
      { ...body, idempotencyKey: key },
      { uid: session.uid, name: session.name, device: session.device },
    );
    return ok({ entry, replayed }, replayed ? 200 : 201);
  } catch (error) {
    return fromError(error);
  }
}
