"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useSyncExternalStore } from "react";
import {
  GoogleAuthProvider,
  createUserWithEmailAndPassword,
  onIdTokenChanged,
  sendEmailVerification,
  signInWithEmailAndPassword,
  signInWithPopup,
  signOut as firebaseSignOut,
  updateProfile,
  type User,
} from "firebase/auth";
import { getFirebaseAuth } from "@/lib/firebase";
import { API_BASE_URL } from "@/lib/api-config";

export type SessionRole = "guest" | "regular" | "admin";

interface AuthState {
  role: SessionRole;
  name: string;
  uid: string;
  token: string | null;
  isFirebase: boolean;
  /** False until the stored session has been read, so the header never flashes "Sign in". */
  ready: boolean;
  /** False until `/me` confirms the role, so admin pages do not flash the access gate. */
  roleReady: boolean;
  /** True while a password session still needs its emailed six-digit code. */
  pendingEmailOtp: boolean;
}

interface SessionValue extends AuthState {
  signIn: (email: string, password: string) => Promise<void>;
  signInWithGoogle: () => Promise<void>;
  signUp: (email: string, password: string, name: string) => Promise<void>;
  signOutUser: () => Promise<void>;
  logout: () => void;
  verifyEmailOtp: (code: string) => Promise<void>;
  resendEmailOtp: () => Promise<void>;
  cancelEmailOtp: () => Promise<void>;
  api: (path: string, init?: RequestInit) => Promise<Response>;
}

const SessionContext = createContext<SessionValue | null>(null);
const listeners = new Set<() => void>();

function signedOutState(): AuthState {
  return {
    role: "guest",
    name: "Guest",
    uid: "guest",
    token: null,
    isFirebase: false,
    ready: true,
    roleReady: true,
    pendingEmailOtp: false,
  };
}

const RESOLVING_STATE: AuthState = { ...signedOutState(), ready: false };
let current: AuthState = RESOLVING_STATE;
let authVersion = 0;

const EMAIL_OTP_TOKEN_KEY = "mifs_email_otp_token";
const EMAIL_OTP_PENDING_KEY = "mifs_email_otp_pending";

function readStoredEmailOtpToken(): string {
  if (typeof window === "undefined") return "";
  return window.localStorage.getItem(EMAIL_OTP_TOKEN_KEY) ?? "";
}

function clearStoredEmailOtp(): void {
  if (typeof window === "undefined") return;
  window.localStorage.removeItem(EMAIL_OTP_TOKEN_KEY);
  window.localStorage.removeItem(EMAIL_OTP_PENDING_KEY);
}

async function sendEmailOtpRequest(token: string, email: string): Promise<Response> {
  return fetch(`${API_BASE_URL}/api/v1/auth/email-otp/request`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
      "Idempotency-Key": crypto.randomUUID(),
    },
    body: JSON.stringify({ email }),
    cache: "no-store",
  });
}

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

/** A fresh token is obtained for every request; `forceRefresh` mints a new one. */
async function getIdToken(forceRefresh = false): Promise<string | null> {
  const user = getFirebaseAuth()?.currentUser;
  if (!user) return null;
  try {
    return forceRefresh ? await user.getIdToken(true) : await user.getIdToken();
  } catch {
    return null;
  }
}

/** Role and display name come from the server, never from provider claims. */
async function applyFirebaseUser(user: User | null) {
  const version = ++authVersion;
  if (!user) {
    publish(signedOutState());
    return;
  }

  let token: string | null = null;
  try {
    token = await user.getIdToken();
  } catch {
    token = null;
  }
  if (version !== authVersion) return;
  const fallbackName = user.displayName || user.email?.split("@")[0] || "Customer";

  // Publish the authenticated identity as soon as Firebase has a user.
  // The authoritative role arrives from /me, but no signed-in visitor should
  // ever see a "Sign in" control while that request is in flight.
  publish({
    role: "regular",
    name: fallbackName,
    uid: user.uid,
    token,
    isFirebase: true,
    ready: true,
    roleReady: false,
    pendingEmailOtp: false,
  });

  if (!token) {
    // Keep the signed-in identity and stop waiting when offline; the API will
    // still reject unauthenticated requests until a token can be refreshed.
    if (version === authVersion) publish({ ...current, roleReady: true });
    return;
  }

  try {
    const meHeaders: Record<string, string> = { Authorization: `Bearer ${token}` };
    const storedOtpToken = readStoredEmailOtpToken();
    if (storedOtpToken) meHeaders["X-Email-Otp-Token"] = storedOtpToken;
    const response = await fetch(`${API_BASE_URL}/api/v1/me`, {
      headers: meHeaders,
      cache: "no-store",
    });
    if (version !== authVersion) return;
    if (response.status === 401) {
      let code = "";
      try {
        const body = (await response.json()) as { error?: unknown };
        code = typeof body.error === "string" ? body.error : "";
      } catch {
        code = "";
      }
      if (version !== authVersion) return;
      if (code === "email_otp_required" && user.email) {
        window.localStorage.removeItem(EMAIL_OTP_TOKEN_KEY);
        if (window.localStorage.getItem(EMAIL_OTP_PENDING_KEY) !== user.uid) {
          window.localStorage.setItem(EMAIL_OTP_PENDING_KEY, user.uid);
          await sendEmailOtpRequest(token, user.email).catch(() => undefined);
          if (version !== authVersion) return;
        }
        publish({
          role: "guest",
          name: fallbackName,
          uid: user.uid,
          token,
          isFirebase: true,
          ready: true,
          roleReady: true,
          pendingEmailOtp: true,
        });
        return;
      }
      clearStoredEmailOtp();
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
      const uid = data.session?.uid || user.uid;
      if (version !== authVersion) return;
      publish({ role, name, uid, token, isFirebase: true, ready: true, roleReady: true, pendingEmailOtp: false });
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
  const suppressingSignUp = useRef(false);

  useEffect(() => {
    const auth = getFirebaseAuth();
    if (!auth) {
      publish(signedOutState());
      return;
    }
    let active = true;

    // Never leave the header in limbo if storage or the role lookup stalls.
    const settle = window.setTimeout(() => {
      if (!active) return;
      if (!current.ready) publish(signedOutState());
      else if (!current.roleReady) publish({ ...current, roleReady: true });
    }, 4000);

    // onIdTokenChanged fires once Firebase restores a persisted session, and
    // again on sign-in, sign-out, user updates and token refresh. Events fired
    // while signUp is still setting the display name are skipped so the first
    // /me request sees the finished profile.
    const unsubscribe = onIdTokenChanged(auth, (user) => {
      if (!active || suppressingSignUp.current) return;
      window.clearTimeout(settle);
      void applyFirebaseUser(user);
    });

    return () => {
      active = false;
      window.clearTimeout(settle);
      unsubscribe();
    };
  }, []);

  const signIn = useCallback(async (email: string, password: string) => {
    const auth = getFirebaseAuth();
    if (!auth) throw new Error("email_password_not_configured");
    await signInWithEmailAndPassword(auth, email, password);
  }, []);

  const signInWithGoogle = useCallback(async () => {
    const auth = getFirebaseAuth();
    if (!auth) throw new Error("google_signin_not_configured");
    await signInWithPopup(auth, new GoogleAuthProvider());
  }, []);

  const signUp = useCallback(async (email: string, password: string, name: string) => {
    const auth = getFirebaseAuth();
    if (!auth) throw new Error("email_password_not_configured");
    suppressingSignUp.current = true;
    try {
      const { user } = await createUserWithEmailAndPassword(auth, email, password);
      const displayName = name.trim();
      if (displayName) await updateProfile(user, { displayName });
      // Email verification is best-effort: Firebase keeps the account signed
      // in immediately, so a mail error must not strand the new customer.
      await sendEmailVerification(user).catch(() => undefined);
      // Refresh the ID token so its name claim is present when the Worker
      // provisions the customer record on the first /me request.
      await user.getIdToken(true).catch(() => undefined);
      await applyFirebaseUser(user);
    } finally {
      suppressingSignUp.current = false;
    }
  }, []);

  const signOutUser = useCallback(async () => {
    const auth = getFirebaseAuth();
    try {
      if (auth) await firebaseSignOut(auth);
    } finally {
      authVersion += 1;
      clearStoredEmailOtp();
      wipeLocalData();
      publish(signedOutState());
    }
  }, []);

  const logout = useCallback(() => {
    authVersion += 1;
    clearStoredEmailOtp();
    wipeLocalData();
    publish(signedOutState());
  }, []);

  const verifyEmailOtp = useCallback(async (code: string) => {
    const user = getFirebaseAuth()?.currentUser;
    const token = await getIdToken();
    if (!user || !token) throw new Error("otp_session_missing");
    const response = await fetch(`${API_BASE_URL}/api/v1/auth/email-otp/verify`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
        "Idempotency-Key": crypto.randomUUID(),
      },
      body: JSON.stringify({ code: code.trim() }),
      cache: "no-store",
    });
    const data = (await response.json().catch(() => ({}))) as { emailOtpToken?: unknown; error?: unknown };
    if (!response.ok || typeof data.emailOtpToken !== "string" || !data.emailOtpToken) {
      throw new Error(typeof data.error === "string" ? data.error : "otp_failed");
    }
    window.localStorage.setItem(EMAIL_OTP_TOKEN_KEY, data.emailOtpToken);
    window.localStorage.removeItem(EMAIL_OTP_PENDING_KEY);
    await applyFirebaseUser(user);
  }, []);

  const resendEmailOtp = useCallback(async () => {
    const user = getFirebaseAuth()?.currentUser;
    const token = await getIdToken();
    if (!user || !token) throw new Error("otp_session_missing");
    const response = await sendEmailOtpRequest(token, user.email ?? "");
    if (!response.ok) {
      const data = (await response.json().catch(() => ({}))) as { error?: unknown };
      throw new Error(typeof data.error === "string" ? data.error : "otp_request_failed");
    }
  }, []);

  const cancelEmailOtp = useCallback(async () => {
    await signOutUser();
  }, [signOutUser]);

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
    const emailOtpToken = readStoredEmailOtpToken();
    if (emailOtpToken) {
      headers.set("X-Email-Otp-Token", emailOtpToken);
    }
    const url = `${API_BASE_URL}/api/v1${path}`;
    const response = await fetch(url, { ...init, headers, cache: "no-store" });
    if (response.status !== 401) return response;

    // The Worker rejected the token (revocation, clock skew or an early
    // expiry). Force one refresh and replay the same idempotent request.
    const refreshed = await getIdToken(true);
    if (!refreshed) return response;
    const retryHeaders = new Headers(headers);
    retryHeaders.set("Authorization", `Bearer ${refreshed}`);
    return fetch(url, { ...init, headers: retryHeaders, cache: "no-store" });
  }, []);

  const value = useMemo(() => ({
    ...state,
    signIn, signInWithGoogle, signUp, signOutUser, logout,
    verifyEmailOtp, resendEmailOtp, cancelEmailOtp, api,
  }), [state, signIn, signInWithGoogle, signUp, signOutUser, logout, verifyEmailOtp, resendEmailOtp, cancelEmailOtp, api]);

  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>;
}

export function useSession() {
  const context = useContext(SessionContext);
  if (!context) throw new Error("useSession must be used inside SessionProvider");
  return context;
}
