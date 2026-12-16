"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useSyncExternalStore } from "react";
import type { Session as SupabaseSession } from "@supabase/supabase-js";
import { getSupabase } from "@/lib/supabase";
import { API_BASE_URL } from "@/lib/api-config";
import { accountRedirectUrl, clearAuthFragment } from "@/lib/auth-url";

export type SessionRole = "guest" | "regular" | "admin";

interface AuthState {
  role: SessionRole;
  name: string;
  uid: string;
  token: string | null;
  isSupabase: boolean;
  /** False until the stored session has been read, so the header never flashes "Sign in". */
  ready: boolean;
  /** False until `/me` confirms the role, so admin pages do not flash the access gate. */
  roleReady: boolean;
}

interface SessionValue extends AuthState {
  signIn: (email: string, password: string) => Promise<void>;
  signInWithGoogle: () => Promise<void>;
  signUp: (email: string, password: string, name: string) => Promise<void>;
  signOutUser: () => Promise<void>;
  logout: () => void;
  api: (path: string, init?: RequestInit) => Promise<Response>;
}

const SessionContext = createContext<SessionValue | null>(null);
const listeners = new Set<() => void>();

function signedOutState(): AuthState {
  return { role: "guest", name: "Guest", uid: "guest", token: null, isSupabase: false, ready: true, roleReady: true };
}

const RESOLVING_STATE: AuthState = { ...signedOutState(), ready: false };
let current: AuthState = RESOLVING_STATE;
let authVersion = 0;

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => { listeners.delete(listener); };
}

function getSnapshot(): AuthState {
  return current;
}

function getServerSnapshot(): AuthState {
  return RESOLVING_STATE;
}

function publish(next: AuthState) {
  current = next;
  listeners.forEach((listener) => listener());
}

/** Remove app-owned caches and local databases without touching provider state. */
function wipeLocalData() {
  if ("caches" in window) {
    window.caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => key.startsWith("mifs-")).map((key) => window.caches.delete(key))))
      .catch(() => undefined);
  }
  if ("indexedDB" in window) {
    window.indexedDB.databases?.()
      .then((databases) => Promise.all(databases.map((database) => new Promise<void>((resolve) => {
        if (!database.name) { resolve(); return; }
        const request = window.indexedDB.deleteDatabase(database.name);
        request.onsuccess = () => resolve();
        request.onerror = () => resolve();
        request.onblocked = () => resolve();
      }))))
      .catch(() => undefined);
  }
}

function roleFrom(value: unknown): SessionRole {
  return value === "admin" || value === "regular" ? value : "guest";
}

/** A fresh token is obtained for every request; sessions may refresh at any time. */
async function getIdToken(): Promise<string | null> {
  const supabase = getSupabase();
  if (!supabase) return null;
  try {
    const { data } = await supabase.auth.getSession();
    return data.session?.access_token ?? null;
  } catch {
    return null;
  }
}

/** Role and display name come from the server, never from provider claims. */
async function applySupabaseSession(session: SupabaseSession | null) {
  const version = ++authVersion;
  if (!session) {
    publish(signedOutState());
    return;
  }

  const token = session.access_token;
  const user = session.user;
  if (!user) {
    publish(signedOutState());
    return;
  }
  // The implicit OAuth callback carries the session in the URL fragment; once
  // Supabase has restored the session, remove the tokens from browser history.
  clearAuthFragment();
  const metadata = user.user_metadata ?? {};
  const fallbackName = typeof metadata.name === "string" && metadata.name
    ? metadata.name
    : user.email?.split("@")[0] ?? "Customer";

  // Publish the authenticated identity as soon as the stored session is known.
  // The authoritative role arrives from /me, but no signed-in visitor should
  // ever see a "Sign in" control while that request is in flight.
  publish({
    role: "regular",
    name: fallbackName,
    uid: user.id,
    token,
    isSupabase: true,
    ready: true,
    roleReady: false,
  });

  try {
    const response = await fetch(`${API_BASE_URL}/api/v1/me`, {
      headers: { Authorization: `Bearer ${token}` },
      cache: "no-store",
    });
    if (version !== authVersion) return;
    if (response.status === 401) {
      publish(signedOutState());
      return;
    }
    if (response.ok) {
      const data = await response.json() as {
        session?: { role?: unknown; uid?: string; name?: string };
        customer?: { name?: string } | null;
      };
      const role = roleFrom(data.session?.role);
      const name = data.customer?.name || data.session?.name || fallbackName;
      const uid = data.session?.uid || user.id;
      if (version !== authVersion) return;
      publish({ role, name, uid, token, isSupabase: true, ready: true, roleReady: true });
    } else {
      // Keep the provisional customer identity but stop waiting on the gate.
      if (version === authVersion) publish({ ...current, roleReady: true });
    }
  } catch {
    // Keep the authenticated identity when the role lookup is temporarily offline.
    if (version === authVersion) publish({ ...current, roleReady: true });
  }
}

export function SessionProvider({ children }: { children: React.ReactNode }) {
  const state = useSyncExternalStore(subscribe, getSnapshot, getServerSnapshot);

  useEffect(() => {
    const supabase = getSupabase();
    if (!supabase) {
      publish(signedOutState());
      return;
    }
    let active = true;
    let bootstrapped = false;
    let authEventSeen = false;

    // Never leave the header in limbo if storage or the role lookup stalls.
    const settle = window.setTimeout(() => {
      if (!active) return;
      if (!current.ready) publish(signedOutState());
      else if (!current.roleReady) publish({ ...current, roleReady: true });
    }, 4000);

    // The OAuth code exchange can finish before onAuthStateChange subscribes,
    // so seed from the stored session as well. Without this, the first render
    // after a Google redirect shows the signed-out header until a reload.
    supabase.auth.getSession()
      .then(({ data }) => {
        if (!active) return;
        bootstrapped = true;
        // A real auth event that arrived while storage was being read is newer.
        if (authEventSeen) return;
        return applySupabaseSession(data.session);
      })
      .catch(() => {
        if (active) publish(signedOutState());
      })
      .finally(() => window.clearTimeout(settle));

    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
      if (!active) return;
      // The seeded getSession() above is authoritative for the first paint.
      if (event === "INITIAL_SESSION" && !bootstrapped) return;
      authEventSeen = true;
      void applySupabaseSession(session);
    });
    return () => {
      active = false;
      window.clearTimeout(settle);
      subscription.unsubscribe();
    };
  }, []);

  const signIn = useCallback(async (email: string, password: string) => {
    const supabase = getSupabase();
    if (!supabase) throw new Error("email_password_not_configured");
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) throw error;
  }, []);

  const signInWithGoogle = useCallback(async () => {
    const supabase = getSupabase();
    if (!supabase) throw new Error("google_signin_not_configured");
    const { error } = await supabase.auth.signInWithOAuth({
      provider: "google",
      options: { redirectTo: accountRedirectUrl(window.location.origin) },
    });
    if (error) throw error;
  }, []);

  const signUp = useCallback(async (email: string, password: string, name: string) => {
    const supabase = getSupabase();
    if (!supabase) throw new Error("email_password_not_configured");
    const { error } = await supabase.auth.signUp({
      email,
      password,
      options: { data: name ? { name } : undefined },
    });
    if (error) throw error;
  }, []);

  const signOutUser = useCallback(async () => {
    const supabase = getSupabase();
    if (supabase) await supabase.auth.signOut();
    authVersion += 1;
    wipeLocalData();
    publish(signedOutState());
  }, []);

  const logout = useCallback(() => {
    authVersion += 1;
    wipeLocalData();
    publish(signedOutState());
  }, []);

  const api = useCallback(async (path: string, init: RequestInit = {}) => {
    const headers = new Headers(init.headers);
    headers.set("Content-Type", "application/json");
    // Every mutation is idempotent server-side; generate a key when the caller has no retry key of its own.
    const method = (init.method ?? "GET").toUpperCase();
    if (method !== "GET" && method !== "HEAD" && !headers.has("Idempotency-Key")) {
      headers.set("Idempotency-Key", crypto.randomUUID());
    }
    const token = await getIdToken();
    if (token) {
      headers.set("Authorization", `Bearer ${token}`);
    }
    return fetch(`${API_BASE_URL}/api/v1${path}`, { ...init, headers, cache: "no-store" });
  }, []);

  const value = useMemo(() => ({
    ...state,
    signIn, signInWithGoogle, signUp, signOutUser, logout, api,
  }), [state, signIn, signInWithGoogle, signUp, signOutUser, logout, api]);

  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>;
}

export function useSession() {
  const context = useContext(SessionContext);
  if (!context) throw new Error("useSession must be used inside SessionProvider");
  return context;
}
