import { auditStatement, getCustomer, newId, type CustomerRow, type Env } from "./db";
import { EMAIL_OTP_GRANT_HEADER, verifyEmailOtpGrant } from "./email_otp";
import { ApiError } from "./errors";

export type Role = "guest" | "regular" | "admin" | "developer";

export interface Session {
  uid: string;
  name: string;
  role: Role;
  isAdmin: boolean;
  isActive: boolean;
  device: string;
  auth: "guest" | "jwt" | "dev";
  authTimeMs: number | null;
  /** Verified email from the Firebase ID token (JWT sessions only). */
  email?: string;
  /** Firebase `sign_in_provider`, e.g. `password` or `google.com`. */
  signInProvider?: string;
}

const FRESH_AUTH_WINDOW_MS = 15 * 60 * 1000;

const DEV_UID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;
const JWKS_TTL_MS = 5 * 60 * 1000;
const FIREBASE_ISSUER_PREFIX = "https://securetoken.google.com/";
const GOOGLE_SECURE_TOKEN_JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";
const FRESH_SIGN_IN_PROVIDERS = new Set(["password", "google.com"]);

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
  identity: { email?: string; signInProvider?: string } = {},
): Session {
  const isActive = customer.isActive;
  const isDeveloper = customer.role === "developer" && isActive;
  const isAdmin = (customer.role === "admin" || isDeveloper) && isActive;
  const session: Session = {
    uid: customer.uid,
    name: customer.name,
    role: isDeveloper ? "developer" : customer.role === "admin" && isActive ? "admin" : isActive ? "regular" : "guest",
    isAdmin,
    isActive: customer.isActive,
    device: auth === "dev" ? "dev" : "web",
    auth,
    authTimeMs: auth === "dev" ? Date.now() : authTimeMs,
  };
  if (identity.email) session.email = identity.email;
  if (identity.signInProvider) session.signInProvider = identity.signInProvider;
  return session;
}

function firebaseProjectId(env: Env): string {
  const projectId = env.FIREBASE_PROJECT_ID?.trim();
  if (!projectId) {
    throw new ApiError(500, "auth_misconfigured", "Identity provider is not configured");
  }
  return projectId;
}

function jwksUrl(env: Env): string {
  return env.FIREBASE_JWKS_URL?.trim() || GOOGLE_SECURE_TOKEN_JWKS_URL;
}

async function fetchJwks(env: Env, forceRefresh = false): Promise<Jwk[]> {
  const url = jwksUrl(env);
  if (
    !forceRefresh &&
    cachedJwks &&
    cachedJwks.url === url &&
    Date.now() - cachedJwks.fetchedAt < JWKS_TTL_MS
  ) {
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

/** Visible for tests: forget cached signing keys so a new key set is fetched. */
export function clearJwksCache(): void {
  cachedJwks = null;
}

async function verifyJwt(token: string, env: Env): Promise<Session> {
  const parts = token.split(".");
  if (parts.length !== 3) throw new ApiError(401, "invalid_token", "Malformed identity token");
  const header = decodeSegment(parts[0]);
  const payload = decodeSegment(parts[1]);
  // Firebase ID tokens are signed with RS256 only. Reject algorithm switching
  // before any claim or key lookup.
  if (String(header.alg ?? "") !== "RS256") {
    throw new ApiError(401, "invalid_token", "Unsupported token algorithm");
  }

  const projectId = firebaseProjectId(env);
  const issuer = `${FIREBASE_ISSUER_PREFIX}${projectId}`;
  if (payload.iss !== issuer) throw new ApiError(401, "invalid_token", "Wrong issuer");
  const audience = payload.aud;
  const audienceOk =
    typeof audience === "string"
      ? audience === projectId
      : Array.isArray(audience) && audience.includes(projectId);
  if (!audienceOk) throw new ApiError(401, "invalid_token", "Wrong audience");

  const now = Math.floor(Date.now() / 1000);
  const exp = payload.exp;
  if (typeof exp !== "number" || !Number.isFinite(exp) || exp <= now) {
    throw new ApiError(401, "invalid_token", "Token expired");
  }
  const iat = payload.iat;
  if (typeof iat !== "number" || !Number.isFinite(iat) || iat > now) {
    throw new ApiError(401, "invalid_token", "Token issued in the future");
  }
  if (typeof payload.nbf === "number" && payload.nbf > now) {
    throw new ApiError(401, "invalid_token", "Token not yet valid");
  }
  const subject = payload.sub;
  if (typeof subject !== "string" || subject.length === 0 || subject.length > 128) {
    throw new ApiError(401, "invalid_token", "Missing subject");
  }

  const findMatchingKey = (keys: Jwk[]) =>
    keys.find(
      (key) =>
        key.kty === "RSA" &&
        (key.use === undefined || key.use === "sig") &&
        (typeof header.kid !== "string" || key.kid === header.kid),
    );
  let jwk = findMatchingKey(await fetchJwks(env));
  if (!jwk) {
    // Google may have rotated signing keys before our cache TTL elapsed.
    jwk = findMatchingKey(await fetchJwks(env, true));
  }
  if (!jwk) throw new ApiError(401, "invalid_token", "No matching signing key");

  let verified: boolean;
  try {
    const importAlgorithm: Parameters<typeof crypto.subtle.importKey>[2] = {
      name: "RSASSA-PKCS1-v1_5",
      hash: "SHA-256",
    };
    const verifyAlgorithm: Parameters<typeof crypto.subtle.verify>[0] = {
      name: "RSASSA-PKCS1-v1_5",
    };
    const publicKey = await crypto.subtle.importKey(
      "jwk",
      jwk as JsonWebKey,
      importAlgorithm,
      false,
      ["verify"],
    );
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

  // Role and active status always come from D1. Provider claims never grant admin.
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
             (uid, name, phone, role, is_active, must_change_password, created_at, updated_at)
           VALUES (?, ?, '', 'regular', 1, 0, ?, ?)`,
        ).bind(uid, name, at, at),
        auditStatement(
          env.DB,
          {
            actorUid: uid,
            actorName: name,
            action: "customer.register",
            entity: "customer",
            entityId: uid,
            summary: "Registered account",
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

  // Firebase records the credential sign-in time in `auth_time` (seconds) and
  // the method in `firebase.sign_in_provider`. Only a password or Google
  // sign-in counts for sensitive money actions; email-link, anonymous,
  // custom-token and other provider sessions never become fresh this way.
  // Token refresh keeps the original auth_time and never resets it.
  let authTimeMs: number | null = null;
  const firebaseClaim = payload.firebase;
  const provider =
    typeof firebaseClaim === "object" && firebaseClaim !== null
      ? (firebaseClaim as Record<string, unknown>).sign_in_provider
      : undefined;
  if (
    typeof provider === "string" &&
    FRESH_SIGN_IN_PROVIDERS.has(provider) &&
    typeof payload.auth_time === "number" &&
    Number.isFinite(payload.auth_time)
  ) {
    authTimeMs = payload.auth_time * 1000;
  }

  const customer = await getCustomer(env.DB, uid);
  if (!customer) throw new ApiError(401, "invalid_token", "Identity has no customer record");
  const email = typeof payload.email === "string" ? payload.email.trim().toLowerCase() : "";
  return sessionFromCustomer(customer, "jwt", authTimeMs, {
    email: email || undefined,
    signInProvider: typeof provider === "string" ? provider : undefined,
  });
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
    isAdmin: false,
    isActive: false,
    device: "web",
    auth: "guest",
    authTimeMs: null,
  };
}

/**
 * Password sign-in JWTs are only half a session: the email OTP second factor
 * must have been verified for this Firebase auth_time. The OTP request and
 * verify endpoints themselves opt out so the user can complete that step.
 * Google sign-in, development identities and guest requests are unchanged.
 */
async function requireEmailOtp(request: Request, env: Env, session: Session): Promise<void> {
  if (session.auth !== "jwt" || session.signInProvider === "google.com") return;
  const token = request.headers.get(EMAIL_OTP_GRANT_HEADER)?.trim() ?? "";
  const verified =
    token.length > 0 &&
    (await verifyEmailOtpGrant(env, {
      uid: session.uid,
      email: session.email ?? "",
      token,
      authTimeMs: session.authTimeMs,
    }));
  if (!verified) {
    throw new ApiError(401, "email_otp_required", "Verify your email to continue");
  }
}

export async function requireAuth(
  request: Request,
  env: Env,
  options: { allowUnverifiedEmailOtp?: boolean } = {},
): Promise<Session> {
  const session = await authenticate(request, env);
  if (session.role === "guest") throw new ApiError(401, "unauthorized", "Sign in to continue");
  if (!options.allowUnverifiedEmailOtp) await requireEmailOtp(request, env, session);
  return session;
}

export async function requireAdmin(request: Request, env: Env): Promise<Session> {
  const session = await requireAuth(request, env);
  if (!session.isAdmin) throw new ApiError(403, "forbidden_admin", "Admin only");
  return session;
}

/** Developer-only surfaces such as email delivery credentials. */
export async function requireDeveloper(request: Request, env: Env): Promise<Session> {
  const session = await requireAuth(request, env);
  if (session.role !== "developer") {
    throw new ApiError(403, "forbidden_developer", "Only the developer account can do this.");
  }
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
