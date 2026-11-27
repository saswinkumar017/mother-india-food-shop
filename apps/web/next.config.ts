import type { NextConfig } from "next";
import withSerwistInit from "@serwist/next";

const nextConfig: NextConfig = {
  reactStrictMode: true,
  agentRules: false,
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
