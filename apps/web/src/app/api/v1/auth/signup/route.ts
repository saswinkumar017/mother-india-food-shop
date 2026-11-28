import { z } from "zod";
import { fail, fromError, ok, parse } from "@/lib/api";
import { getAdminAuth } from "@/lib/firebase/admin";
import { provisionFirestoreUser } from "@/lib/firestore-users";
import { provisionCustomer } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const schema = z.object({
  email: z.email(),
  password: z.string().min(6),
  name: z.string().min(1).max(80),
});

export async function POST(request: Request) {
  try {
    const body = await parse(request, schema);
    const apiKey = process.env.NEXT_PUBLIC_FIREBASE_API_KEY;
    if (!apiKey) return fail("auth_not_configured", "Firebase web API key is missing", 503);

    const auth = getAdminAuth();
    const user = await auth.createUser({
      email: body.email,
      emailVerified: false,
      password: body.password,
      displayName: body.name,
    });
    provisionCustomer(user.uid, body.name);
    try {
      await provisionFirestoreUser({ uid: user.uid, name: body.name, email: body.email });
    } catch (error) {
      console.error("signup_firestore_provision_failed", error);
    }

    const signIn = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: body.email, password: body.password, returnSecureToken: true }),
      },
    );
    const result = await signIn.json() as { idToken?: string; error?: { message: string } };
    if (!signIn.ok || !result.idToken) {
      return fail("signin_after_signup_failed", "Account created. Please sign in.", 201);
    }

    return ok({ idToken: result.idToken, uid: user.uid, email: body.email, name: body.name, role: "regular" }, 201);
  } catch (error) {
    const message = error instanceof Error ? error.message : "signup_failed";
    if (message.includes("email-already-exists")) return fail("email_already_exists", "That email already has an account", 409);
    return fromError(error);
  }
}
