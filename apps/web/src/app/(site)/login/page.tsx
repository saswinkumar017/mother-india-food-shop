"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { ArrowRight, BadgeCheck, Clock3, ShieldCheck } from "lucide-react";
import { useSession } from "@/components/session-provider";

const googleMark = (
  <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden="true">
    <path fill="#EA4335" d="M24 9.5c3.5 0 6.6 1.2 9 3.6l6.7-6.7C35.6 2.6 30.2 0 24 0 14.6 0 6.5 5.4 2.6 13.2l7.8 6.1C12.3 13.3 17.6 9.5 24 9.5Z" />
    <path fill="#4285F4" d="M46.9 24.6c0-1.6-.2-3.2-.5-4.6H24v9.1h12.9c-.6 3.1-2.4 5.7-5.1 7.5l7.9 6.1c4.6-4.2 7.2-10.5 7.2-18.1Z" />
    <path fill="#FBBC05" d="M10.4 28.7A14.5 14.5 0 0 1 9.6 24c0-1.6.3-3.2.8-4.7l-7.8-6.1A24 24 0 0 0 0 24c0 3.9.9 7.5 2.6 10.8l7.8-6.1Z" />
    <path fill="#34A853" d="M24 48c6.2 0 11.5-2 15.3-5.5l-7.9-6.1c-2.2 1.5-5 2.3-8.4 2.3-6.4 0-11.7-3.8-13.6-9.3l-7.8 6.1C6.5 42.6 14.6 48 24 48Z" />
  </svg>
);

function friendlyAuthError(error: unknown) {
  const code = typeof error === "object" && error !== null && "code" in error
    ? String((error as { code?: unknown }).code ?? "")
    : "";
  const message = error instanceof Error ? error.message : "";
  if (
    code === "auth/invalid-credential" ||
    code === "auth/wrong-password" ||
    code === "auth/user-not-found" ||
    code === "auth/invalid-login-credentials" ||
    /invalid login credentials/i.test(message)
  ) {
    return "Email or password is incorrect.";
  }
  if (code === "auth/email-already-in-use" || /already registered|already exists/i.test(message)) {
    return "That email already has an account. Sign in instead.";
  }
  if (code === "auth/weak-password" || /password should be at least|weak password/i.test(message)) {
    return "Use at least 6 characters for your password.";
  }
  if (code === "auth/invalid-email" || /invalid email/i.test(message)) {
    return "Enter a valid email address.";
  }
  if (code === "auth/user-disabled") return "This account has been disabled.";
  if (code === "auth/too-many-requests" || /rate limit|too many/i.test(message)) {
    return "Too many attempts. Wait a minute and try again.";
  }
  if (
    code === "auth/popup-closed-by-user" ||
    code === "auth/cancelled-popup-request" ||
    code === "auth/popup-blocked" ||
    /popup|closed/i.test(message)
  ) {
    return "Google sign-in was cancelled.";
  }
  if (code === "auth/network-request-failed" || /network/i.test(message)) {
    return "Could not reach the sign-in service.";
  }
  const otpMessages: Record<string, string> = {
    otp_invalid: "That code isn't right. Check the email and try again.",
    otp_expired: "That code has expired. Request a new one.",
    otp_too_many_attempts: "Too many incorrect attempts. Request a new code.",
    otp_rate_limited: "Please wait a moment before requesting another code.",
    email_unavailable: "Email verification is not available right now.",
    otp_request_failed: "Email verification is not available right now.",
    otp_session_missing: "Sign in again to request a new code.",
    otp_failed: "That code couldn't be verified. Try again.",
  };
  if (message in otpMessages) return otpMessages[message];
  return "Could not sign in. Check your details and try again.";
}

export default function LoginPage() {
  const {
    signIn, signInWithGoogle, signUp, isFirebase,
    pendingEmailOtp, verifyEmailOtp, resendEmailOtp, cancelEmailOtp,
  } = useSession();
  const router = useRouter();
  const [mode, setMode] = useState<"signin" | "signup">("signin");
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function google() {
    setBusy(true);
    setMessage("");
    try {
      await signInWithGoogle();
    } catch (error) {
      setMessage(friendlyAuthError(error));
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
      // Password sessions finish on the verification step below.
      setMessage("");
    } catch (error) {
      setMessage(friendlyAuthError(error));
    } finally {
      setBusy(false);
    }
  }

  async function verifyCode(event: React.FormEvent) {
    event.preventDefault();
    setBusy(true);
    setMessage("");
    try {
      await verifyEmailOtp(code);
      router.push("/account");
    } catch (error) {
      setMessage(friendlyAuthError(error));
    } finally {
      setBusy(false);
    }
  }

  async function resendCode() {
    setBusy(true);
    setMessage("");
    try {
      await resendEmailOtp();
      setMessage("A fresh code is on its way.");
    } catch (error) {
      setMessage(friendlyAuthError(error));
    } finally {
      setBusy(false);
    }
  }

  async function useAnotherAccount() {
    setBusy(true);
    setMessage("");
    try {
      await cancelEmailOtp();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="mi-auth-surface">
      <div className="mx-auto grid max-w-7xl items-stretch gap-6 px-4 py-12 sm:px-6 sm:py-16 lg:grid-cols-[1.04fr_0.96fr]">
        <section className="rounded-[2rem] border border-line bg-card p-6 shadow-warm sm:p-9 lg:p-10">
          <div>
            <p className="eyebrow text-brand">Your account</p>
            <h1 className="font-display mt-4 text-[clamp(2.2rem,5vw,3.4rem)] leading-[0.95] tracking-[-0.03em] text-ink">
              {mode === "signin" ? "Welcome back." : "Join the counter."}
            </h1>
            <p className="mi-auth-tamil mt-3 text-sm text-muted">
              {mode === "signin" ? "உங்கள் கணக்கிற்கு மீண்டும் வரவேற்கிறோம்." : "முன் ஆர்டர்களுக்கு ஒரு கணக்கு உருவாக்கவும்."}
            </p>
          </div>

          {pendingEmailOtp ? (
            <form onSubmit={verifyCode} className="mt-7 space-y-4">
              <p className="text-sm leading-relaxed text-muted">
                We emailed a 6-digit code to finish signing in. Enter it below to continue.
              </p>
              <label className="block">
                <span className="eyebrow text-muted">Verification code</span>
                <input
                  value={code}
                  onChange={(event) => setCode(event.target.value.replace(/[^0-9]/g, "").slice(0, 6))}
                  inputMode="numeric"
                  autoComplete="one-time-code"
                  placeholder="123456"
                  className="mt-2 min-h-12 w-full rounded-xl border border-line bg-cream/50 px-4 text-center text-lg tracking-[0.35em] text-ink outline-none transition focus:border-brand"
                />
              </label>
              {message && <p role={message === "A fresh code is on its way." ? "status" : "alert"} className="mi-auth-error">{message}</p>}
              <button type="submit" disabled={busy || code.length !== 6} className="button-primary w-full disabled:opacity-60">
                {busy ? "One moment…" : "Verify code"}
                {!busy && <ArrowRight size={16} aria-hidden />}
              </button>
              <div className="flex flex-wrap items-center justify-between gap-2 text-[12px] font-semibold text-muted">
                <button type="button" onClick={resendCode} disabled={busy} className="underline underline-offset-2 disabled:opacity-60">
                  Resend code
                </button>
                <button type="button" onClick={useAnotherAccount} disabled={busy} className="underline underline-offset-2 disabled:opacity-60">
                  Use another account
                </button>
              </div>
            </form>
          ) : (
            <>
          <div className="mt-7 grid grid-cols-2 gap-1 rounded-full border border-line bg-cream p-1" role="tablist" aria-label="Account access">
            {(["signin", "signup"] as const).map((option) => (
              <button
                key={option}
                type="button"
                role="tab"
                aria-selected={mode === option}
                onClick={() => { setMode(option); setMessage(""); }}
                className={`min-h-11 whitespace-nowrap rounded-full px-2 text-[13px] font-semibold transition sm:px-4 sm:text-sm ${mode === option ? "bg-maroon text-cream shadow-sm" : "text-muted hover:text-ink"}`}
              >
                {option === "signin" ? "Sign in" : "Create account"}
              </button>
            ))}
          </div>

          <button type="button" onClick={google} disabled={busy} className="button-secondary mt-5 w-full disabled:opacity-60">
            {googleMark} Continue with Google
          </button>

          <div className="my-6 flex items-center gap-4 text-[10px] font-semibold uppercase tracking-[0.2em] text-muted">
            <span className="h-px flex-1 bg-line" aria-hidden /> Or use email <span className="h-px flex-1 bg-line" aria-hidden />
          </div>

          <form onSubmit={submit} className="space-y-4">
            {mode === "signup" && (
              <label className="block">
                <span className="eyebrow text-muted">Your name</span>
                <input value={name} onChange={(event) => setName(event.target.value)} autoComplete="name" placeholder="Your name" className="mt-2 min-h-12 w-full rounded-xl border border-line bg-cream/50 px-4 text-sm text-ink outline-none transition focus:border-brand" />
              </label>
            )}
            <label className="block">
              <span className="eyebrow text-muted">Email address</span>
              <input type="email" required value={email} onChange={(event) => setEmail(event.target.value)} autoComplete="email" placeholder="you@example.com" className="mt-2 min-h-12 w-full rounded-xl border border-line bg-cream/50 px-4 text-sm text-ink outline-none transition focus:border-brand" />
            </label>
            <label className="block">
              <span className="eyebrow text-muted">Password</span>
              <input type="password" required value={password} onChange={(event) => setPassword(event.target.value)} autoComplete={mode === "signup" ? "new-password" : "current-password"} placeholder="At least 6 characters" className="mt-2 min-h-12 w-full rounded-xl border border-line bg-cream/50 px-4 text-sm text-ink outline-none transition focus:border-brand" />
            </label>
            {message && <p role="alert" className="mi-auth-error">{message}</p>}
            <button type="submit" disabled={busy} className="button-primary w-full disabled:opacity-60">
              {busy ? "One moment…" : mode === "signup" ? "Create my account" : "Sign in"}
              {!busy && <ArrowRight size={16} aria-hidden />}
            </button>
          </form>

          {isFirebase && <p className="mt-3 text-[11px] text-muted">Secured by Firebase. We email a 6-digit code to confirm each password sign-in.</p>}
            </>
          )}
        </section>

        <aside className="mi-auth-hero relative hidden overflow-hidden rounded-[2rem] border border-maroon/20 p-9 lg:flex lg:flex-col lg:justify-between">
          <div className="relative z-10">
            <p className="eyebrow text-marigold">Made fresh since 1998</p>
            <h2 className="font-display mt-4 max-w-sm text-[clamp(2.4rem,4vw,3.6rem)] leading-[0.98] tracking-[-0.03em] text-cream">A reason to smile.</h2>
            <p className="mt-4 max-w-sm text-sm leading-relaxed text-cream/75">Sweets, halwa and hot bakery from our family counter in Tiruchirappalli.</p>
            <ul className="mt-8 space-y-4 text-sm text-cream/85">
              <li className="flex items-center gap-3"><BadgeCheck size={18} className="text-marigold" aria-hidden />Fresh sweets, halwa and bakery from our counter</li>
              <li className="flex items-center gap-3"><Clock3 size={18} className="text-marigold" aria-hidden />Preorder for pickup when it suits you</li>
              <li className="flex items-center gap-3"><ShieldCheck size={18} className="text-marigold" aria-hidden />Your orders and details stay under your account</li>
            </ul>
          </div>
          <div className="relative z-10 mt-10 overflow-hidden rounded-2xl border border-cream/15">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              src="/images/hero-festive-sweets.jpg"
              alt="Festive sweets at Mother India"
              width={2000}
              height={1500}
              loading="lazy"
              decoding="async"
              className="h-48 w-full object-cover"
            />
          </div>
          <div className="kolam pointer-events-none absolute inset-0 opacity-[0.08]" aria-hidden />
        </aside>
      </div>
    </div>
  );
}
