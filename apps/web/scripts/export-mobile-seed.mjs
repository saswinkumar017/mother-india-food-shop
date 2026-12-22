/**
 * Exports the public catalogue to the Flutter app's bundled assets.
 *
 * The Android app reads Firestore first and falls back to these files, so the
 * menu, offers and shop details render before Firestore is provisioned and
 * while the device is offline.
 *
 * Usage: node apps/web/scripts/export-mobile-seed.mjs
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const api = (process.env.API_BASE_URL ?? "https://mother-india-api-dev.robertgill1604.workers.dev/api/v1").replace(/\/$/, "");
const here = dirname(fileURLToPath(import.meta.url));
const outDir = join(here, "..", "..", "mobile", "assets", "seed");

async function get(path) {
  const response = await fetch(`${api}${path}`);
  if (!response.ok) throw new Error(`${path} returned ${response.status}`);
  return response.json();
}

const [menu, prices, offers, shop] = await Promise.all([
  get("/content/menu"),
  get("/prices"),
  get("/content/offers"),
  get("/content/shop"),
]);

mkdirSync(outDir, { recursive: true });
const write = (name, value) => {
  writeFileSync(join(outDir, name), JSON.stringify(value, null, 2));
  console.log(`wrote ${name}`);
};

write("menu.json", menu.payload);
write("prices.json", prices);
write("offers.json", offers.payload);
write("shop.json", shop.payload);

console.log(`Seed written to ${outDir}`);
