import type { NextRequest } from "next/server";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getSession } from "@/lib/auth";
import { categorySchema, customerSchema, offerSchema, productSchema } from "@/lib/schemas";
import {
  createCustomer, dashboard, getCampaigns, listAudit, listCategories, listCustomers,
  listOrders, ledgerFor, listProducts, getAllOffers, getShop,
} from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET(request: NextRequest, context: { params: Promise<{ resource: string }> }) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const { resource } = await context.params;
    switch (resource) {
      case "dashboard": return ok(dashboard());
      case "products": return ok({ products: listProducts() });
      case "categories": return ok({ categories: listCategories() });
      case "offers": return ok({ offers: getAllOffers() });
      case "customers": return ok({ customers: listCustomers() });
      case "orders": return ok({ orders: listOrders() });
      case "settlements": return ok({ ledger: listCustomers().flatMap((customer) => ledgerFor(customer.uid)) });
      case "campaigns": return ok({ campaigns: getCampaigns() });
      case "settings": return ok(getShop().payload);
      case "audit": {
        const entity = request.nextUrl.searchParams.get("entity") ?? undefined;
        return ok({ entries: listAudit(entity) });
      }
      case "reports": {
        const type = request.nextUrl.searchParams.get("type") ?? "outstanding";
        if (type === "sales") {
          const orders = listOrders().filter((order) => order.status === "completed");
          return ok({ orders, totalPaise: orders.reduce((sum, order) => sum + order.totalPaise, 0) });
        }
        return ok({ customers: listCustomers().filter((customer) => customer.hasBalance).sort((a, b) => (a.oldestUnpaidAt ?? "").localeCompare(b.oldestUnpaidAt ?? "")) });
      }
      default: return fail("not_found", "Unknown resource", 404);
    }
  } catch (error) {
    return fromError(error);
  }
}

export async function POST(request: NextRequest, context: { params: Promise<{ resource: string }> }) {
  try {
    const session = await getSession(request);
    if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
    const { resource } = await context.params;
    const actor = { uid: session.uid, name: session.name, device: session.device };
    switch (resource) {
      case "products": return ok({ product: (await import("@/lib/store")).saveProduct(await parse(request, productSchema), actor) }, 201);
      case "categories": return ok({ category: (await import("@/lib/store")).saveCategory(await parse(request, categorySchema), actor) }, 201);
      case "offers": return ok({ offer: (await import("@/lib/store")).saveOffer(await parse(request, offerSchema), actor) }, 201);
      case "customers": return ok({ customer: createCustomer(await parse(request, customerSchema), actor) }, 201);
      default: return fail("not_found", "Unknown resource", 404);
    }
  } catch (error) {
    return fromError(error);
  }
}
