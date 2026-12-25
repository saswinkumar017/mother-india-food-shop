import { env, fetchMock } from "cloudflare:test";
import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { authenticate, clearJwksCache, requireFresh, type Session } from "./auth";
import type { Env } from "./db";
import { ApiError } from "./errors";

const PROJECT_ID = "mother-india-food-shop";
const ISSUER = `https://securetoken.google.com/${PROJECT_ID}`;
const KID = "test-key-1";
const JWKS_PATH = "/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

function admin(auth: Session["auth"], authTimeMs: number | null): Session {
  return {
    uid: "user-1",
    name: "Admin",
    role: "admin",
    isAdmin: true,
    isActive: true,
    device: "web",
    auth,
    authTimeMs,
  };
}

describe("fresh authentication", () => {
  it("accepts a recent verified sign-in", () => {
    expect(() => requireFresh(admin("jwt", Date.now() - 60_000))).not.toThrow();
  });

  it("rejects a stale or missing sign-in time", () => {
    expect(() => requireFresh(admin("jwt", Date.now() - 16 * 60_000))).toThrow(ApiError);
    expect(() => requireFresh(admin("jwt", null))).toThrow(ApiError);
  });

  it("keeps local development auth usable only on the development worker", () => {
    expect(() => requireFresh(admin("dev", null))).not.toThrow();
  });
});

let signingKey: CryptoKey;
let publicJwk: JsonWebKey & { kid?: string };

beforeAll(async () => {
  const pair = (await crypto.subtle.generateKey(
    {
      name: "RSASSA-PKCS1-v1_5",
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: "SHA-256",
    },
    true,
    ["sign", "verify"],
  )) as CryptoKeyPair;
  signingKey = pair.privateKey;
  const exported = (await crypto.subtle.exportKey("jwk", pair.publicKey)) as JsonWebKey;
  publicJwk = { ...exported, kid: KID, alg: "RS256", use: "sig" };

  fetchMock.activate();
  fetchMock.disableNetConnect();
  fetchMock
    .get("https://www.googleapis.com")
    .intercept({ path: JWKS_PATH, method: "GET" })
    .reply(200, JSON.stringify({ keys: [publicJwk] }), {
      headers: { "content-type": "application/json" },
    })
    .persist();
});

beforeEach(() => {
  clearJwksCache();
});

function encode(value: unknown): string {
  const bytes = new TextEncoder().encode(JSON.stringify(value));
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function encodeBytes(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function baseClaims(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  const now = Math.floor(Date.now() / 1000);
  return {
    iss: ISSUER,
    aud: PROJECT_ID,
    auth_time: now,
    user_id: "firebase-user-1",
    sub: "firebase-user-1",
    iat: now,
    exp: now + 3600,
    email: "new@example.com",
    firebase: {
      identities: { email: ["new@example.com"] },
      sign_in_provider: "password",
    },
    ...overrides,
  };
}

async function signToken(
  claims: Record<string, unknown>,
  options: { kid?: string; alg?: string; key?: CryptoKey } = {},
): Promise<string> {
  const header = { alg: options.alg ?? "RS256", typ: "JWT", kid: options.kid ?? KID };
  const signingInput = `${encode(header)}.${encode(claims)}`;
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    options.key ?? signingKey,
    new TextEncoder().encode(signingInput),
  );
  return `${signingInput}.${encodeBytes(new Uint8Array(signature))}`;
}

function requestFor(token: string): Request {
  return new Request("https://api.local/api/v1/me", {
    headers: { authorization: `Bearer ${token}` },
  });
}

async function sessionFor(token: string, envOverride: Partial<Env> = {}): Promise<Session> {
  return authenticate(requestFor(token), { ...env, ...envOverride });
}

async function authErrorFor(token: string, envOverride: Partial<Env> = {}): Promise<ApiError> {
  const error = await authenticate(requestFor(token), { ...env, ...envOverride }).catch(
    (caught: unknown) => caught,
  );
  expect(error).toBeInstanceOf(ApiError);
  return error as ApiError;
}

describe("Firebase ID token authentication", () => {
  it("requires FIREBASE_PROJECT_ID in the Worker environment", async () => {
    const token = await signToken(baseClaims());
    const error = await authErrorFor(token, { FIREBASE_PROJECT_ID: "" });
    expect(error.status).toBe(500);
    expect(error.code).toBe("auth_misconfigured");
  });

  it("verifies RS256 tokens, provisions first login and keeps auth_time fresh", async () => {
    const now = Math.floor(Date.now() / 1000);
    const token = await signToken(
      baseClaims({
        sub: "firebase-first-login",
        user_id: "firebase-first-login",
        name: "Asha",
        email: "asha@example.com",
        auth_time: now - 60,
      }),
    );

    const session = await sessionFor(token);
    expect(session.auth).toBe("jwt");
    expect(session.role).toBe("regular");
    expect(session.uid).toMatch(/^usr-/);
    expect(session.name).toBe("Asha");
    expect(session.authTimeMs).toBe((now - 60) * 1000);
    expect(() => requireFresh(session)).not.toThrow();

    const identity = await env.DB.prepare(
      "SELECT uid, issuer, subject FROM identities WHERE issuer = ? AND subject = ?",
    )
      .bind(ISSUER, "firebase-first-login")
      .first<{ uid: string; issuer: string; subject: string }>();
    expect(identity).toEqual({
      uid: session.uid,
      issuer: ISSUER,
      subject: "firebase-first-login",
    });

    const again = await sessionFor(token);
    expect(again.uid).toBe(session.uid);
  });

  it("does not auto-promote verified emails and preserves existing admin roles", async () => {
    const verified = await signToken(
      baseClaims({
        sub: "firebase-allowlisted-regular",
        user_id: "firebase-allowlisted-regular",
        email: "  SaswinKumar17@Gmail.com ",
        email_verified: true,
      }),
    );
    const regularSession = await sessionFor(verified);
    expect(regularSession.role).toBe("regular");
    expect(regularSession.isAdmin).toBe(false);
    const regularStored = await env.DB.prepare("SELECT role FROM customers WHERE uid = ?")
      .bind(regularSession.uid)
      .first<{ role: string }>();
    expect(regularStored?.role).toBe("regular");

    const adminUid = "usr-allowlisted-admin";
    const createdAt = Date.now();
    await env.DB.batch([
      env.DB.prepare(
        "INSERT INTO customers (uid, name, phone, role, is_active, must_change_password, created_at, updated_at) VALUES (?, 'Allowlisted Admin', '', 'admin', 1, 0, ?, ?)",
      ).bind(adminUid, createdAt, createdAt),
      env.DB.prepare(
        "INSERT INTO identities (id, uid, issuer, subject, created_at) VALUES ('idn-allowlisted-admin', ?, ?, 'firebase-allowlisted-admin', ?)",
      ).bind(adminUid, ISSUER, createdAt),
    ]);
    const adminToken = await signToken(
      baseClaims({
        sub: "firebase-allowlisted-admin",
        user_id: "firebase-allowlisted-admin",
        email: "saswinkumar17@gmail.com",
        email_verified: true,
      }),
    );
    const adminSession = await sessionFor(adminToken);
    expect(adminSession.uid).toBe(adminUid);
    expect(adminSession.role).toBe("admin");
    expect(adminSession.isAdmin).toBe(true);
    expect(adminSession.isActive).toBe(true);
    const adminStored = await env.DB.prepare("SELECT role FROM customers WHERE uid = ?")
      .bind(adminUid)
      .first<{ role: string }>();
    expect(adminStored?.role).toBe("admin");
  });

  it("accepts only password and google.com as fresh sign-in providers", async () => {
    const now = Math.floor(Date.now() / 1000);
    const google = await signToken(
      baseClaims({
        sub: "firebase-google-login",
        user_id: "firebase-google-login",
        email: "google@example.com",
        auth_time: now - 90,
        firebase: {
          identities: { "google.com": ["google-subject"] },
          sign_in_provider: "google.com",
        },
      }),
    );
    const googleSession = await sessionFor(google);
    expect(googleSession.authTimeMs).toBe((now - 90) * 1000);
    expect(() => requireFresh(googleSession)).not.toThrow();

    for (const [index, provider] of ["anonymous", "emailLink", "github.com", "custom"].entries()) {
      const token = await signToken(
        baseClaims({
          sub: `firebase-other-provider-${index}`,
          user_id: `firebase-other-provider-${index}`,
          email: `other-${index}@example.com`,
          auth_time: now,
          // A legacy non-Firebase `amr` claim must never make a session fresh.
          amr: [{ method: "password", timestamp: now }],
          firebase: { identities: {}, sign_in_provider: provider },
        }),
      );
      const session = await sessionFor(token);
      expect(session.authTimeMs, provider).toBeNull();
      expect(() => requireFresh(session), provider).toThrow(ApiError);
    }
  });

  it("treats sign-ins older than 15 minutes as stale even with a valid auth_time", async () => {
    const now = Math.floor(Date.now() / 1000);
    const token = await signToken(
      baseClaims({
        sub: "firebase-stale-login",
        user_id: "firebase-stale-login",
        email: "stale@example.com",
        auth_time: now - 16 * 60,
      }),
    );
    const session = await sessionFor(token);
    expect(session.authTimeMs).toBe((now - 16 * 60) * 1000);
    try {
      requireFresh(session);
      expect.unreachable("stale auth_time must be rejected");
    } catch (error) {
      expect(error).toBeInstanceOf(ApiError);
      expect((error as ApiError).status).toBe(403);
      expect((error as ApiError).code).toBe("fresh_auth_required");
    }
  });

  it("rejects wrong issuer and audience", async () => {
    const wrongIssuer = await authErrorFor(
      await signToken(baseClaims({ iss: "https://securetoken.google.com/other-project" })),
    );
    expect(wrongIssuer.status).toBe(401);
    expect(wrongIssuer.code).toBe("invalid_token");
    expect(wrongIssuer.message).toBe("Wrong issuer");

    const wrongAudience = await authErrorFor(await signToken(baseClaims({ aud: "other-project" })));
    expect(wrongAudience.status).toBe(401);
    expect(wrongAudience.code).toBe("invalid_token");
    expect(wrongAudience.message).toBe("Wrong audience");
  });

  it("rejects expired tokens and future issue times", async () => {
    const now = Math.floor(Date.now() / 1000);

    const expired = await authErrorFor(await signToken(baseClaims({ exp: now - 1 })));
    expect(expired.status).toBe(401);
    expect(expired.code).toBe("invalid_token");
    expect(expired.message).toBe("Token expired");

    const future = await authErrorFor(await signToken(baseClaims({ iat: now + 3600 })));
    expect(future.status).toBe(401);
    expect(future.code).toBe("invalid_token");
    expect(future.message).toBe("Token issued in the future");
  });

  it("rejects missing or overlong subjects", async () => {
    const empty = await authErrorFor(await signToken(baseClaims({ sub: "" })));
    expect(empty.status).toBe(401);
    expect(empty.code).toBe("invalid_token");

    const long = await authErrorFor(await signToken(baseClaims({ sub: "a".repeat(129) })));
    expect(long.status).toBe(401);
    expect(long.code).toBe("invalid_token");
  });

  it("rejects algorithms other than RS256", async () => {
    for (const alg of ["ES256", "HS256", "none"]) {
      const error = await authErrorFor(await signToken(baseClaims(), { alg }));
      expect(error.status, alg).toBe(401);
      expect(error.code, alg).toBe("invalid_token");
      expect(error.message, alg).toBe("Unsupported token algorithm");
    }
  });

  it("rejects invalid signatures and unknown signing keys", async () => {
    const otherKeys = (await crypto.subtle.generateKey(
      {
        name: "RSASSA-PKCS1-v1_5",
        modulusLength: 2048,
        publicExponent: new Uint8Array([1, 0, 1]),
        hash: "SHA-256",
      },
      false,
      ["sign", "verify"],
    )) as CryptoKeyPair;
    const badSignature = await authErrorFor(
      await signToken(baseClaims({ sub: "bad-signature" }), { key: otherKeys.privateKey }),
    );
    expect(badSignature.status).toBe(401);
    expect(badSignature.code).toBe("invalid_token");
    expect(badSignature.message).toBe("Signature verification failed");

    const unknownKey = await authErrorFor(
      await signToken(baseClaims({ sub: "unknown-key" }), { kid: "missing-kid" }),
    );
    expect(unknownKey.status).toBe(401);
    expect(unknownKey.code).toBe("invalid_token");
    expect(unknownKey.message).toBe("No matching signing key");
  });
});
