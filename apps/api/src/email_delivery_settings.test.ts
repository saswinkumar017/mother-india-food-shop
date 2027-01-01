import { env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";
import { emailDeliveryConfigured, resolveSmtpConfig } from "./smtp";

const testEnv = env as unknown as Env;
const BASE = "https://api.local";

type Json = Record<string, any>;

interface RequestOptions {
  method?: string;
  body?: unknown;
  uid?: string;
}

async function request(path: string, options: RequestOptions = {}): Promise<{ status: number; body: Json; text: string }> {
  const headers: Record<string, string> = {};
  if (options.body !== undefined) headers["content-type"] = "application/json";
  if (options.uid) headers["x-dev-uid"] = options.uid;
  const response = await app.request(
    BASE + path,
    {
      method: options.method ?? "GET",
      headers,
      body: options.body === undefined ? undefined : JSON.stringify(options.body),
    },
    testEnv,
  );
  const text = await response.text();
  let body: Json = {};
  try {
    body = text ? (JSON.parse(text) as Json) : {};
  } catch {
    body = { raw: text };
  }
  return { status: response.status, body, text };
}

const SETTINGS_PATH = "/api/v1/developer/email-settings";

beforeEach(async () => {
  await env.DB.prepare("DELETE FROM email_delivery_settings").run();
  await env.DB.prepare("DELETE FROM email_otps").run();
});

describe("developer email delivery settings", () => {
  it("reports no sender until the developer configures one", async () => {
    const response = await request(SETTINGS_PATH, { uid: "dev-developer" });
    expect(response.status).toBe(200);
    expect(response.body).toMatchObject({
      source: "none",
      username: "",
      hasPassword: false,
      updatedAt: null,
      updatedBy: null,
    });
  });

  it("saves the Gmail sender and encrypts the App Password without returning it", async () => {
    const appPassword = "abcd efgh ijkl mnop";
    const response = await request(SETTINGS_PATH, {
      method: "PATCH",
      uid: "dev-developer",
      body: { username: "  Shop.Sender@Gmail.com ", appPassword },
    });

    expect(response.status).toBe(200);
    expect(response.body).toMatchObject({
      source: "developer",
      username: "shop.sender@gmail.com",
      hasPassword: true,
      updatedBy: "dev-developer",
    });
    expect(typeof response.body.updatedAt).toBe("number");
    expect(response.text).not.toContain("abcdefghijklmnop");
    expect(response.text).not.toContain("abcd efgh ijkl mnop");
    expect(response.body).not.toHaveProperty("password_cipher");
    expect(response.body).not.toHaveProperty("password_iv");

    const row = await env.DB.prepare(
      "SELECT username, password_cipher, password_iv, updated_by FROM email_delivery_settings WHERE id = 'smtp'",
    ).first<{ username: string; password_cipher: string; password_iv: string; updated_by: string }>();
    expect(row?.username).toBe("shop.sender@gmail.com");
    expect(row?.updated_by).toBe("dev-developer");
    expect(row?.password_cipher).not.toContain("abcdefghijklmnop");
    expect(row?.password_iv.length).toBeGreaterThan(8);

    const config = await resolveSmtpConfig(testEnv);
    expect(config).toEqual({
      host: "smtp.gmail.com",
      port: 465,
      user: "shop.sender@gmail.com",
      pass: "abcdefghijklmnop",
      from: "Mother India Food Shop <shop.sender@gmail.com>",
    });
    expect(await emailDeliveryConfigured(testEnv)).toBe(true);

    const second = await request(SETTINGS_PATH, {
      method: "PATCH",
      uid: "dev-developer",
      body: { username: "second.sender@gmail.com" },
    });
    expect(second.status).toBe(200);
    expect(second.body.username).toBe("second.sender@gmail.com");
    expect(second.body.hasPassword).toBe(true);
    expect((await resolveSmtpConfig(testEnv)).pass).toBe("abcdefghijklmnop");
    expect((await resolveSmtpConfig(testEnv)).user).toBe("second.sender@gmail.com");

    const view = await request(SETTINGS_PATH, { uid: "dev-developer" });
    expect(view.status).toBe(200);
    expect(view.text).not.toContain("abcdefghijklmnop");
    expect(view.body.hasPassword).toBe(true);
  });

  it("resets saved settings back to Worker defaults", async () => {
    await request(SETTINGS_PATH, {
      method: "PATCH",
      uid: "dev-developer",
      body: { username: "shop.sender@gmail.com", appPassword: "abcdefghijklmnop" },
    });

    const reset = await request(SETTINGS_PATH, { method: "DELETE", uid: "dev-developer" });
    expect(reset.status).toBe(200);
    expect(reset.body).toMatchObject({ source: "none", username: "", hasPassword: false });
    expect(await emailDeliveryConfigured(testEnv)).toBe(false);
    const count = await env.DB.prepare("SELECT COUNT(*) AS n FROM email_delivery_settings").first<{ n: number }>();
    expect(Number(count?.n ?? 0)).toBe(0);
  });

  it("validates the Gmail address and App Password", async () => {
    const badEmail = await request(SETTINGS_PATH, {
      method: "PATCH",
      uid: "dev-developer",
      body: { username: "not-an-email", appPassword: "abcdefghijklmnop" },
    });
    expect(badEmail.status).toBe(400);
    expect(badEmail.body.error).toBe("invalid_email");

    const missingPassword = await request(SETTINGS_PATH, {
      method: "PATCH",
      uid: "dev-developer",
      body: { username: "shop.sender@gmail.com" },
    });
    expect(missingPassword.status).toBe(400);
    expect(missingPassword.body.error).toBe("invalid_app_password");

    const shortPassword = await request(SETTINGS_PATH, {
      method: "PATCH",
      uid: "dev-developer",
      body: { username: "shop.sender@gmail.com", appPassword: "short" },
    });
    expect(shortPassword.status).toBe(400);
    expect(shortPassword.body.error).toBe("invalid_app_password");

    const rows = await env.DB.prepare("SELECT COUNT(*) AS n FROM email_delivery_settings").first<{ n: number }>();
    expect(Number(rows?.n ?? 0)).toBe(0);
  });

  it("allows only the developer account to view or change email settings", async () => {
    for (const uid of ["dev-admin", "dev-regular-a"]) {
      const get = await request(SETTINGS_PATH, { uid });
      expect(get.status).toBe(403);
      expect(get.body.error).toBe("forbidden_developer");

      const patch = await request(SETTINGS_PATH, {
        method: "PATCH",
        uid,
        body: { username: "shop.sender@gmail.com", appPassword: "abcdefghijklmnop" },
      });
      expect(patch.status).toBe(403);
      expect(patch.body.error).toBe("forbidden_developer");

      const remove = await request(SETTINGS_PATH, { method: "DELETE", uid });
      expect(remove.status).toBe(403);
      expect(remove.body.error).toBe("forbidden_developer");

      const test = await request(`${SETTINGS_PATH}/test`, { method: "POST", uid, body: {} });
      expect(test.status).toBe(403);
      expect(test.body.error).toBe("forbidden_developer");
    }

    const guest = await request(SETTINGS_PATH);
    expect(guest.status).toBe(401);
  });

  it("requires a saved sender before sending a test email", async () => {
    const response = await request(`${SETTINGS_PATH}/test`, {
      method: "POST",
      uid: "dev-developer",
      body: {},
    });
    expect(response.status).toBe(400);
    expect(response.body.error).toBe("email_unavailable");
    expect(response.body.message).toBe("Save a Gmail address first.");
  });
});
