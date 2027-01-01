import { newId, type Env } from "./db";
import { ApiError } from "./errors";
import { emailDeliveryConfigured, sendSmtpMail, SmtpNotConfiguredError } from "./smtp";

/** How long a code stays valid after it is sent. */
export const OTP_TTL_MS = 10 * 60 * 1000;
/** Minimum gap between two code requests for the same account. */
export const OTP_RESEND_COOLDOWN_MS = 30 * 1000;
/** A code is burned after this many wrong guesses. */
export const OTP_MAX_ATTEMPTS = 5;
/** Cap on emails per account per rolling hour. */
export const OTP_HOURLY_LIMIT = 8;
const OTP_HOURLY_WINDOW_MS = 60 * 60 * 1000;

const INVALID_CODE_MESSAGE = "That code isn't right. Check the email and try again.";
const EXPIRED_CODE_MESSAGE = "That code has expired. Request a new one.";
const TOO_MANY_ATTEMPTS_MESSAGE = "Too many incorrect attempts. Request a new code.";
const RATE_LIMITED_MESSAGE = "Please wait a moment before requesting another code.";

export interface OtpMail {
  to: string;
  subject: string;
  text: string;
}

type SendOtpMail = (env: Env, mail: OtpMail) => Promise<void>;

export function isValidOtpFormat(code: string): boolean {
  return /^\d{6}$/.test(code);
}

/** Six digits from a CSPRNG, rejecting modulo-biased samples. */
export function generateOtpCode(): string {
  const limit = Math.floor(0x1_0000_0000 / 1_000_000) * 1_000_000;
  const sample = new Uint32Array(1);
  for (;;) {
    crypto.getRandomValues(sample);
    if (sample[0] < limit) return String(sample[0] % 1_000_000).padStart(6, "0");
  }
}

export async function hashOtpCode(salt: string, code: string, uid: string): Promise<string> {
  const bytes = new TextEncoder().encode(`${salt}:${code}:${uid}`);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function randomSalt(): string {
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function sameHash(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i += 1) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

export function buildOtpEmail(code: string): { subject: string; text: string } {
  const minutes = Math.round(OTP_TTL_MS / 60_000);
  return {
    subject: "Your Mother India Food Shop verification code",
    text: [
      "Your Mother India Food Shop verification code is:",
      "",
      code,
      "",
      `Enter this code in the app to finish signing in. It expires in ${minutes} minutes.`,
      "",
      "If you didn't try to sign in, you can ignore this email.",
      "",
    ].join("\n"),
  };
}

function normalizeEmail(email: string): string {
  return email.trim().toLowerCase();
}

const defaultSend: SendOtpMail = async (env, mail) => {
  await sendSmtpMail(env, mail);
};

export interface RequestOtpInput {
  uid: string;
  email: string;
  now?: number;
  /** Test seam; production uses Gmail SMTP. */
  send?: SendOtpMail;
}

export async function requestEmailOtp(
  env: Env,
  input: RequestOtpInput,
): Promise<{ sent: true; expiresInSeconds: number; cooldownSeconds: number }> {
  const uid = input.uid.trim();
  const email = normalizeEmail(input.email);
  const now = input.now ?? Date.now();
  if (!uid || !email) {
    throw new ApiError(400, "email_unavailable", "This account has no email address on file.");
  }
  if (!input.send && !(await emailDeliveryConfigured(env))) {
    throw new ApiError(503, "email_unavailable", "Email verification is not available right now.");
  }

  const latest = await env.DB.prepare(
    "SELECT created_at FROM email_otps WHERE uid = ? ORDER BY created_at DESC, rowid DESC LIMIT 1",
  )
    .bind(uid)
    .first<{ created_at: number }>();
  if (latest && now - latest.created_at < OTP_RESEND_COOLDOWN_MS) {
    throw new ApiError(429, "otp_rate_limited", RATE_LIMITED_MESSAGE);
  }

  const hourly = await env.DB.prepare(
    "SELECT COUNT(*) AS total FROM email_otps WHERE uid = ? AND created_at > ?",
  )
    .bind(uid, now - OTP_HOURLY_WINDOW_MS)
    .first<{ total: number }>();
  if ((hourly?.total ?? 0) >= OTP_HOURLY_LIMIT) {
    throw new ApiError(429, "otp_rate_limited", "Too many codes requested. Try again in an hour.");
  }

  const code = generateOtpCode();
  const salt = randomSalt();
  const codeHash = await hashOtpCode(salt, code, uid);
  const id = newId("otp");
  await env.DB.prepare(
    `INSERT INTO email_otps (id, uid, email, code_hash, salt, attempts, expires_at, created_at)
     VALUES (?, ?, ?, ?, ?, 0, ?, ?)`,
  )
    .bind(id, uid, email, codeHash, salt, now + OTP_TTL_MS, now)
    .run();

  const template = buildOtpEmail(code);
  try {
    await (input.send ?? defaultSend)(env, { to: email, ...template });
  } catch (error) {
    await env.DB.prepare("DELETE FROM email_otps WHERE id = ?").bind(id).run();
    if (error instanceof SmtpNotConfiguredError) {
      throw new ApiError(503, "email_unavailable", "Email verification is not available right now.");
    }
    console.error("OTP email delivery failed:", error instanceof Error ? error.message : "unknown error");
    throw new ApiError(503, "email_unavailable", "We couldn't send the email code. Try again in a moment.");
  }

  return {
    sent: true,
    expiresInSeconds: OTP_TTL_MS / 1000,
    cooldownSeconds: OTP_RESEND_COOLDOWN_MS / 1000,
  };
}

export interface VerifyOtpInput {
  uid: string;
  email: string;
  code: string;
  now?: number;
}

export async function verifyEmailOtp(
  env: Env,
  input: VerifyOtpInput,
): Promise<{ verified: true }> {
  const uid = input.uid.trim();
  const email = normalizeEmail(input.email);
  const code = input.code.trim();
  const now = input.now ?? Date.now();
  if (!isValidOtpFormat(code)) {
    throw new ApiError(400, "otp_invalid", INVALID_CODE_MESSAGE);
  }

  const row = await env.DB.prepare(
    `SELECT id, code_hash, salt, attempts, expires_at
       FROM email_otps
      WHERE uid = ? AND email = ? AND consumed_at IS NULL
      ORDER BY created_at DESC, rowid DESC
      LIMIT 1`,
  )
    .bind(uid, email)
    .first<{ id: string; code_hash: string; salt: string; attempts: number; expires_at: number }>();
  if (!row || row.expires_at <= now) {
    throw new ApiError(400, "otp_expired", EXPIRED_CODE_MESSAGE);
  }
  if (row.attempts >= OTP_MAX_ATTEMPTS) {
    throw new ApiError(429, "otp_too_many_attempts", TOO_MANY_ATTEMPTS_MESSAGE);
  }

  const candidate = await hashOtpCode(row.salt, code, uid);
  if (!sameHash(candidate, row.code_hash)) {
    await env.DB.prepare("UPDATE email_otps SET attempts = attempts + 1 WHERE id = ?").bind(row.id).run();
    throw new ApiError(400, "otp_invalid", INVALID_CODE_MESSAGE);
  }

  await env.DB.prepare(
    "UPDATE email_otps SET consumed_at = ? WHERE uid = ? AND email = ? AND consumed_at IS NULL",
  )
    .bind(now, uid, email)
    .run();
  return { verified: true };
}
