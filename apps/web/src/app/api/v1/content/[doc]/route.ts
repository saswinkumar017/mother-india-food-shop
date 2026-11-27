import type { NextRequest } from "next/server";
import { fail, ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { getCampaign, getMenu, getPublicOffers, getMemberOffers, getShop } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const allowed = new Set(["menu", "offers", "offers_regular", "campaign", "shop"]);

export async function GET(request: NextRequest, context: { params: Promise<{ doc: string }> }) {
  const { doc } = await context.params;
  if (!allowed.has(doc)) return fail("not_found", "Unknown content document", 404);
  if (doc === "offers_regular") {
    const session = await getSession(request);
    if (!session.isRegular && !session.isAdmin) {
      return fail("forbidden_regular", "Member offers are for regular customers", 403);
    }
  }
  switch (doc) {
    case "menu": return ok(getMenu());
    case "offers": return ok(getPublicOffers());
    case "offers_regular": return ok(getMemberOffers());
    case "campaign": return ok(getCampaign());
    case "shop": return ok(getShop());
    default: return fail("not_found", "Unknown content document", 404);
  }
}
