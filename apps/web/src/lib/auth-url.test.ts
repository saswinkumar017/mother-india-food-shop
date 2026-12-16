import { describe, expect, it } from "vitest";
import { accountRedirectUrl, withoutAuthFragment } from "@/lib/auth-url";

describe("accountRedirectUrl", () => {
  it("uses the current origin for production, preview and localhost", () => {
    expect(accountRedirectUrl("https://motherindiafoodshop.vercel.app"))
      .toBe("https://motherindiafoodshop.vercel.app/account");
    expect(accountRedirectUrl("https://mother-india-food-shop-git-fix-abc-saswinkumar017s-projects.vercel.app"))
      .toBe("https://mother-india-food-shop-git-fix-abc-saswinkumar017s-projects.vercel.app/account");
    expect(accountRedirectUrl("http://localhost:3000")).toBe("http://localhost:3000/account");
  });
});

describe("withoutAuthFragment", () => {
  it("removes implicit OAuth token fragments but keeps path and query", () => {
    expect(withoutAuthFragment("/account", "?from=oauth", "#access_token=a&refresh_token=b&token_type=bearer"))
      .toBe("/account?from=oauth");
    expect(withoutAuthFragment("/account", "", "#refresh_token=b")).toBe("/account");
  });

  it("leaves unrelated anchors and empty hashes untouched", () => {
    expect(withoutAuthFragment("/menu", "", "#offers")).toBe("/menu#offers");
    expect(withoutAuthFragment("/menu", "", "")).toBe("/menu");
    expect(withoutAuthFragment("/menu", "", "#")).toBe("/menu#");
  });
});
