// @vitest-environment node
import { describe, expect, it } from "vitest";
import { getAdminApp, hasAdminCredentials } from "@/lib/firebase/admin";

describe("Firebase Admin credentials", () => {
  it("finds the service account in the ignored secrets folder", () => {
    expect(hasAdminCredentials()).toBe(true);
    expect(getAdminApp().name).toBeTruthy();
  });
});
