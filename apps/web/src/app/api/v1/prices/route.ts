import type { NextRequest } from "next/server";
import { ok } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { bestPrice } from "@/lib/pricing";
import { getAllOffers, listProducts } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

/** Prices are computed here, never in a client. */
export async function GET(request: NextRequest) {
  const session = await getSession(request);
  const viewer = { isRegular: session.isRegular || session.isAdmin };
  const offers = getAllOffers();
  const now = new Date();
  const prices: Record<string, { pricePaise: number; offerId: string | null }> = {};
  for (const product of listProducts()) {
    prices[product.id] = bestPrice(product, offers, viewer, now);
  }
  return ok({ prices, isRegular: viewer.isRegular });
}
