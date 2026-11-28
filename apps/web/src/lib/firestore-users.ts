import { getFirestore } from "firebase-admin/firestore";

import { getAdminApp, hasAdminCredentials } from "@/lib/firebase/admin";

export interface ProvisionInput {
  uid: string;
  name: string;
  email: string;
  phone?: string;
}

/** Authoritative user record used by session resolution and role checks. */
export async function readFirestoreUser(uid: string): Promise<Record<string, unknown> | null> {
  if (!hasAdminCredentials()) return null;
  try {
    const snapshot = await getFirestore(getAdminApp()).doc(`users/${uid}`).get();
    return snapshot.exists ? (snapshot.data() as Record<string, unknown>) : null;
  } catch {
    return null;
  }
}

/**
 * The only place that creates a customer record for a newly authenticated
 * identity. Both the web and Android clients call the /auth/provision API;
 * they never write Firestore themselves.
 *
 * Existing documents are merged so a role granted by the shop, the ledger
 * balance and approval state are never reset by a later sign-in.
 */
export async function provisionFirestoreUser(input: ProvisionInput) {
  if (!hasAdminCredentials()) return null;

  const db = getFirestore(getAdminApp());
  const ref = db.doc(`users/${input.uid}`);
  const snapshot = await ref.get();
  const now = new Date().toISOString();

  if (snapshot.exists) {
    const existing = snapshot.data() ?? {};
    await ref.update({
      name: input.name || existing.name || "Customer",
      email: input.email || existing.email || "",
      updatedAt: now,
    });
    return { ...existing, name: input.name || existing.name, email: input.email || existing.email, updatedAt: now };
  }

  const customer = {
    uid: input.uid,
    name: input.name || input.email.split("@")[0] || "Customer",
    email: input.email,
    phone: input.phone ?? "",
    role: "regular",
    isActive: false,
    balancePaise: 0,
    hasBalance: false,
    oldestUnpaidAt: null,
    mustChangePassword: false,
    provider: "firebase",
    createdAt: now,
    updatedAt: now,
  };
  await ref.set(customer);
  return customer;
}
