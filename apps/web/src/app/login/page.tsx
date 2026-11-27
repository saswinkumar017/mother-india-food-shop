"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { useSession } from "@/components/session-provider";

export default function LoginPage() {
  const { signIn, signInWithGoogle, signUp, setRole, isFirebase, role } = useSession();
  const router = useRouter();
  const [mode, setMode] = useState<"signin" | "signup">("signin");
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function google() {
    setBusy(true);
    setMessage("");
    try {
      await signInWithGoogle();
      router.push("/account");
    } catch (error) {
      const code = error instanceof Error ? error.message : "google_signin_failed";
      setMessage(code === "auth/popup-closed-by-user" ? "Google sign-in was cancelled." : "Google sign-in is unavailable right now. Use email and password instead.");
    } finally {
      setBusy(false);
    }
  }

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    setBusy(true);
    setMessage("");
    try {
      if (mode === "signup") await signUp(email, password, name);
      else await signIn(email, password);
      router.push("/account");
    } catch (error) {
      const code = error instanceof Error ? error.message : "auth_failed";
      const friendly: Record<string, string> = {
        "auth/invalid-email": "Enter a valid email address.",
        "auth/missing-password": "Enter your password.",
        "auth/weak-password": "Use at least 6 characters.",
        "auth/email-already-in-use": "That email already has an account. Sign in instead.",
        "auth/invalid-credential": "Email or password is incorrect.",
        "auth/user-not-found": "No account found for that email.",
        "auth/wrong-password": "Email or password is incorrect.",
      };
      setMessage(friendly[code] ?? "Could not sign in. Please try again.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="mx-auto flex max-w-xl flex-col justify-center px-4 py-16 sm:px-6">
      <div className="rounded-[2rem] border border-line bg-card p-8 shadow-warm sm:p-12">
        <p className="eyebrow text-brand">{mode === "signin" ? "Sign in" : "Create account"}</p>
        <h1 className="font-display mt-4 text-4xl leading-none">
          {mode === "signin" ? "Welcome back." : "Join the counter."}
        </h1>
        <p className="mt-3 text-sm text-muted">
          {mode === "signin"
            ? "Use the email and password you registered with."
            : "Make an account to preorder. Regular prices need in-person approval."}
        </p>

        <div className="mt-6 flex gap-2" role="tablist" aria-label="Authentication mode">
          {(["signin", "signup"] as const).map((option) => (
            <button key={option} type="button" role="tab" aria-selected={mode === option} onClick={() => { setMode(option); setMessage(""); }} className={`min-h-11 flex-1 rounded-xl border px-4 text-sm ${mode === option ? "border-maroon bg-maroon text-cream" : "border-line bg-cream text-ink"}`}>
              {option === "signin" ? "Sign in" : "Create account"}
            </button>
          ))}
        </div>

        <button type="button" onClick={google} disabled={busy} className="mt-6 flex min-h-11 w-full items-center justify-center gap-3 rounded-xl border border-line bg-cream text-sm font-semibold transition hover:border-brand disabled:opacity-60">
          <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden="true">
            <path fill="#EA4335" d="M24 9.5c3.5 0 6.6 1.2 9 3.6l6.7-6.7C35.6 2.6 30.2 0 24 0 14.6 0 6.5 5.4 2.6 13.2l7.8 6.1C12.3 13.3 17.6 9.5 24 9.5Z" />
            <path fill="#4285F4" d="M46.9 24.6c0-1.6-.2-3.2-.5-4.6H24v9.1h12.9c-.6 3.1-2.4 5.7-5.1 7.5l7.9 6.1c4.6-4.2 7.2-10.5 7.2-18.1Z" />
            <path fill="#FBBC05" d="M10.4 28.7A14.5 14.5 0 0 1 9.6 24c0-1.6.3-3.2.8-4.7l-7.8-6.1A24 24 0 0 0 0 24c0 3.9.9 7.5 2.6 10.8l7.8-6.1Z" />
            <path fill="#34A853" d="M24 48c6.2 0 11.5-2 15.3-5.5l-7.9-6.1c-2.2 1.5-5 2.3-8.4 2.3-6.4 0-11.7-3.8-13.6-9.3l-7.8 6.1C6.5 42.6 14.6 48 24 48Z" />
          </svg>
          Continue with Google
        </button>

        <div className="my-6 flex items-center gap-3 text-xs text-muted">
          <span className="h-px flex-1 bg-line" /> or use email <span className="h-px flex-1 bg-line" />
        </div>

        <form className="space-y-5" onSubmit={submit}>
          {mode === "signup" && (
            <label className="block text-sm font-medium">Your name
              <input value={name} onChange={(event) => setName(event.target.value)} autoComplete="name" className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-4" placeholder="Your name" />
            </label>
          )}
          <label className="block text-sm font-medium">Email address
            <input type="email" required value={email} onChange={(event) => setEmail(event.target.value)} autoComplete="email" className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-4" placeholder="you@example.com" />
          </label>
          <label className="block text-sm font-medium">Password
            <input type="password" required minLength={6} value={password} onChange={(event) => setPassword(event.target.value)} autoComplete={mode === "signup" ? "new-password" : "current-password"} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-4" placeholder="At least 6 characters" />
          </label>
          <button type="submit" disabled={busy} className="button-primary w-full disabled:opacity-60">
            {busy ? "Please wait…" : mode === "signup" ? "Create account →" : "Sign in →"}
          </button>
        </form>

        {message && <p role="alert" className="mt-4 rounded-xl bg-brand/10 p-3 text-sm text-brand">{message}</p>}
        {isFirebase && <p role="status" className="mt-4 text-xs text-leaf">Signed in with email and password as {email || "your account"}.</p>}

        <div className="mt-8 border-t border-line pt-6">
          <p className="eyebrow text-muted">Just looking around?</p>
          <div className="mt-3 flex gap-2">
            {(["guest", "regular", "admin"] as const).map((option) => (
              <button key={option} type="button" onClick={() => { setRole(option); router.push(option === "admin" ? "/admin" : option === "regular" ? "/account" : "/"); }} className={`min-h-11 flex-1 rounded-xl border px-2 text-xs ${role === option && !isFirebase ? "border-maroon bg-maroon text-cream" : "border-line bg-cream text-ink"}`}>
                {option === "regular" ? "Demo regular" : option === "admin" ? "Demo admin" : "Continue as guest"}
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
