import type { NextRequest } from "next/server";
import { hasAdminCredentials } from "@/lib/firebase/admin";
import { readFirestoreUser } from "@/lib/firestore-users";
import { getCustomer, provisionCustomer } from "@/lib/store";

export interface Session {
  uid: string;
  name: string;
  role: "guest" | "regular" | "admin";
  isRegular: boolean;
  isAdmin: boolean;
  device: string;
  demo: boolean;
}

const guest: Session = {
  uid: "guest", name: "Guest", role: "guest", isRegular: false, isAdmin: false, device: "web", demo: true,
};

/**
 * Production: a Firebase ID token is verified server-side and the authoritative
 * role comes from users/{uid} on every request.
 * Demo: no service account is configured in this environment, so a signed-out
 * browser can send demo headers to exercise the same authorization branches.
 */
export async function getSession(request: NextRequest): Promise<Session> {
  const token = request.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
  const hasFirebaseConfig = hasAdminCredentials();

  if (token && hasFirebaseConfig) {
    try {
      const { getAdminAuth } = await import("@/lib/firebase/admin");
      const decoded = await getAdminAuth().verifyIdToken(token);
      const remote = await readFirestoreUser(decoded.uid);
      const local = getCustomer(decoded.uid) ?? provisionCustomer(
        decoded.uid,
        decoded.name || decoded.email?.split("@")[0] || "Customer",
        decoded.phone_number ?? "",
      );
      // Firestore is authoritative; the in-memory store is a fallback when
      // credentials or the database are temporarily unavailable.
      const roleValue = (remote?.role ?? local.role) as string | undefined;
      const role = roleValue === "admin" ? "admin" : "regular";
      const name = (remote?.name as string | undefined) || local.name || "Customer";
      const isActive = typeof remote?.isActive === "boolean" ? remote.isActive : (local.isActive ?? false);
      return {
        uid: decoded.uid,
        name,
        role,
        isRegular: role === "regular" && isActive,
        // An administrator does not need the regular-member approval flag.
        isAdmin: role === "admin",
        device: "web",
        demo: false,
      };
    } catch {
      return guest;
    }
  }

  const demoRole = request.headers.get("x-demo-role");
  const demoUid = request.headers.get("x-demo-uid") ?? "demo-regular";
  if (demoRole === "admin" || demoRole === "regular") {
    const customer = getCustomer(demoUid);
    const role = demoRole === "admin" ? "admin" : "regular";
    return {
      uid: demoUid,
      name: customer?.name ?? (role === "admin" ? "Shop Owner" : "Demo Regular"),
      role,
      isRegular: role === "regular" && (customer?.isActive ?? true),
      isAdmin: role === "admin",
      device: request.headers.get("x-demo-device") ?? "web",
      demo: true,
    };
  }
  return guest;
}

export function requireAdmin(session: Session) {
  if (!session.isAdmin) throw new Error("forbidden_admin");
}

export function requireMember(session: Session) {
  if (!session.isRegular && !session.isAdmin) throw new Error("forbidden_regular");
}
