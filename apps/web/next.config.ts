import type { NextConfig } from "next";
import withSerwistInit from "@serwist/next";

const DEFAULT_WORKER_API_BASE_URL = "https://mother-india-api-dev.robertgill1604.workers.dev";
const apiBaseUrl = (process.env.NEXT_PUBLIC_API_BASE_URL || DEFAULT_WORKER_API_BASE_URL).replace(/\/$/, "");

const nextConfig: NextConfig = {
  reactStrictMode: true,
  agentRules: false,
  experimental: {
    agentUpgrade: "security",
  },
  // Same-origin callers fall through to the Worker while the clients migrate.
  ...(apiBaseUrl ? {
    async rewrites() {
      return {
        beforeFiles: [{ source: "/api/v1/:path*", destination: `${apiBaseUrl}/api/v1/:path*` }],
      };
    },
  } : {}),
};

// Next.js 16 defaults to Turbopack; Serwist's stable integration uses webpack.
// See Phase 0 decision D11 in docs/plan.md.
const withSerwist = withSerwistInit({
  swSrc: "src/app/sw.ts",
  swDest: "public/sw.js",
  disable: process.env.NODE_ENV !== "production",
  register: false,
  reloadOnOnline: false,
  globPublicPatterns: ["images/**", "noise.png", "torn-edge.svg"],
});

export default withSerwist(nextConfig);
