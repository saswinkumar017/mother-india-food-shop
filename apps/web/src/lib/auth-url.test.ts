import { describe, expect, it } from "vitest";
import { accountRedirectUrl } from "@/lib/auth-url";

describe("accountRedirectUrl", () => {
  it("uses the current origin for production, preview and localhost", () => {
    expect(accountRedirectUrl("https://motherindiafoodshop.vercel.app"))
      .toBe("https://motherindiafoodshop.vercel.app/account");
    expect(accountRedirectUrl("https://mother-india-food-shop-git-fix-abc-saswinkumar017s-projects.vercel.app"))
      .toBe("https://mother-india-food-shop-git-fix-abc-saswinkumar017s-projects.vercel.app/account");
    expect(accountRedirectUrl("http://localhost:3000")).toBe("http://localhost:3000/account");
  });
});
