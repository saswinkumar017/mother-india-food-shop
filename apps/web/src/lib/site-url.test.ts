import { describe, expect, it } from "vitest";
import { getSiteUrl } from "@/lib/site-url";

describe("getSiteUrl", () => {
  it("uses a valid absolute NEXT_PUBLIC_SITE_URL and normalizes to its origin", () => {
    expect(getSiteUrl({ NEXT_PUBLIC_SITE_URL: "https://motherindiafoodshop.vercel.app/path/?q=1#x" })?.href)
      .toBe("https://motherindiafoodshop.vercel.app/");
  });

  it("ignores invalid NEXT_PUBLIC_SITE_URL values", () => {
    expect(getSiteUrl({ NODE_ENV: "production", NEXT_PUBLIC_SITE_URL: "not a url" })).toBeUndefined();
    expect(getSiteUrl({ NODE_ENV: "production", NEXT_PUBLIC_SITE_URL: "ftp://example.com" })).toBeUndefined();
    expect(getSiteUrl({ NODE_ENV: "production", NEXT_PUBLIC_SITE_URL: "http://motherindiafoodshop.vercel.app" })).toBeUndefined();
  });

  it("rejects a localhost NEXT_PUBLIC_SITE_URL in Vercel Production and uses the production URL", () => {
    const url = getSiteUrl({
      NODE_ENV: "production",
      VERCEL: "1",
      VERCEL_ENV: "production",
      NEXT_PUBLIC_SITE_URL: "http://localhost:3000",
      VERCEL_PROJECT_PRODUCTION_URL: "motherindiafoodshop.vercel.app",
    });
    expect(url?.href).toBe("https://motherindiafoodshop.vercel.app/");
  });

  it("uses VERCEL_PROJECT_PRODUCTION_URL over VERCEL_URL in Vercel Production", () => {
    const url = getSiteUrl({
      NODE_ENV: "production",
      VERCEL: "1",
      VERCEL_ENV: "production",
      VERCEL_PROJECT_PRODUCTION_URL: "motherindiafoodshop.vercel.app",
      VERCEL_URL: "mother-india-food-shop-abc123-saswinkumar017s-projects.vercel.app",
    });
    expect(url?.href).toBe("https://motherindiafoodshop.vercel.app/");
  });

  it("uses VERCEL_URL on preview deployments and adds https", () => {
    const url = getSiteUrl({
      NODE_ENV: "production",
      VERCEL: "1",
      VERCEL_ENV: "preview",
      NEXT_PUBLIC_SITE_URL: "http://localhost:3000",
      VERCEL_PROJECT_PRODUCTION_URL: "motherindiafoodshop.vercel.app",
      VERCEL_URL: "mother-india-food-shop-git-fix-auth-saswinkumar017s-projects.vercel.app",
    });
    expect(url?.href).toBe("https://mother-india-food-shop-git-fix-auth-saswinkumar017s-projects.vercel.app/");
  });

  it("falls back to VERCEL_PROJECT_PRODUCTION_URL on preview when VERCEL_URL is absent", () => {
    const url = getSiteUrl({
      VERCEL: "1",
      VERCEL_ENV: "preview",
      VERCEL_PROJECT_PRODUCTION_URL: "motherindiafoodshop.vercel.app",
    });
    expect(url?.href).toBe("https://motherindiafoodshop.vercel.app/");
  });

  it("uses NEXT_PUBLIC_SITE_URL when set to a real https origin on Vercel", () => {
    const url = getSiteUrl({
      NODE_ENV: "production",
      VERCEL: "1",
      VERCEL_ENV: "production",
      NEXT_PUBLIC_SITE_URL: "https://motherindiafoodshop.vercel.app",
      VERCEL_PROJECT_PRODUCTION_URL: "other.vercel.app",
    });
    expect(url?.href).toBe("https://motherindiafoodshop.vercel.app/");
  });

  it("falls back to localhost only in local development", () => {
    expect(getSiteUrl({ NODE_ENV: "development" })?.href).toBe("http://localhost:3000/");
    expect(getSiteUrl({ NODE_ENV: "production" })).toBeUndefined();
    expect(getSiteUrl({ NODE_ENV: "test" })).toBeUndefined();
  });

  it("allows a loopback NEXT_PUBLIC_SITE_URL in local development", () => {
    expect(getSiteUrl({ NODE_ENV: "development", NEXT_PUBLIC_SITE_URL: "http://localhost:3005" })?.href)
      .toBe("http://localhost:3005/");
  });

  it("ignores Vercel system URLs while developing locally with VERCEL_ENV=development", () => {
    expect(getSiteUrl({
      VERCEL: "1",
      VERCEL_ENV: "development",
      VERCEL_URL: "localhost:3000",
      VERCEL_PROJECT_PRODUCTION_URL: "motherindiafoodshop.vercel.app",
    })?.href).toBe("http://localhost:3000/");
  });
});
