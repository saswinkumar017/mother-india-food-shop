import { applyD1Migrations, env } from "cloudflare:test";
import type { Env } from "./db";
import type { D1Migration } from "cloudflare:test";

declare module "cloudflare:test" {
  interface ProvidedEnv extends Env {
    TEST_MIGRATIONS: D1Migration[];
  }
}

// Applied once per suite; isolatedStorage gives each test a clean copy.
await applyD1Migrations(env.DB, env.TEST_MIGRATIONS);

// Test-only identities. They are never part of the hosted seed or a deployment.
const at = 1764604800000;
const customers = [
  ["dev-admin", "Counter Admin", "9000000001", "admin", 1, 0],
  ["dev-admin-2", "Second Admin", "9000000002", "admin", 1, 0],
  ["dev-regular-a", "Anand", "9000000003", "regular", 1, 0],
  ["dev-regular-b", "Bhavani", "9000000004", "regular", 1, 0],
  ["dev-pending", "Inactive Customer", "9000000005", "regular", 0, 1],
  ["dev-developer", "Developer", "9000000006", "developer", 1, 0],
] as const;

await env.DB.batch([
  ...customers.map(([uid, name, phone, role, active, mustChange]) =>
    env.DB.prepare(
      `INSERT OR IGNORE INTO customers
         (uid, name, phone, role, is_active, must_change_password, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
    ).bind(uid, name, phone, role, active, mustChange, at, at),
  ),
  ...customers.filter(([uid]) => uid !== "dev-pending").map(([uid]) =>
    env.DB.prepare(
      "INSERT OR IGNORE INTO identities (id, uid, issuer, subject, created_at) VALUES (?, ?, 'local', ?, ?)",
    ).bind(`seed-${uid}`, uid, uid, at),
  ),
]);
