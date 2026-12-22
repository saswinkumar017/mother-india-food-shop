export const ACCOUNT_PATH = "/account";

/**
 * Account links stay on the origin the user is actually browsing so preview
 * deployments and localhost do not rely on the production Site URL.
 */
export function accountRedirectUrl(origin: string): string {
  return new URL(ACCOUNT_PATH, origin).toString();
}
