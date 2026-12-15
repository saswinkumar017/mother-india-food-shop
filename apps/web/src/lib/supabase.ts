import { createClient, type SupabaseClient } from "@supabase/supabase-js";

const url = (process.env.NEXT_PUBLIC_SUPABASE_URL ?? "").replace(/\/$/, "");
const publishableKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ?? "";

let client: SupabaseClient | null = null;

/** Public browser client. Never add a service-role key here. */
export function getSupabase(): SupabaseClient | null {
  if (!url || !publishableKey) return null;
  if (!client) client = createClient(url, publishableKey, { auth: { persistSession: true, autoRefreshToken: true } });
  return client;
}

export const hasSupabase = Boolean(url && publishableKey);
