import type { NextRequest } from "next/server";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { adjustmentSchema } from "@/lib/schemas";
import { createAdjustment } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(request: NextRequest) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const body = await parse(request, adjustmentSchema);
    return ok({ entry: createAdjustment(body, { uid: session.uid, name: session.name, device: session.device }) }, 201);
  } catch (error) {
    return fromError(error);
  }
}
