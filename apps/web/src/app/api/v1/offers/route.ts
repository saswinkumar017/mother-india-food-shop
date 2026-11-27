import type { NextRequest } from "next/server";
import { ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { getAllOffers, getPublicOffers } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET(request: NextRequest) {
  const session = await getSession(request);
  if (session.isRegular || session.isAdmin) {
    return ok({ offers: getAllOffers(), audience: "regular" });
  }
  return ok({ ...getPublicOffers().payload, audience: "public" });
}
