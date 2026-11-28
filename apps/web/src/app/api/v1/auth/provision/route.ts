import { z } from "zod";
import type { NextRequest } from "next/server";

import { fail, fromError, ok } from "@/lib/api";
import { getAdminAuth } from "@/lib/firebase/admin";
import { provisionFirestoreUser } from "@/lib/firestore-users";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const schema = z.object({
  name: z.string().max(80).optional(),
  phone: z.string().max(30).optional(),
});

/**
 * Called by both clients immediately after Firebase Auth returns an ID token
 * (password or Google). The token is the only identity proof; the resulting
 * user record is written server-side so the client never touches Firestore.
 */
export async function POST(request: NextRequest) {
  try {
    const token = request.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
    if (!token) return fail("unauthorized", "Firebase ID token required", 401);

    const body = await request.json().catch(() => ({})) as Record<string, unknown>;
    const parsed = schema.safeParse(body);
    if (!parsed.success) return fail("validation_failed", "Invalid profile", 400);

    const decoded = await getAdminAuth().verifyIdToken(token);
    const customer = await provisionFirestoreUser({
      uid: decoded.uid,
      name: parsed.data.name || decoded.name || decoded.email?.split("@")[0] || "Customer",
      email: decoded.email ?? "",
      phone: parsed.data.phone ?? decoded.phone_number ?? "",
    });

    return ok({ uid: decoded.uid, role: (customer as { role?: string } | null)?.role ?? "regular", provisioned: customer !== null });
  } catch (error) {
    return fromError(error);
  }
}
