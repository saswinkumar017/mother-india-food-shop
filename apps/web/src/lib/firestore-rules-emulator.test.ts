import { doc, getDoc, setDoc } from "firebase/firestore";
import { afterAll, beforeAll, describe, it } from "vitest";
import { readFileSync } from "node:fs";
import path from "node:path";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const rules = readFileSync(path.resolve(process.cwd(), "../../firebase/firestore.rules"), "utf8");

describe.skipIf(!emulator)("Firestore rules against the emulator", () => {
  let env: Awaited<ReturnType<typeof import("@firebase/rules-unit-testing").initializeTestEnvironment>>;

  beforeAll(async () => {
    const { initializeTestEnvironment } = await import("@firebase/rules-unit-testing");
    const [host, port] = (emulator ?? "127.0.0.1:8080").split(":");
    env = await initializeTestEnvironment({
      projectId: "mother-india-food-shop",
      firestore: { rules, host, port: Number(port) },
    });
  });

  afterAll(async () => { await env.cleanup(); });

  it("lets a guest read public content but not member offers", async () => {
    const { assertFails, assertSucceeds } = await import("@firebase/rules-unit-testing");
    const guest = env.unauthenticatedContext().firestore();
    await assertSucceeds(getDoc(doc(guest, "content/menu")));
    await assertFails(getDoc(doc(guest, "content/offers_regular")));
  });

  it("denies every client write", async () => {
    const { assertFails } = await import("@firebase/rules-unit-testing");
    const guest = env.unauthenticatedContext().firestore();
    await assertFails(setDoc(doc(guest, "products/unauthorized"), { name: "nope" }));
  });
});
