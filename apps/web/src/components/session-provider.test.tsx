import { useEffect } from "react";
import { act, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { SessionProvider, useSession } from "@/components/session-provider";

const mocks = vi.hoisted(() => {
  type AuthListener = (user: unknown) => void;
  const authListeners = new Set<AuthListener>();
  const user = {
    uid: "uid-1",
    email: "owner@example.com",
    displayName: "Owner",
    getIdToken: vi.fn(async () => "token-1"),
  };
  const auth = { currentUser: user as typeof user | null };
  return {
    authListeners,
    auth,
    user,
    onIdTokenChanged: vi.fn((...args: unknown[]) => {
      const listener = args[1] as AuthListener;
      authListeners.add(listener);
      return () => { authListeners.delete(listener); };
    }),
    signInWithEmailAndPassword: vi.fn<
      (auth: unknown, email: string, password: string) => Promise<{ user: typeof user }>
    >(),
    signInWithPopup: vi.fn<(auth: unknown, provider: unknown) => Promise<{ user: typeof user }>>(),
    createUserWithEmailAndPassword: vi.fn<
      (auth: unknown, email: string, password: string) => Promise<{ user: typeof user }>
    >(),
    updateProfile: vi.fn<(user: unknown, profile: unknown) => Promise<void>>(),
    sendEmailVerification: vi.fn<(user: unknown) => Promise<void>>(),
    signOut: vi.fn<(auth: unknown) => Promise<void>>(),
    GoogleAuthProvider: class GoogleAuthProvider {
      readonly providerId = "google.com";
    },
  };
});

vi.mock("firebase/auth", () => ({
  onIdTokenChanged: mocks.onIdTokenChanged,
  signInWithEmailAndPassword: mocks.signInWithEmailAndPassword,
  signInWithPopup: mocks.signInWithPopup,
  createUserWithEmailAndPassword: mocks.createUserWithEmailAndPassword,
  updateProfile: mocks.updateProfile,
  sendEmailVerification: mocks.sendEmailVerification,
  signOut: mocks.signOut,
  GoogleAuthProvider: mocks.GoogleAuthProvider,
}));
vi.mock("@/lib/firebase", () => ({ getFirebaseAuth: () => mocks.auth }));
vi.mock("@/lib/api-config", () => ({ API_BASE_URL: "https://worker.test", ASSET_BASE_URL: "" }));

let sessionValue: ReturnType<typeof useSession> | null = null;
function Probe() {
  const session = useSession();
  useEffect(() => { sessionValue = session; }, [session]);
  return <div data-testid="role">{session.role}</div>;
}

function jsonResponse(status: number, body: unknown): Response {
  return { ok: status >= 200 && status < 300, status, json: async () => body } as Response;
}

function defaultFetch() {
  return vi.fn(async (url: string) => {
    if (String(url).endsWith("/api/v1/me")) {
      return jsonResponse(200, {
        session: { role: "admin", uid: "u-admin", name: "Owner" },
        customer: { name: "Owner" },
      });
    }
    return jsonResponse(200, {});
  });
}

beforeEach(() => {
  window.localStorage.clear();
  window.history.replaceState(null, "", "/");
  mocks.authListeners.clear();
  mocks.auth.currentUser = mocks.user;
  mocks.user.getIdToken.mockReset();
  mocks.user.getIdToken.mockResolvedValue("token-1");
  mocks.onIdTokenChanged.mockClear();
  mocks.signInWithEmailAndPassword.mockClear();
  mocks.signInWithPopup.mockClear();
  mocks.createUserWithEmailAndPassword.mockClear();
  mocks.updateProfile.mockClear();
  mocks.sendEmailVerification.mockClear();
  mocks.signOut.mockClear();
  mocks.signInWithEmailAndPassword.mockResolvedValue({ user: mocks.user });
  mocks.signInWithPopup.mockResolvedValue({ user: mocks.user });
  mocks.createUserWithEmailAndPassword.mockResolvedValue({ user: mocks.user });
  mocks.updateProfile.mockResolvedValue(undefined);
  mocks.sendEmailVerification.mockResolvedValue(undefined);
  mocks.signOut.mockResolvedValue(undefined);
  sessionValue = null;
  vi.stubGlobal("fetch", defaultFetch());
});

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("Firebase session", () => {
  it("uses the authoritative /me role and a fresh token on every API request", async () => {
    render(<SessionProvider><Probe /></SessionProvider>);
    await act(async () => {
      mocks.authListeners.forEach((listener) => listener(mocks.user));
    });
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("admin"));

    const meCall = vi.mocked(globalThis.fetch).mock.calls.find(([url]) => String(url).endsWith("/api/v1/me"));
    expect(((meCall?.[1]?.headers) as Record<string, string>).Authorization).toBe("Bearer token-1");

    mocks.user.getIdToken.mockResolvedValueOnce("token-2");
    await sessionValue!.api("/prices");

    const apiCall = vi.mocked(globalThis.fetch).mock.calls.find(([url]) => String(url).endsWith("/api/v1/prices"));
    expect(apiCall?.[0]).toBe("https://worker.test/api/v1/prices");
    const headers = apiCall?.[1]?.headers as Headers;
    expect(headers.get("Authorization")).toBe("Bearer token-2");
    expect(headers.has("x-demo-role")).toBe(false);
    expect(headers.has("x-demo-uid")).toBe(false);
  });

  it("requests Google sign-in through a Firebase popup", async () => {
    window.history.replaceState(null, "", "/login");
    render(<SessionProvider><Probe /></SessionProvider>);
    await waitFor(() => expect(sessionValue).not.toBeNull());
    await act(async () => {
      await sessionValue!.signInWithGoogle();
    });
    expect(mocks.signInWithPopup).toHaveBeenCalledTimes(1);
    const [auth, provider] = mocks.signInWithPopup.mock.calls[0];
    expect(auth).toBe(mocks.auth);
    expect((provider as { providerId?: string }).providerId).toBe("google.com");
  });

  it("signs in with email and password through Firebase", async () => {
    render(<SessionProvider><Probe /></SessionProvider>);
    await waitFor(() => expect(sessionValue).not.toBeNull());
    await act(async () => {
      await sessionValue!.signIn("owner@example.com", "secret12");
    });
    expect(mocks.signInWithEmailAndPassword).toHaveBeenCalledWith(mocks.auth, "owner@example.com", "secret12");
  });

  it("creates accounts with the display name, verification email and refreshed token", async () => {
    render(<SessionProvider><Probe /></SessionProvider>);
    await waitFor(() => expect(sessionValue).not.toBeNull());
    await act(async () => {
      await sessionValue!.signUp("new@example.com", "secret12", " Asha ");
    });
    expect(mocks.createUserWithEmailAndPassword).toHaveBeenCalledWith(mocks.auth, "new@example.com", "secret12");
    expect(mocks.updateProfile).toHaveBeenCalledWith(mocks.user, { displayName: "Asha" });
    expect(mocks.sendEmailVerification).toHaveBeenCalledWith(mocks.user);
    expect(mocks.user.getIdToken).toHaveBeenCalledWith(true);
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("admin"));
  });

  it("forces one token refresh and replays a request rejected with 401", async () => {
    render(<SessionProvider><Probe /></SessionProvider>);
    await waitFor(() => expect(sessionValue).not.toBeNull());

    mocks.user.getIdToken
      .mockResolvedValueOnce("stale-token")
      .mockResolvedValueOnce("fresh-token");
    const fetchMock = vi.mocked(globalThis.fetch);
    fetchMock.mockImplementation(async (_url, init) => {
      const headers = init?.headers as Headers;
      if (headers.get("Authorization") === "Bearer fresh-token") {
        return jsonResponse(200, { ok: true });
      }
      return jsonResponse(401, { error: "unauthorized" });
    });

    let response: Response | undefined;
    await act(async () => {
      response = await sessionValue!.api("/orders", { method: "POST", body: JSON.stringify({ items: [] }) });
    });
    expect(response?.status).toBe(200);
    expect(mocks.user.getIdToken).toHaveBeenNthCalledWith(1);
    expect(mocks.user.getIdToken).toHaveBeenNthCalledWith(2, true);
    const calls = fetchMock.mock.calls.filter(([url]) => String(url).endsWith("/api/v1/orders"));
    expect(calls).toHaveLength(2);
    const firstHeaders = calls[0][1]?.headers as Headers;
    const secondHeaders = calls[1][1]?.headers as Headers;
    expect(firstHeaders.get("Authorization")).toBe("Bearer stale-token");
    expect(firstHeaders.get("Idempotency-Key")).toBeTruthy();
    expect(secondHeaders.get("Authorization")).toBe("Bearer fresh-token");
    expect(secondHeaders.get("Idempotency-Key")).toBe(firstHeaders.get("Idempotency-Key"));
  });

  it("signs out of Firebase and returns to the guest state", async () => {
    render(<SessionProvider><Probe /></SessionProvider>);
    await act(async () => {
      mocks.authListeners.forEach((listener) => listener(mocks.user));
    });
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("admin"));
    await act(async () => {
      await sessionValue!.signOutUser();
    });
    expect(mocks.signOut).toHaveBeenCalledWith(mocks.auth);
    expect(screen.getByTestId("role").textContent).toBe("guest");
  });

  it("signs out locally when /me rejects the session", async () => {
    vi.mocked(globalThis.fetch).mockImplementation(async (url) => {
      if (String(url).endsWith("/api/v1/me")) return jsonResponse(401, { error: "invalid_token" });
      return jsonResponse(200, {});
    });
    render(<SessionProvider><Probe /></SessionProvider>);
    await act(async () => {
      mocks.authListeners.forEach((listener) => listener(mocks.user));
    });
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("guest"));
  });

  it("holds a password sign-in for the emailed code and attaches the grant afterwards", async () => {
    let grantIssued = false;
    const fetchMock = vi.fn(async (url: string, init?: RequestInit) => {
      const target = String(url);
      if (target.endsWith("/api/v1/me")) {
        const headers = init?.headers as Record<string, string>;
        if (!grantIssued || headers["X-Email-Otp-Token"] !== "grant-1") {
          return jsonResponse(401, { error: "email_otp_required" });
        }
        return jsonResponse(200, {
          session: { role: "admin", uid: "u-admin", name: "Owner" },
          customer: { name: "Owner" },
        });
      }
      if (target.endsWith("/auth/email-otp/request")) {
        expect((init?.headers as Record<string, string>).Authorization).toBe("Bearer token-1");
        return jsonResponse(200, { sent: true });
      }
      if (target.endsWith("/auth/email-otp/verify")) {
        expect((init?.headers as Record<string, string>).Authorization).toBe("Bearer token-1");
        grantIssued = true;
        return jsonResponse(200, { verified: true, emailOtpToken: "grant-1" });
      }
      return jsonResponse(200, {});
    });
    vi.stubGlobal("fetch", fetchMock);

    render(<SessionProvider><Probe /></SessionProvider>);
    await act(async () => {
      mocks.authListeners.forEach((listener) => listener(mocks.user));
    });
    await waitFor(() => expect(sessionValue?.pendingEmailOtp).toBe(true));
    expect(screen.getByTestId("role").textContent).toBe("guest");
    expect(fetchMock.mock.calls.some(([url]) => String(url).endsWith("/auth/email-otp/request"))).toBe(true);

    await act(async () => {
      await sessionValue!.verifyEmailOtp("123456");
    });
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("admin"));
    expect(sessionValue?.pendingEmailOtp).toBe(false);
    expect(window.localStorage.getItem("mifs_email_otp_token")).toBe("grant-1");

    await sessionValue!.api("/orders");
    const apiCall = fetchMock.mock.calls.find(([url]) => String(url).endsWith("/api/v1/orders"));
    const headers = apiCall?.[1]?.headers as Headers;
    expect(headers.get("X-Email-Otp-Token")).toBe("grant-1");
  });
});
