import { describe, expect, it } from "vitest";
import { rateLimit } from "@/lib/rate-limit";

describe("rate limiting", () => {
  it("allows up to the limit then blocks", () => {
    const key = `test-${Math.random()}`;
    for (let i = 0; i < 3; i += 1) expect(rateLimit(key, 3, 60_000)).toBe(true);
    expect(rateLimit(key, 3, 60_000)).toBe(false);
  });

  it("keeps separate buckets per route", () => {
    const key = `test-${Math.random()}`;
    expect(rateLimit(`${key}:a`, 1, 60_000)).toBe(true);
    expect(rateLimit(`${key}:b`, 1, 60_000)).toBe(true);
  });
});
