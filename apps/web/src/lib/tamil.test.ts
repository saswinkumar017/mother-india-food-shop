import { describe, expect, it } from "vitest";
import { isTamilText, tamilTextProps } from "./tamil";

describe("isTamilText", () => {
  it("detects Tamil script", () => {
    expect(isTamilText("இனிப்புகள்")).toBe(true);
    expect(isTamilText("Sweet halwa, made fresh")).toBe(false);
    expect(isTamilText("")).toBe(false);
    expect(isTamilText(null)).toBe(false);
    expect(isTamilText(undefined)).toBe(false);
  });

  it("returns lang=ta props only for Tamil text", () => {
    expect(tamilTextProps("அல்வா")).toEqual({ lang: "ta" });
    expect(tamilTextProps("Halwa")).toEqual({});
  });
});
