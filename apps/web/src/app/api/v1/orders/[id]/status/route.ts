import type { NextRequest } from "next/server";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { statusSchema } from "@/lib/schemas";
import { setOrderStatus } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, context: { params: Promise<{ id: string }> }) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const { id } = await context.params;
    const body = await parse(request, statusSchema);
    return ok({ order: setOrderStatus(id, body.status, { uid: session.uid, name: session.name, device: session.device }) });
  } catch (error) {
    return fromError(error);
  }
}
