import { describe, expect, it } from "vitest";
import { requireFresh, type Session } from "./auth";
import { ApiError } from "./errors";

function admin(auth: Session["auth"], authTimeMs: number | null): Session {
  return {
    uid: "user-1",
    name: "Admin",
    role: "admin",
    isRegular: true,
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
