import type { NextRequest } from "next/server";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { offerSchema, productSchema, settingsSchema } from "@/lib/schemas";
import { deleteOffer, deleteProduct, getCampaigns, saveCampaign, saveOffer, saveProduct, saveShop } from "@/lib/store";
import type { Campaign } from "@/lib/types";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function PATCH(request: NextRequest, context: { params: Promise<{ resource: string; id: string }> }) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const { resource, id } = await context.params;
    const actor = { uid: session.uid, name: session.name, device: session.device };
    switch (resource) {
      case "products": {
        const product = await parse(request, productSchema);
        return ok({ product: saveProduct({ ...product, id }, actor) });
      }
      case "offers": {
        const offer = await parse(request, offerSchema);
        return ok({ offer: saveOffer({ ...offer, id }, actor) });
      }
      case "campaigns": {
        const input = await request.json() as Partial<Campaign>;
        const existing = getCampaigns().find((campaign) => campaign.id === id);
        if (!existing) return fail("not_found", "Campaign not found", 404);
        const merged: Campaign = { ...existing, ...input, id, updatedAt: new Date().toISOString() };
        return ok({ campaign: saveCampaign(merged, actor) });
      }
      case "settings": {
        if (id !== "shop") return fail("not_found", "Unknown settings document", 404);
        return ok({ settings: saveShop(await parse(request, settingsSchema), actor) });
      }
      default: return fail("not_found", "Unknown resource", 404);
    }
  } catch (error) {
    return fromError(error);
  }
}

export async function DELETE(request: NextRequest, context: { params: Promise<{ resource: string; id: string }> }) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const { resource, id } = await context.params;
    const actor = { uid: session.uid, name: session.name, device: session.device };
    if (resource === "products") {
      deleteProduct(id, actor);
      return ok({ deleted: id });
    }
    if (resource === "offers") {
      deleteOffer(id, actor);
      return ok({ deleted: id });
    }
    return fail("not_found", "Unknown resource", 404);
  } catch (error) {
    return fromError(error);
  }
}
