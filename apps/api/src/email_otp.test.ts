import { env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import type { Env } from "./db";
import {
  OTP_GRANT_TTL_MS,
  OTP_HOURLY_LIMIT,
  OTP_MAX_ATTEMPTS,
  OTP_RESEND_COOLDOWN_MS,
  OTP_TTL_MS,
  buildOtpEmail,
  generateOtpCode,
  hashOtpCode,
  isValidOtpFormat,
  requestEmailOtp,
  verifyEmailOtp,
  verifyEmailOtpGrant,
  type OtpMail,
} from "./email_otp";
import { ApiError } from "./errors";
import { buildMimeMessage, encodeBase64Utf8, encodeSmtpData, sanitizeMailHeader } from "./smtp";

const testEnv = env as unknown as Env;
const UID = "dev-regular-a";
const EMAIL = "aswin@example.com";

async function expectApiError(run: () => Promise<unknown>, status: number, code: string): Promise<ApiError> {
  try {
    await run();
  } catch (error) {
    expect(error).toBeInstanceOf(ApiError);
    const apiError = error as ApiError;
    expect(apiError.status).toBe(status);
    expect(apiError.code).toBe(code);
    return apiError;
  }
  throw new Error("Expected the call to fail");
}

function captureCodes(): { sent: OtpMail[]; send: (env: Env, mail: OtpMail) => Promise<void> } {
  const sent: OtpMail[] = [];
  return {
    sent,
    send: async (_env, mail) => {
      sent.push(mail);
    },
  };
}

function codeFrom(mail: OtpMail): string {
  const match = /\b(\d{6})\b/.exec(mail.text);
  if (!match) throw new Error("No code in message");
  return match[1];
}

beforeEach(async () => {
  await env.DB.prepare("DELETE FROM email_otps").run();
  await env.DB.prepare("DELETE FROM email_otp_grants").run();
});

describe("OTP helpers", () => {
  it("generates six digit codes and validates the format", () => {
    for (let i = 0; i < 20; i += 1) {
      const code = generateOtpCode();
      expect(code).toMatch(/^\d{6}$/);
      expect(isValidOtpFormat(code)).toBe(true);
    }
    expect(isValidOtpFormat("12345")).toBe(false);
    expect(isValidOtpFormat("1234567")).toBe(false);
    expect(isValidOtpFormat("12345a")).toBe(false);
  });

  it("hashes deterministically per salt, code and account", async () => {
    const first = await hashOtpCode("salt", "123456", "user-1");
    const second = await hashOtpCode("salt", "123456", "user-1");
    expect(first).toBe(second);
    expect(first).toMatch(/^[0-9a-f]{64}$/);
    expect(await hashOtpCode("salt", "123456", "user-2")).not.toBe(first);
    expect(await hashOtpCode("salt", "654321", "user-1")).not.toBe(first);
  });

  it("builds a readable code email", () => {
    const mail = buildOtpEmail("012345");
    expect(mail.subject).toContain("verification code");
    expect(mail.text).toContain("012345");
    expect(mail.text).toContain("10 minutes");
  });
});

describe("requesting email codes", () => {
  it("stores a hashed code and emails the six digits", async () => {
    const { sent, send } = captureCodes();
    const now = 1_800_000_000_000;
    const result = await requestEmailOtp(testEnv, { uid: UID, email: "  Aswin@Example.com ", now, send });
    expect(result).toEqual({ sent: true, expiresInSeconds: OTP_TTL_MS / 1000, cooldownSeconds: 30 });
    expect(sent).toHaveLength(1);
    expect(sent[0].to).toBe(EMAIL);
    const code = codeFrom(sent[0]);
    const row = await env.DB.prepare("SELECT uid, email, code_hash, attempts, expires_at FROM email_otps WHERE uid = ?")
      .bind(UID)
      .first<{ uid: string; email: string; code_hash: string; attempts: number; expires_at: number }>();
    expect(row?.uid).toBe(UID);
    expect(row?.email).toBe(EMAIL);
    expect(row?.code_hash).not.toContain(code);
    expect(row?.code_hash).toMatch(/^[0-9a-f]{64}$/);
    expect(row?.attempts).toBe(0);
    expect(row?.expires_at).toBe(now + OTP_TTL_MS);
  });

  it("holds a resend cooldown and hourly cap", async () => {
    const { send } = captureCodes();
    const start = 1_800_000_000_000;
    await requestEmailOtp(testEnv, { uid: UID, email: EMAIL, now: start, send });
    const cooled = await expectApiError(
      () => requestEmailOtp(testEnv, { uid: UID, email: EMAIL, now: start + OTP_RESEND_COOLDOWN_MS - 1, send }),
      429,
      "otp_rate_limited",
    );
    expect(cooled.message).toContain("wait");

    for (let i = 1; i < OTP_HOURLY_LIMIT; i += 1) {
      await requestEmailOtp(testEnv, {
        uid: UID,
        email: EMAIL,
        now: start + i * (OTP_RESEND_COOLDOWN_MS + 1),
        send,
      });
    }
    const capped = await expectApiError(
      () =>
        requestEmailOtp(testEnv, {
          uid: UID,
          email: EMAIL,
          now: start + OTP_HOURLY_LIMIT * (OTP_RESEND_COOLDOWN_MS + 1),
          send,
        }),
      429,
      "otp_rate_limited",
    );
    expect(capped.message).toContain("hour");
  });

  it("removes the row when delivery fails and reports missing SMTP", async () => {
    const now = 1_800_000_000_000;
    await expectApiError(
      () =>
        requestEmailOtp(testEnv, {
          uid: UID,
          email: EMAIL,
          now,
          send: async () => {
            throw new Error("smtp_connect_failed");
          },
        }),
      503,
      "email_unavailable",
    );
    const count = await env.DB.prepare("SELECT COUNT(*) AS total FROM email_otps").first<{ total: number }>();
    expect(count?.total).toBe(0);

    await expectApiError(
      () => requestEmailOtp(testEnv, { uid: UID, email: EMAIL, now }),
      503,
      "email_unavailable",
    );
    await expectApiError(
      () => requestEmailOtp(testEnv, { uid: "", email: EMAIL, now, send: async () => {} }),
      400,
      "email_unavailable",
    );
  });
});

describe("verifying email codes", () => {
  async function issueCode(now: number): Promise<string> {
    const { sent, send } = captureCodes();
    await requestEmailOtp(testEnv, { uid: UID, email: EMAIL, now, send });
    return codeFrom(sent[0]);
  }

  it("accepts the right code once and rejects reuse or wrong accounts", async () => {
    const now = 1_800_000_000_000;
    const code = await issueCode(now);
    await expectApiError(
      () => verifyEmailOtp(testEnv, { uid: UID, email: "someone@example.com", code, now: now + 1000 }),
      400,
      "otp_expired",
    );
    const verified = await verifyEmailOtp(testEnv, {
        uid: UID,
        email: "Aswin@Example.com",
        code,
        authTimeMs: 1_800_000_000_000,
        now: now + 1000,
      });
      expect(verified.verified).toBe(true);
      expect(verified.emailOtpToken).toMatch(/^[0-9a-f]{64}$/);
      expect(verified.expiresAt).toBe(now + 1000 + OTP_GRANT_TTL_MS);
      expect(
        await verifyEmailOtpGrant(testEnv, {
          uid: UID,
          email: EMAIL,
          token: verified.emailOtpToken,
          authTimeMs: 1_800_000_000_000,
          now: now + 2000,
        }),
      ).toBe(true);
    await expectApiError(
      () => verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code, now: now + 2000 }),
      400,
      "otp_expired",
    );
  });

  it("rejects malformed, wrong and expired codes", async () => {
    const now = 1_800_000_000_000;
    await expectApiError(
      () => verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code: "12ab", now }),
      400,
      "otp_invalid",
    );
    const { sent, send } = captureCodes();
    await requestEmailOtp(testEnv, { uid: UID, email: EMAIL, now, send });
    const code = codeFrom(sent[0]);
    const wrong = code === "000000" ? "111111" : "000000";
    const error = await expectApiError(
      () => verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code: wrong, now: now + 1000 }),
      400,
      "otp_invalid",
    );
    expect(error.message).toContain("isn't right");
    await expectApiError(
      () => verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code, now: now + OTP_TTL_MS + 1 }),
      400,
      "otp_expired",
    );
  });

  it("burns the code after too many wrong attempts", async () => {
    const now = 1_800_000_000_000;
    const code = await issueCode(now);
    const wrong = code === "000000" ? "111111" : "000000";
    for (let i = 0; i < OTP_MAX_ATTEMPTS; i += 1) {
      await expectApiError(
        () => verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code: wrong, now: now + 1000 + i }),
        400,
        "otp_invalid",
      );
    }
    await expectApiError(
      () => verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code, now: now + 2000 }),
      429,
      "otp_too_many_attempts",
    );
  });

  it("binds the issued grant to the account, sign-in time and expiry", async () => {
    const now = 1_800_000_000_000;
    const authTimeMs = 1_799_999_000_000;
    const code = await issueCode(now);
    const verified = await verifyEmailOtp(testEnv, { uid: UID, email: EMAIL, code, authTimeMs, now: now + 500 });
    const token = verified.emailOtpToken;

    expect(await verifyEmailOtpGrant(testEnv, { uid: UID, email: EMAIL, token, authTimeMs, now: now + 1000 })).toBe(true);
    expect(await verifyEmailOtpGrant(testEnv, { uid: UID, email: EMAIL, token, authTimeMs, now: now + 500 + OTP_GRANT_TTL_MS + 1 })).toBe(false);
    expect(await verifyEmailOtpGrant(testEnv, { uid: UID, email: EMAIL, token: "0".repeat(64), authTimeMs, now: now + 1000 })).toBe(false);
    expect(await verifyEmailOtpGrant(testEnv, { uid: UID, email: EMAIL, token, authTimeMs: authTimeMs + 1, now: now + 1000 })).toBe(false);
    expect(await verifyEmailOtpGrant(testEnv, { uid: "someone-else", email: EMAIL, token, authTimeMs, now: now + 1000 })).toBe(false);
    expect(await verifyEmailOtpGrant(testEnv, { uid: UID, email: "other@example.com", token, authTimeMs, now: now + 1000 })).toBe(false);

    const stored = await env.DB.prepare("SELECT id, token_hash FROM email_otp_grants WHERE uid = ?").bind(UID).first<{ id: string; token_hash: string }>();
    expect(stored?.token_hash).toMatch(/^[0-9a-f]{64}$/);
    expect(stored?.token_hash).not.toBe(token);
    await env.DB.prepare("UPDATE email_otp_grants SET revoked_at = ? WHERE id = ?").bind(now + 1100, stored!.id).run();
    expect(await verifyEmailOtpGrant(testEnv, { uid: UID, email: EMAIL, token, authTimeMs, now: now + 1200 })).toBe(false);
  });
});

describe("SMTP message helpers", () => {
  it("encodes headers, MIME bodies and dot-stuffed SMTP data", () => {
    expect(encodeBase64Utf8("Hi")).toBe("SGk=");
    expect(sanitizeMailHeader("Hello\r\nBcc: evil@example.com")).not.toContain("\r");
    expect(sanitizeMailHeader("Hello\r\nBcc: evil@example.com")).not.toContain("\n");
    expect(encodeSmtpData("one\n.two\nthree")).toBe("one\r\n..two\r\nthree\r\n.\r\n");
    const mime = buildMimeMessage(
      { to: EMAIL, subject: "Code", text: "Your code is 123456" },
      "Mother India Food Shop <sender@example.com>",
      new Date("2026-12-31T00:00:00Z"),
    );
    expect(mime).toContain("To: <aswin@example.com>");
    expect(mime).toContain("Subject: Code");
    expect(mime).toContain("From: Mother India Food Shop <sender@example.com>");
    expect(mime).toContain("Content-Type: text/plain; charset=UTF-8");
    expect(mime).toContain(encodeBase64Utf8("Your code is 123456").slice(0, 12));
  });

});
