import { defineWorkersConfig, readD1Migrations } from "@cloudflare/vitest-pool-workers/config";

const migrations = await readD1Migrations("migrations");

export default defineWorkersConfig({
  test: {
    pool: "@cloudflare/vitest-pool-workers",
    setupFiles: ["./src/test-setup.ts"],
    poolOptions: {
      workers: {
        wrangler: { configPath: "./wrangler.jsonc" },
        main: "./src/index.ts",
        miniflare: {
          // The local workerd build predates the deployed compatibility date;
          // this override applies only to the test runtime, never to deployment.
          compatibilityDate: "2026-03-10",
          // Synthetic, non-secret test configuration. Dev auth is explicitly
          // local-only and is never enabled by the deployed wrangler config.
          bindings: {
            DEPLOY_ENV: "local",
            ALLOW_DEV_AUTH: "1",
            SUPABASE_URL: "https://example.supabase.co",
            SUPABASE_ISSUER: "https://example.supabase.co/auth/v1",
            SUPABASE_AUDIENCE: "authenticated",
            TEST_MIGRATIONS: migrations,
          },
        },
      },
    },
  },
});
