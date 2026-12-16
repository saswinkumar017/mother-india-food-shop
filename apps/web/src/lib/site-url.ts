/**
 * Resolves the public origin used for generated metadata and canonical URLs.
 *
 * Precedence:
 * 1. `NEXT_PUBLIC_SITE_URL` when it is a valid absolute http(s) URL for this
 *    environment (loopback URLs are accepted only in local development).
 * 2. Vercel system URLs: `VERCEL_PROJECT_PRODUCTION_URL` for Production and
 *    `VERCEL_URL` for Preview/deployment builds (always normalized to https).
 * 3. `http://localhost:3000` only when running in development.
 *
 * Production builds without valid configuration return `undefined` rather than
 * leaking localhost into rendered metadata.
 */

type SiteEnv = Record<string, string | undefined>;

const LOCAL_DEV_SITE_URL = "http://localhost:3000";

function isLoopbackHost(hostname: string): boolean {
  const host = hostname.toLowerCase();
  return host === "localhost"
    || host.endsWith(".localhost")
    || host === "0.0.0.0"
    || host === "::1"
    || host === "[::1]"
    || host.startsWith("127.");
}

function isDevelopment(env: SiteEnv): boolean {
  return env.NODE_ENV === "development" || env.VERCEL_ENV === "development";
}

function isVercel(env: SiteEnv): boolean {
  return env.VERCEL === "1" || Boolean(env.VERCEL_ENV?.trim());
}

/** Parses an explicitly configured absolute URL; `NEXT_PUBLIC_SITE_URL` must carry a scheme. */
function parseConfiguredSiteUrl(raw: string | undefined): URL | null {
  const value = raw?.trim();
  if (!value) return null;
  try {
    const url = new URL(value);
    if ((url.protocol !== "http:" && url.protocol !== "https:") || !url.hostname) return null;
    return new URL(url.origin);
  } catch {
    return null;
  }
}

/** Vercel provides hostnames without a scheme; always expose them over https. */
function parseVercelHost(raw: string | undefined): URL | null {
  const value = raw?.trim().replace(/^https?:\/\//i, "").replace(/\/.*$/, "");
  if (!value) return null;
  try {
    const url = new URL(`https://${value}`);
    if (!url.hostname || isLoopbackHost(url.hostname)) return null;
    return new URL(url.origin);
  } catch {
    return null;
  }
}

export function getSiteUrl(env: SiteEnv = process.env): URL | undefined {
  const development = isDevelopment(env);
  const configured = parseConfiguredSiteUrl(env.NEXT_PUBLIC_SITE_URL);
  const configuredAllowed = configured !== null && (development
    ? configured.protocol === "http:" || configured.protocol === "https:"
    : configured.protocol === "https:" && !isLoopbackHost(configured.hostname));
  if (configured && configuredAllowed) {
    return configured;
  }

  if (!development && isVercel(env)) {
    const productionHost = parseVercelHost(env.VERCEL_PROJECT_PRODUCTION_URL);
    const deploymentHost = parseVercelHost(env.VERCEL_URL);
    const vercelEnv = env.VERCEL_ENV?.trim().toLowerCase();
    const resolved = vercelEnv === "production"
      ? productionHost ?? deploymentHost
      : deploymentHost ?? productionHost;
    if (resolved) return resolved;
  }

  return development ? new URL(LOCAL_DEV_SITE_URL) : undefined;
}
