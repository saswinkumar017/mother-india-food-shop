import { existsSync, readFileSync, readdirSync } from "node:fs";
import path from "node:path";
import { cert, getApp, getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

/** Server-only. Never import this module from a client component. */
function serviceAccountPath(): string | null {
  if (process.env.FIREBASE_SERVICE_ACCOUNT_PATH) return process.env.FIREBASE_SERVICE_ACCOUNT_PATH;
  const directory = path.resolve(process.cwd(), "../../secrets");
  if (!existsSync(directory)) return null;
  const candidate = readdirSync(directory).find((file) => /firebase-adminsdk.*\.json$/i.test(file));
  return candidate ? path.join(directory, candidate) : null;
}

let credentialsCache: boolean | null = null;

export function hasAdminCredentials(): boolean {
  if (credentialsCache !== null) return credentialsCache;
  credentialsCache = Boolean(
    (process.env.FIREBASE_PROJECT_ID && process.env.FIREBASE_CLIENT_EMAIL && process.env.FIREBASE_PRIVATE_KEY)
    || serviceAccountPath(),
  );
  return credentialsCache;
}

function credential() {
  if (process.env.FIREBASE_PROJECT_ID && process.env.FIREBASE_CLIENT_EMAIL && process.env.FIREBASE_PRIVATE_KEY) {
    return cert({
      projectId: process.env.FIREBASE_PROJECT_ID,
      clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
      privateKey: process.env.FIREBASE_PRIVATE_KEY.replace(/\\n/g, "\n"),
    });
  }
  const file = serviceAccountPath();
  if (!file) throw new Error("firebase_admin_not_configured");
  const account = JSON.parse(readFileSync(file, "utf8")) as {
    project_id: string;
    client_email: string;
    private_key: string;
  };
  return cert({
    projectId: account.project_id,
    clientEmail: account.client_email,
    privateKey: account.private_key.replace(/\\n/g, "\n"),
  });
}

export function getAdminApp() {
  if (getApps().length) return getApp();
  return initializeApp({ credential: credential() });
}

export function getAdminAuth() {
  return getAuth(getAdminApp());
}
