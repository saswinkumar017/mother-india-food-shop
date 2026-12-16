import { useEffect } from "react";
import { act, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { SessionProvider, useSession } from "@/components/session-provider";

const mocks = vi.hoisted(() => {
  type Listener = (event: string, session: unknown) => void;
  const listeners = new Set<Listener>();
  const supabase = {
    auth: {
      onAuthStateChange: vi.fn((listener: Listener) => {
        listeners.add(listener);
        return { data: { subscription: { unsubscribe: vi.fn() } } };
      }),
      getSession: vi.fn(async () => ({ data: { session: { access_token: "token-1" } } })),
      signInWithPassword: vi.fn(async () => ({ error: null })),
      signInWithOAuth: vi.fn(async () => ({ error: null })),
      signUp: vi.fn(async () => ({ error: null })),
      signOut: vi.fn(async () => ({ error: null })),
    },
  };
  return { listeners, supabase };
});

vi.mock("@/lib/supabase", () => ({ getSupabase: () => mocks.supabase, hasSupabase: true }));
vi.mock("@/lib/api-config", () => ({ API_BASE_URL: "https://worker.test", ASSET_BASE_URL: "" }));

const fakeSession = {
  access_token: "token-1",
  user: { id: "u-1", email: "owner@example.com", user_metadata: { name: "Owner" } },
};

let sessionValue: ReturnType<typeof useSession> | null = null;
function Probe() {
  const session = useSession();
  useEffect(() => { sessionValue = session; }, [session]);
  return <div data-testid="role">{session.role}</div>;
}

beforeEach(() => {
  window.localStorage.clear();
  window.history.replaceState(null, "", "/");
  mocks.listeners.clear();
  mocks.supabase.auth.signInWithOAuth.mockClear();
  sessionValue = null;
  vi.stubGlobal("fetch", vi.fn(async (url: string) => {
    if (String(url).endsWith("/api/v1/me")) {
      return {
        ok: true,
        status: 200,
        json: async () => ({ session: { role: "admin", uid: "u-admin", name: "Owner" }, customer: { name: "Owner" } }),
      };
    }
    return { ok: true, status: 200, json: async () => ({}) };
  }));
});

afterEach(() => {
  vi.unstubAllGlobals();
  mocks.supabase.auth.getSession.mockClear();
});

describe("Supabase session", () => {
  it("uses the authoritative /me role and a fresh token on every API request", async () => {
    render(<SessionProvider><Probe /></SessionProvider>);
    await act(async () => {
      mocks.listeners.forEach((listener) => listener("SIGNED_IN", fakeSession));
    });
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("admin"));

    const meCall = vi.mocked(globalThis.fetch).mock.calls.find(([url]) => String(url).endsWith("/api/v1/me"));
    expect(meCall?.[1]?.headers).toEqual({ Authorization: "Bearer token-1" });

    mocks.supabase.auth.getSession.mockResolvedValueOnce({ data: { session: { access_token: "token-2" } } });
    await sessionValue!.api("/prices");

    const apiCall = vi.mocked(globalThis.fetch).mock.calls.find(([url]) => String(url).endsWith("/api/v1/prices"));
    expect(apiCall?.[0]).toBe("https://worker.test/api/v1/prices");
    const headers = apiCall?.[1]?.headers as Headers;
    expect(headers.get("Authorization")).toBe("Bearer token-2");
    expect(headers.has("x-demo-role")).toBe(false);
    expect(headers.has("x-demo-uid")).toBe(false);
  });

  it("requests Google OAuth against the current browsing origin", async () => {
    window.history.replaceState(null, "", "/login");
    render(<SessionProvider><Probe /></SessionProvider>);
    await waitFor(() => expect(sessionValue).not.toBeNull());
    await act(async () => {
      await sessionValue!.signInWithGoogle();
    });
    expect(mocks.supabase.auth.signInWithOAuth).toHaveBeenCalledWith({
      provider: "google",
      options: { redirectTo: `${window.location.origin}/account` },
    });
  });

  it("strips implicit OAuth tokens from the URL once the session is established", async () => {
    mocks.supabase.auth.getSession.mockResolvedValueOnce({ data: { session: fakeSession } });
    window.history.replaceState(
      null,
      "",
      "/account?from=oauth#access_token=secret-token&refresh_token=refresh-token&token_type=bearer",
    );
    render(<SessionProvider><Probe /></SessionProvider>);
    await waitFor(() => expect(screen.getByTestId("role").textContent).toBe("admin"));
    expect(window.location.hash).toBe("");
    expect(window.location.pathname).toBe("/account");
    expect(window.location.search).toBe("?from=oauth");
  });
});
