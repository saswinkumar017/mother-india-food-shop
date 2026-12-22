const DEFAULT_WORKER_API_BASE_URL = "https://mother-india-api-dev.robertgill1604.workers.dev";

/** Shared API boundary. Empty means the Next.js same-origin rewrite. */
const configuredApiBase = (process.env.NEXT_PUBLIC_API_BASE_URL || DEFAULT_WORKER_API_BASE_URL).replace(/\/$/, "");

/**
 * Browsers must call the same-origin `/api/v1` path so Next's rewrite proxies
 * the Worker request. Calling the Worker directly bypasses that rewrite and
 * fails CORS because the Worker does not emit `Access-Control-Allow-Origin`.
 * Server-side callers still use the configured absolute URL.
 */
export const API_BASE_URL = typeof window === "undefined" ? configuredApiBase : "";
export const ASSET_BASE_URL = (process.env.NEXT_PUBLIC_ASSET_BASE_URL ?? "").replace(/\/$/, "");
