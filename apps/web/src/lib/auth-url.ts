export const ACCOUNT_PATH = "/account";

/**
 * Google OAuth must return to the origin the user is actually browsing so
 * preview deployments and localhost do not rely on the production Site URL.
 */
export function accountRedirectUrl(origin: string): string {
  return new URL(ACCOUNT_PATH, origin).toString();
}

/**
 * Implicit OAuth puts tokens in the URL fragment. Remove that fragment once
 * the session is established, while leaving unrelated in-page anchors intact.
 */
export function withoutAuthFragment(pathname: string, search: string, hash: string): string {
  const base = `${pathname}${search}`;
  if (!hash || hash === "#") return `${base}${hash}`;
  const params = new URLSearchParams(hash.slice(1));
  if (!params.has("access_token") && !params.has("refresh_token")) return `${base}${hash}`;
  return base;
}

export function clearAuthFragment(): void {
  if (typeof window === "undefined") return;
  const { pathname, search, hash } = window.location;
  const next = withoutAuthFragment(pathname, search, hash);
  if (next === `${pathname}${search}${hash}`) return;
  window.history.replaceState(window.history.state, "", next);
}
