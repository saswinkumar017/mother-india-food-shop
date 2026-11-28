"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useSyncExternalStore } from "react";
import {
  createUserWithEmailAndPassword,
  getIdToken,
  GoogleAuthProvider,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signInWithPopup,
  signOut,
  updateProfile,
  type User,
} from "firebase/auth";
import { getFirebaseAuth, hasFirebaseClient } from "@/lib/firebase/client";

export type DemoRole = "guest" | "regular" | "admin";

interface AuthState {
  role: DemoRole;
  name: string;
  uid: string;
  token: string | null;
  isFirebase: boolean;
}

interface SessionValue extends AuthState {
  setRole: (role: DemoRole) => void;
  signIn: (email: string, password: string) => Promise<void>;
  signInWithGoogle: () => Promise<void>;
  signUp: (email: string, password: string, name: string) => Promise<void>;
  signOutUser: () => Promise<void>;
  logout: () => void;
  api: (path: string, init?: RequestInit) => Promise<Response>;
}

const SessionContext = createContext<SessionValue | null>(null);
const names: Record<DemoRole, string> = {
  guest: "Guest", regular: "Regular customer", admin: "Shop Owner",
};
const listeners = new Set<() => void>();

function demoRole(): DemoRole {
  if (typeof window === "undefined") return "guest";
  const saved = window.localStorage.getItem("mifs-role");
  return saved === "regular" || saved === "admin" ? saved : "guest";
}

function demoState(): AuthState {
  const role = demoRole();
  return { role, name: role === "guest" ? "Guest" : role === "admin" ? "Shop Owner" : "Demo Regular", uid: role === "admin" ? "demo-admin" : "demo-regular", token: null, isFirebase: false };
}

let current: AuthState = { role: "guest", name: "Guest", uid: "guest", token: null, isFirebase: false };

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => { listeners.delete(listener); };
}

function getSnapshot(): AuthState {
  return current;
}

function getServerSnapshot(): AuthState {
  return current;
}

function publish(next: AuthState) {
  current = next;
  listeners.forEach((listener) => listener());
}

function wipeLocalData() {
  if ("caches" in window) {
    window.caches.keys().then((keys) => Promise.all(keys.filter((key) => key.startsWith("mifs-")).map((key) => window.caches.delete(key)))).catch(() => undefined);
  }
  if ("indexedDB" in window) {
    window.indexedDB.databases?.().then((databases) => databases.filter((database) => database.name?.includes("firestore")).forEach((database) => { if (database.name) window.indexedDB.deleteDatabase(database.name); })).catch(() => undefined);
  }
}

async function applyFirebaseUser(user: User | null) {
  if (!user) {
    publish(demoState());
    return;
  }
  const token = await getIdToken(user);
  // Create/refresh the server-owned user record for password and Google
  // sign-ins alike. The API verifies the token and writes Firestore.
  try {
    await fetch("/api/v1/auth/provision", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
      body: JSON.stringify({ name: user.displayName ?? user.email?.split("@")[0] ?? "Customer" }),
      cache: "no-store",
    });
  } catch {
    // The authenticated session still works when provisioning is offline.
  }
  let role: DemoRole = "regular";
  let displayName = user.displayName ?? user.email?.split("@")[0] ?? "Customer";
  try {
    const response = await fetch("/api/v1/me", {
      headers: { Authorization: `Bearer ${token}` },
      cache: "no-store",
    });
    if (response.ok) {
      const data = await response.json() as { session?: { role?: string }; customer?: { name?: string } };
      if (data.session?.role === "admin") role = "admin";
      if (data.customer?.name) displayName = data.customer.name;
    }
  } catch {
    // Keep the Firebase identity even if the role lookup is temporarily offline.
  }
  publish({ role, name: displayName, uid: user.uid, token, isFirebase: true });
}

export function SessionProvider({ children }: { children: React.ReactNode }) {
  const state = useSyncExternalStore(subscribe, getSnapshot, getServerSnapshot);

  useEffect(() => {
    if (!hasFirebaseClient) return;
    let active = true;
    let unsubscribe = () => {};
    void (async () => {
      const auth = getFirebaseAuth();
      unsubscribe = onAuthStateChanged(auth, (user) => {
        if (!active) return;
        void applyFirebaseUser(user);
      });
    })();
    return () => { active = false; unsubscribe(); };
  }, []);

  const setRole = useCallback((next: DemoRole) => {
    window.localStorage.setItem("mifs-role", next);
    window.localStorage.removeItem("mifs-token");
    const role = next;
    publish({ role, name: names[role], uid: role === "admin" ? "demo-admin" : "demo-regular", token: null, isFirebase: false });
  }, []);

  const signIn = useCallback(async (email: string, password: string) => {
    if (!hasFirebaseClient) throw new Error("email_password_not_configured");
    await signInWithEmailAndPassword(getFirebaseAuth(), email, password);
  }, []);

  const signInWithGoogle = useCallback(async () => {
    if (!hasFirebaseClient) throw new Error("google_signin_not_configured");
    const provider = new GoogleAuthProvider();
    provider.setCustomParameters({ prompt: "select_account" });
    await signInWithPopup(getFirebaseAuth(), provider);
  }, []);

  const signUp = useCallback(async (email: string, password: string, name: string) => {
    if (!hasFirebaseClient) throw new Error("email_password_not_configured");
    const auth = getFirebaseAuth();
    const credential = await createUserWithEmailAndPassword(auth, email, password);
    if (name) await updateProfile(credential.user, { displayName: name });
    await applyFirebaseUser(credential.user);
  }, []);

  const signOutUser = useCallback(async () => {
    if (hasFirebaseClient) await signOut(getFirebaseAuth());
    window.localStorage.removeItem("mifs-role");
    wipeLocalData();
    publish(demoState());
  }, []);

  const logout = useCallback(() => {
    window.localStorage.removeItem("mifs-role");
    window.localStorage.removeItem("mifs-token");
    wipeLocalData();
    publish(demoState());
  }, []);

  const api = useCallback((path: string, init: RequestInit = {}) => {
    const headers = new Headers(init.headers);
    headers.set("Content-Type", "application/json");
    if (current.token) {
      headers.set("Authorization", `Bearer ${current.token}`);
    } else if (current.role !== "guest") {
      headers.set("x-demo-role", current.role);
      headers.set("x-demo-uid", current.uid);
    }
    return fetch(`/api/v1${path}`, { ...init, headers, cache: "no-store" });
  }, []);

  const value = useMemo(() => ({
    ...state,
    setRole, signIn, signInWithGoogle, signUp, signOutUser, logout, api,
  }), [state, setRole, signIn, signInWithGoogle, signUp, signOutUser, logout, api]);

  return <SessionContext.Provider value={value}>{children}</SessionContext.Provider>;
}

export function useSession() {
  const context = useContext(SessionContext);
  if (!context) throw new Error("useSession must be used inside SessionProvider");
  return context;
}
