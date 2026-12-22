import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import app from "./index";
import type { Env } from "./db";

const BASE = "https://api.local";

async function getVersion(envOverride: Partial<Env> = {}) {
  const response = await app.request(
    `${BASE}/api/v1/app/version`,
    {},
    { ...env, ...envOverride } as Env,
  );
  const body = (await response.json()) as Record<string, unknown>;
  return { status: response.status, body };
}

describe("app version endpoint", () => {
  it("serves the configured latest Android release publicly", async () => {
    const result = await getVersion({
      LATEST_APP_VERSION_NAME: "0.2.0",
      LATEST_APP_VERSION_CODE: "2",
      LATEST_APP_APK_URL: "https://cdn.example.com/app-release.apk",
      LATEST_APP_RELEASE_URL: "https://cdn.example.com/releases/v0.2.0",
    });
    expect(result.status).toBe(200);
    expect(result.body).toMatchObject({
      versionName: "0.2.0",
      versionCode: 2,
      apkUrl: "https://cdn.example.com/app-release.apk",
      releaseUrl: "https://cdn.example.com/releases/v0.2.0",
    });
    expect(Number.isNaN(Date.parse(String(result.body.checkedAt)))).toBe(false);
  });

  it("falls back to the official GitHub release URLs when none are configured", async () => {
    const result = await getVersion({
      LATEST_APP_VERSION_NAME: "0.2.0",
      LATEST_APP_VERSION_CODE: "2",
      LATEST_APP_APK_URL: "http://insecure.example.com/app.apk",
      LATEST_APP_RELEASE_URL: "",
    });
    expect(result.status).toBe(200);
    expect(result.body.apkUrl).toBe(
      "https://github.com/saswinkumar017/mother-india-food-shop/releases/latest/download/app-release.apk",
    );
    expect(result.body.releaseUrl).toBe(
      "https://github.com/saswinkumar017/mother-india-food-shop/releases/latest",
    );
  });

  it("returns 503 when the latest release configuration is missing or invalid", async () => {
    for (const override of [
      { LATEST_APP_VERSION_NAME: "", LATEST_APP_VERSION_CODE: "1" },
      { LATEST_APP_VERSION_NAME: "0.2.0", LATEST_APP_VERSION_CODE: "0" },
      { LATEST_APP_VERSION_NAME: "0.2.0", LATEST_APP_VERSION_CODE: "not-a-number" },
    ]) {
      const result = await getVersion(override);
      expect(result.status).toBe(503);
      expect(result.body.error).toBe("version_unavailable");
    }
  });
});
