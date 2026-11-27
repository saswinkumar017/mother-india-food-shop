import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const rules = readFileSync(path.resolve(process.cwd(), "../../firebase/firestore.rules"), "utf8");

describe("Firestore security rules", () => {
  it("denies every client write", () => {
    expect(rules).toMatch(/allow write: if false;/g);
    expect(rules).toContain("allow read, write: if false;");
  });

  it("gates the member snapshot on the regular claim", () => {
    expect(rules).toContain("doc != 'offers_regular'");
    expect(rules).toContain("request.auth.token.regular == true");
  });

  it("allows own-record reads only", () => {
    expect(rules).toContain("request.auth.uid == uid");
    expect(rules).toContain("request.auth.uid == resource.data.userId");
  });
});
