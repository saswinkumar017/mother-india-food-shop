import type { NextRequest } from "next/server";
import { fail, fromError, ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { publishCampaign, setCustomerRole, toggleProduct } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, context: { params: Promise<{ resource: string; id: string; action: string }> }) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const { resource, id, action } = await context.params;
    const actor = { uid: session.uid, name: session.name, device: session.device };
    if (resource === "products" && action === "availability") return ok({ product: toggleProduct(id, actor) });
    if (resource === "customers" && (action === "approve" || action === "revoke")) {
      return ok({ customer: setCustomerRole(id, action === "approve", actor) });
    }
    if (resource === "campaigns" && (action === "publish" || action === "unpublish")) {
      return ok({ campaign: publishCampaign(id, actor, action === "publish") });
    }
    return fail("not_found", "Unknown action", 404);
  } catch (error) {
    return fromError(error);
  }
}
