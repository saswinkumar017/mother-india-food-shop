import type { Env } from "./db";

/**
 * FCM HTTP v1 sender.
 *
 * The service account is read from Worker secrets at request time and is never
 * logged, stored in D1, or sent to clients. Supported bindings:
 * - FIREBASE_SERVICE_ACCOUNT_JSON (the full service-account JSON)
 * - FIREBASE_CLIENT_EMAIL + FIREBASE_PRIVATE_KEY (+ optional FIREBASE_PROJECT_ID)
 *
 * The OAuth access token is cached per isolate until shortly before expiry.
 */

export type NotificationLinkScreen =
  | "notifications"
  | "offers"
  | "orders"
  | "order"
  | "offer"
  | "campaign"
  | "chat";

export interface NotificationLink {
  screen: NotificationLinkScreen;
  orderId?: string;
  offerId?: string;
  campaignId?: string;
  /** Customer whose thread to open for an admin chat notification. */
  customerUid?: string;
}

export interface FcmPushPayload {
  notificationId: string;
  title: string;
  body: string;
  kind: string;
  link: NotificationLink | null;
}

export interface FcmResult {
  ok: boolean;
  errorCode?: string;
  /** True when the registration token is dead and should be skipped later. */
  stale?: boolean;
}

interface ServiceAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
  tokenUri: string;
}

const DEFAULT_TOKEN_URI = "https://oauth2.googleapis.com/token";
const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const OAUTH_GRANT = "urn:ietf:params:oauth:grant-type:jwt-bearer";

let cachedToken: { key: string; accessToken: string; expiresAt: number } | null = null;
let pendingToken: { key: string; promise: Promise<{ token: string } | { error: string }> } | null = null;

/** Test helper: forget the cached OAuth token. */
export function clearFcmTokenCache(): void {
  cachedToken = null;
  pendingToken = null;
}

function cleanSecret(value: string | undefined): string {
  let text = (value ?? "").trim();
  if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
    text = text.slice(1, -1);
  }
  return text.replace(/\\n/g, "\n");
}

function parseServiceAccountJson(raw: string): ServiceAccount | null {
  try {
    const data = JSON.parse(raw) as Record<string, unknown>;
    const projectId = typeof data.project_id === "string" ? data.project_id.trim() : "";
    const clientEmail = typeof data.client_email === "string" ? data.client_email.trim() : "";
    const privateKey = typeof data.private_key === "string" ? cleanSecret(data.private_key) : "";
    const tokenUri =
      typeof data.token_uri === "string" && data.token_uri.trim() ? data.token_uri.trim() : DEFAULT_TOKEN_URI;
    if (!projectId || !clientEmail || !privateKey) return null;
    return { projectId, clientEmail, privateKey, tokenUri };
  } catch {
    return null;
  }
}

function serviceAccountFromEnv(env: Env): ServiceAccount | null {
  const json = env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();
  if (json) return parseServiceAccountJson(json);
  const clientEmail = env.FIREBASE_CLIENT_EMAIL?.trim();
  const privateKey = cleanSecret(env.FIREBASE_PRIVATE_KEY);
  if (!clientEmail || !privateKey) return null;
  // Firebase service accounts encode the project id in their address, e.g.
  // firebase-adminsdk-xxxx@<project-id>.iam.gserviceaccount.com.
  const derivedProject = /@([a-z0-9-]+)\.iam\.gserviceaccount\.com$/i.exec(clientEmail)?.[1] ?? "";
  const projectId = env.FIREBASE_PROJECT_ID?.trim() || derivedProject;
  if (!projectId) return null;
  return { projectId, clientEmail, privateKey, tokenUri: DEFAULT_TOKEN_URI };
}

export function isFcmConfigured(env: Env): boolean {
  return serviceAccountFromEnv(env) !== null;
}

function b64url(bytes: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < bytes.length; i += 1) binary += String.fromCharCode(bytes[i]!);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function b64urlText(value: string): string {
  return b64url(new TextEncoder().encode(value));
}

function pemToBytes(pem: string): Uint8Array {
  const body = pem
    .replace(/-----BEGIN [^-]+-----/g, "")
    .replace(/-----END [^-]+-----/g, "")
    .replace(/\s+/g, "");
  if (!body) throw new Error("empty_private_key");
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

async function signedJwt(account: ServiceAccount, nowSec: number): Promise<string> {
  const header = b64urlText(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64urlText(
    JSON.stringify({
      iss: account.clientEmail,
      scope: FCM_SCOPE,
      aud: account.tokenUri,
      iat: nowSec,
      exp: nowSec + 3600,
    }),
  );
  const input = `${header}.${claims}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToBytes(account.privateKey),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(input));
  return `${input}.${b64url(new Uint8Array(signature))}`;
}

async function requestAccessToken(
  account: ServiceAccount,
  nowMs: number,
  cacheKey: string,
): Promise<{ token: string } | { error: string }> {
  let assertion: string;
  try {
    assertion = await signedJwt(account, Math.floor(nowMs / 1000));
  } catch {
    return { error: "fcm_auth_config_error" };
  }

  let response: Response;
  try {
    response = await fetch(account.tokenUri, {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ grant_type: OAUTH_GRANT, assertion }).toString(),
    });
  } catch {
    return { error: "fcm_auth_network_error" };
  }
  if (!response.ok) return { error: `fcm_auth_http_${response.status}` };

  try {
    const data = (await response.json()) as { access_token?: unknown; expires_in?: unknown };
    if (typeof data.access_token !== "string" || data.access_token.length === 0) {
      return { error: "fcm_auth_invalid_response" };
    }
    const expiresIn =
      typeof data.expires_in === "number" && Number.isFinite(data.expires_in) && data.expires_in > 0
        ? data.expires_in
        : 3600;
    cachedToken = {
      key: cacheKey,
      accessToken: data.access_token,
      expiresAt: nowMs + expiresIn * 1000,
    };
    return { token: data.access_token };
  } catch {
    return { error: "fcm_auth_invalid_response" };
  }
}

async function accessTokenFor(account: ServiceAccount, nowMs: number): Promise<{ token: string } | { error: string }> {
  const cacheKey = `${account.projectId}:${account.clientEmail}:${account.tokenUri}`;
  if (cachedToken && cachedToken.key === cacheKey && cachedToken.expiresAt > nowMs + 60_000) {
    return { token: cachedToken.accessToken };
  }
  // Concurrent pushes for one send must share a single OAuth exchange instead
  // of each requesting (and racing) a token.
  if (pendingToken && pendingToken.key === cacheKey) return pendingToken.promise;
  const promise = requestAccessToken(account, nowMs, cacheKey);
  pendingToken = { key: cacheKey, promise };
  try {
    return await promise;
  } finally {
    if (pendingToken && pendingToken.promise === promise) pendingToken = null;
  }
}

function fcmErrorInfo(status: number, body: unknown): { errorCode: string; stale: boolean } {
  const error = (body as { error?: { status?: unknown; message?: unknown; details?: unknown } } | null)?.error;
  const providerStatus = typeof error?.status === "string" ? error.status : "";
  const message = typeof error?.message === "string" ? error.message : "";
  const detailCodes: string[] = [];
  if (Array.isArray(error?.details)) {
    for (const detail of error.details) {
      if (detail && typeof detail === "object") {
        const code = (detail as Record<string, unknown>).errorCode;
        if (typeof code === "string") detailCodes.push(code);
      }
    }
  }
  const joined = `${providerStatus} ${detailCodes.join(" ")} ${message}`;

  if (status === 404 || /UNREGISTERED|REGISTRATION_TOKEN_NOT_REGISTERED/i.test(joined)) {
    return { errorCode: "token_unregistered", stale: true };
  }
  if (/SENDER_ID_MISMATCH/i.test(joined)) {
    return { errorCode: "token_mismatch", stale: true };
  }
  if (status === 400 && /registration token/i.test(message)) {
    return { errorCode: "token_invalid", stale: true };
  }
  if (status === 401 || status === 403 || /UNAUTHENTICATED|PERMISSION_DENIED/i.test(providerStatus)) {
    return { errorCode: "fcm_auth_failed", stale: false };
  }
  if (status === 429) return { errorCode: "fcm_rate_limited", stale: false };
  if (status >= 500) return { errorCode: "fcm_unavailable", stale: false };
  if (/INVALID_ARGUMENT/i.test(providerStatus)) return { errorCode: "fcm_invalid_argument", stale: false };
  return { errorCode: `fcm_http_${status}`, stale: false };
}

/**
 * Build the FCM HTTP v1 message body. Data values are strings only and carry
 * opaque routing ids; no OTPs, sensitive account details, phone numbers or
 * tokens are included beyond the FCM `token` field itself.
 */
export function buildFcmMessage(token: string, payload: FcmPushPayload) {
  const data: Record<string, string> = {
    notificationId: payload.notificationId,
    kind: payload.kind,
    screen: payload.link?.screen ?? "notifications",
  };
  if (payload.link?.orderId) data.orderId = payload.link.orderId;
  if (payload.link?.offerId) data.offerId = payload.link.offerId;
  if (payload.link?.campaignId) data.campaignId = payload.link.campaignId;
  if (payload.link?.customerUid) data.customerUid = payload.link.customerUid;

  return {
    message: {
      token,
      notification: { title: payload.title, body: payload.body },
      data,
      android: {
        priority: "HIGH",
        notification: {
          channel_id: "mother_india_notifications",
          sound: "default",
        },
      },
      // iOS delivery still requires an APNs key on the Firebase project; the
      // payload is written but iOS push is not verified in this environment.
      apns: {
        payload: { aps: { sound: "default" } },
      },
    },
  };
}

export async function sendFcmPush(
  env: Env,
  token: string,
  payload: FcmPushPayload,
  nowMs: number = Date.now(),
): Promise<FcmResult> {
  const account = serviceAccountFromEnv(env);
  if (!account) return { ok: false, errorCode: "push_not_configured" };

  const auth = await accessTokenFor(account, nowMs);
  if ("error" in auth) return { ok: false, errorCode: auth.error };

  let response: Response;
  try {
    response = await fetch(
      `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(account.projectId)}/messages:send`,
      {
        method: "POST",
        headers: {
          authorization: `Bearer ${auth.token}`,
          "content-type": "application/json",
        },
        body: JSON.stringify(buildFcmMessage(token, payload)),
      },
    );
  } catch {
    return { ok: false, errorCode: "fcm_network_error" };
  }

  if (response.ok) return { ok: true };

  let body: unknown = null;
  try {
    body = await response.json();
  } catch {
    // Non-JSON error responses are still classified by status code.
  }
  return { ok: false, ...fcmErrorInfo(response.status, body) };
}
