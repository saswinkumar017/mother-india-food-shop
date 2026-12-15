import { auditStatement, getCustomer, newId, type CustomerRow, type Env } from "./db";
import { ApiError } from "./errors";

export type Role = "guest" | "regular" | "admin";

export interface Session {
  uid: string;
  name: string;
  role: Role;
  isRegular: boolean;
  isAdmin: boolean;
  isActive: boolean;
  device: string;
  auth: "guest" | "jwt" | "dev";
  authTimeMs: number | null;
}

const FRESH_AUTH_WINDOW_MS = 15 * 60 * 1000;

const DEV_UID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;
const JWKS_TTL_MS = 5 * 60 * 1000;

interface Jwk {
  kty: string;
  kid?: string;
  alg?: string;
  use?: string;
  n?: string;
  e?: string;
  crv?: string;
  x?: string;
  y?: string;
}

let cachedJwks: { url: string; keys: Jwk[]; fetchedAt: number } | null = null;

function b64urlToBytes(input: string): Uint8Array {
  const normalized = input.replace(/-/g, "+").replace(/_/g, "/");
  const padded = normalized + "=".repeat((4 - (normalized.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function decodeSegment(segment: string): Record<string, unknown> {
  try {
    return JSON.parse(new TextDecoder().decode(b64urlToBytes(segment))) as Record<string, unknown>;
  } catch {
    throw new ApiError(401, "invalid_token", "Malformed identity token");
  }
}

function devAuthAllowed(env: Env): boolean {
  // Deliberately require an explicit local marker as well as the flag. The
  // deployed wrangler config sets neither, so this path is unavailable there.
  return env.ALLOW_DEV_AUTH === "1" && env.DEPLOY_ENV === "local";
}

function sessionFromCustomer(
  customer: CustomerRow,
  auth: Session["auth"],
  authTimeMs: number | null = null,
): Session {
  const isAdmin = customer.role === "admin" && customer.isActive;
  const isRegular = (customer.role === "regular" || customer.role === "admin") && customer.isActive;
  return {
    uid: customer.uid,
    name: customer.name,
    role: isAdmin ? "admin" : isRegular ? "regular" : "guest",
    isRegular,
    isAdmin,
    isActive: customer.isActive,
    device: auth === "dev" ? "dev" : "web",
    auth,
    authTimeMs: auth === "dev" ? Date.now() : authTimeMs,
  };
}

async function fetchJwks(env: Env): Promise<Jwk[]> {
  if (!env.SUPABASE_URL && !env.SUPABASE_JWKS_URL) {
    throw new ApiError(500, "auth_misconfigured", "Identity provider is not configured");
  }
  const url =
    env.SUPABASE_JWKS_URL ??
    `${env.SUPABASE_URL!.replace(/\/$/, "")}/auth/v1/.well-known/jwks.json`;
  if (cachedJwks && cachedJwks.url === url && Date.now() - cachedJwks.fetchedAt < JWKS_TTL_MS) {
    return cachedJwks.keys;
  }
  const response = await fetch(url, { headers: { accept: "application/json" } });
  if (!response.ok) throw new ApiError(401, "invalid_token", "Identity provider unavailable");
  const body = (await response.json()) as { keys?: Jwk[] };
  if (!Array.isArray(body.keys) || body.keys.length === 0) {
    throw new ApiError(401, "invalid_token", "Identity provider has no signing keys");
  }
  cachedJwks = { url, keys: body.keys, fetchedAt: Date.now() };
  return body.keys;
}

async function verifyJwt(token: string, env: Env): Promise<Session> {
  const parts = token.split(".");
  if (parts.length !== 3) throw new ApiError(401, "invalid_token", "Malformed identity token");
  const header = decodeSegment(parts[0]);
  const payload = decodeSegment(parts[1]);
  const algorithm = String(header.alg ?? "");
  if (algorithm !== "RS256" && algorithm !== "ES256") {
    throw new ApiError(401, "invalid_token", "Unsupported token algorithm");
  }

  if (!env.SUPABASE_ISSUER || !env.SUPABASE_AUDIENCE) {
    throw new ApiError(500, "auth_misconfigured", "Identity issuer/audience is not configured");
  }
  if (payload.iss !== env.SUPABASE_ISSUER) throw new ApiError(401, "invalid_token", "Wrong issuer");
  const audience = payload.aud;
  const audienceOk =
    typeof audience === "string"
      ? audience === env.SUPABASE_AUDIENCE
      : Array.isArray(audience) && audience.includes(env.SUPABASE_AUDIENCE);
  if (!audienceOk) throw new ApiError(401, "invalid_token", "Wrong audience");

  const now = Math.floor(Date.now() / 1000);
  const exp = payload.exp;
  if (typeof exp !== "number" || !Number.isFinite(exp) || exp <= now) {
    throw new ApiError(401, "invalid_token", "Token expired");
  }
  if (typeof payload.nbf === "number" && payload.nbf > now) {
    throw new ApiError(401, "invalid_token", "Token not yet valid");
  }
  const subject = payload.sub;
  if (typeof subject !== "string" || subject.length === 0 || subject.length > 256) {
    throw new ApiError(401, "invalid_token", "Missing subject");
  }

  const keys = await fetchJwks(env);
  const expectedKty = algorithm === "RS256" ? "RSA" : "EC";
  const jwk = keys.find(
    (key) =>
      key.kty === expectedKty &&
      (key.use === undefined || key.use === "sig") &&
      (typeof header.kid !== "string" || key.kid === header.kid),
  );
  if (!jwk) throw new ApiError(401, "invalid_token", "No matching signing key");

  let publicKey: CryptoKey;
  let verified: boolean;
  try {
    // WebCrypto algorithm parameter shapes are runtime-defined; the two
    // branches are validated by the `alg` check above.
    const importAlgorithm: Parameters<typeof crypto.subtle.importKey>[2] =
      algorithm === "RS256"
        ? { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }
        : ({ name: "ECDSA", namedCurve: "P-256" } as Parameters<typeof crypto.subtle.importKey>[2]);
    const verifyAlgorithm: Parameters<typeof crypto.subtle.verify>[0] =
      algorithm === "RS256"
        ? { name: "RSASSA-PKCS1-v1_5" }
        : ({ name: "ECDSA", hash: "SHA-256" } as Parameters<typeof crypto.subtle.verify>[0]);
    publicKey = await crypto.subtle.importKey("jwk", jwk as JsonWebKey, importAlgorithm, false, ["verify"]);
    verified = await crypto.subtle.verify(
      verifyAlgorithm,
      publicKey,
      b64urlToBytes(parts[2]),
      new TextEncoder().encode(`${parts[0]}.${parts[1]}`),
    );
  } catch {
    throw new ApiError(401, "invalid_token", "Signature verification failed");
  }
  if (!verified) throw new ApiError(401, "invalid_token", "Signature verification failed");

  // Role and approval always come from D1. Provider claims never grant admin.
  const issuer = String(payload.iss);
  const existing = await env.DB.prepare(
    "SELECT uid FROM identities WHERE issuer = ? AND subject = ?",
  )
    .bind(issuer, subject)
    .first<{ uid: string }>();

  let uid = existing?.uid;
  if (!uid) {
    uid = `usr-${crypto.randomUUID()}`;
    const name = String(payload.name ?? payload.email ?? "Customer").slice(0, 120) || "Customer";
    const at = Date.now();
    try {
      await env.DB.batch([
        env.DB.prepare(
          `INSERT INTO identities (id, uid, issuer, subject, created_at) VALUES (?, ?, ?, ?, ?)`,
        ).bind(newId("idt"), uid, issuer, subject, at),
        env.DB.prepare(
          `INSERT INTO customers
             (uid, name, phone, role, is_active, must_change_password, balance_paise, oldest_unpaid_at, created_at, updated_at)
           VALUES (?, ?, '', 'regular', 0, 0, 0, NULL, ?, ?)`,
        ).bind(uid, name, at, at),
        auditStatement(
          env.DB,
          {
            actorUid: uid,
            actorName: name,
            action: "customer.register",
            entity: "customer",
            entityId: uid,
            summary: "Registered and awaiting approval",
          },
          at,
        ),
      ]);
    } catch {
      // Two concurrent first logins: re-read the identity instead of provisioning twice.
      const raced = await env.DB.prepare(
        "SELECT uid FROM identities WHERE issuer = ? AND subject = ?",
      )
        .bind(issuer, subject)
        .first<{ uid: string }>();
      if (!raced) throw new ApiError(401, "invalid_token", "Identity could not be provisioned");
      uid = raced.uid;
    }
  }

  // Supabase records the method that produced this session in `amr`. A fresh
  // password/Google authentication is required for sensitive money actions;
  // token refresh alone never moves this timestamp forward.
  let authTimeMs: number | null = null;
  const methods = Array.isArray(payload.amr) ? payload.amr : [];
  for (const entry of methods) {
    if (typeof entry !== "object" || entry === null) continue;
    const method = (entry as Record<string, unknown>).method;
    const timestamp = (entry as Record<string, unknown>).timestamp;
    if (
      (method === "password" || method === "google" || method === "oauth") &&
      typeof timestamp === "number" &&
      Number.isFinite(timestamp)
    ) {
      authTimeMs = Math.max(authTimeMs ?? 0, timestamp * 1000);
    }
  }

  const customer = await getCustomer(env.DB, uid);
  if (!customer) throw new ApiError(401, "invalid_token", "Identity has no customer record");
  return sessionFromCustomer(customer, "jwt", authTimeMs);
}

/** Deny by default: no credentials means a guest, never an implicit staff role. */
export async function authenticate(request: Request, env: Env): Promise<Session> {
  const authorization = request.headers.get("authorization");
  if (authorization) {
    const match = /^Bearer\s+(\S+)$/i.exec(authorization.trim());
    if (!match) throw new ApiError(401, "unauthorized", "Invalid authorization header");
    return verifyJwt(match[1], env);
  }
  if (devAuthAllowed(env)) {
    const devUid = request.headers.get("x-dev-uid");
    if (devUid !== null) {
      if (!DEV_UID_PATTERN.test(devUid)) {
        throw new ApiError(401, "unauthorized", "Invalid development identity");
      }
      const customer = await getCustomer(env.DB, devUid);
      if (!customer || !customer.isActive) throw new ApiError(401, "unauthorized", "Unknown or inactive identity");
      return sessionFromCustomer(customer, "dev");
    }
  }
  return {
    uid: "",
    name: "Guest",
    role: "guest",
    isRegular: false,
    isAdmin: false,
    isActive: false,
    device: "web",
    auth: "guest",
    authTimeMs: null,
  };
}

export async function requireAuth(request: Request, env: Env): Promise<Session> {
  const session = await authenticate(request, env);
  if (session.role === "guest") throw new ApiError(401, "unauthorized", "Sign in to continue");
  return session;
}

export async function requireAdmin(request: Request, env: Env): Promise<Session> {
  const session = await requireAuth(request, env);
  if (!session.isAdmin) throw new ApiError(403, "forbidden_admin", "Admin only");
  return session;
}

export async function requireRegular(request: Request, env: Env): Promise<Session> {
  const session = await requireAuth(request, env);
  if (!session.isRegular) throw new ApiError(403, "forbidden_regular", "Regular customers only");
  return session;
}

/** Sensitive actions require a recent credential sign-in, not just a valid token. */
export function requireFresh(session: Session): void {
  if (session.auth === "dev") return;
  if (
    session.authTimeMs === null ||
    !Number.isFinite(session.authTimeMs) ||
    Date.now() - session.authTimeMs > FRESH_AUTH_WINDOW_MS
  ) {
    throw new ApiError(403, "fresh_auth_required", "Sign in again before this action");
  }
}
