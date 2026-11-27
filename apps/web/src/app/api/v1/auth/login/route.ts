import { z } from "zod";
import { fail, fromError, ok, parse } from "@/lib/api";
import { provisionCustomer } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const schema = z.object({ email: z.email(), password: z.string().min(6) });

export async function POST(request: Request) {
  try {
    const body = await parse(request, schema);
    const apiKey = process.env.NEXT_PUBLIC_FIREBASE_API_KEY;
    if (!apiKey) return fail("auth_not_configured", "Firebase web API key is missing", 503);

    const response = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: body.email, password: body.password, returnSecureToken: true }),
      },
    );
    const result = await response.json() as {
      idToken?: string; email?: string; localId?: string; error?: { message: string };
    };
    if (!response.ok || !result.idToken || !result.localId) {
      return fail("auth_failed", result.error?.message ?? "Invalid email or password", 401);
    }

    const customer = provisionCustomer(result.localId, result.email?.split("@")[0] ?? "Customer");
    return ok({ idToken: result.idToken, uid: result.localId, email: result.email, name: customer.name, role: customer.role });
  } catch (error) {
    return fromError(error);
  }
}
