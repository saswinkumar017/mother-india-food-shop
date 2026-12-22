"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowRight, CalendarClock, UserRound } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import type { Customer, Order } from "@/lib/types";

interface MeResponse {
  session: { role: string; name: string };
  customer: Customer | null;
  orders: Order[];
}

const statusTone: Record<string, string> = {
  placed: "bg-sand text-ink",
  confirmed: "bg-marigold/20 text-brand",
  ready: "bg-leaf/10 text-leaf",
  completed: "bg-leaf text-cream",
  cancelled: "bg-brand/10 text-brand",
  rejected: "bg-brand/10 text-brand",
};

function EmptyOrders() {
  return (
    <div className="rounded-[1.5rem] border border-dashed border-line bg-card/60 px-6 py-10 text-center">
      <span className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-sand text-brand"><CalendarClock size={20} aria-hidden /></span>
      <h3 className="font-display mt-4 text-2xl text-ink">No preorders yet</h3>
      <p className="mx-auto mt-2 max-w-sm text-sm text-muted">Pick up something from today&apos;s counter and it will appear here.</p>
    </div>
  );
}

export function AccountView() {
  const { api, role } = useSession();
  const router = useRouter();
  const [data, setData] = useState<MeResponse | null>(null);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  useEffect(() => {
    if (role === "guest") return;
    let live = true;
    api("/me")
      .then((response) => {
        if (!response.ok) throw new Error("me_failed");
        return response.json() as Promise<MeResponse>;
      })
      .then((value) => {
        if (live) {
          setData(value);
          setState("ready");
        }
      })
      .catch(() => {
        if (live) setState("error");
      });
    return () => { live = false; };
  }, [api, role]);

  if (role === "guest") {
    return (
      <div className="rounded-[1.75rem] border border-line bg-card p-8 text-center shadow-warm sm:p-12">
        <span className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-sand text-brand"><UserRound size={24} aria-hidden /></span>
        <h2 className="font-display mt-5 text-3xl text-ink">Sign in to see your account</h2>
        <p className="mx-auto mt-2 max-w-sm text-sm text-muted">Your preorders and account details stay private to you.</p>
        <button type="button" onClick={() => router.push("/login")} className="button-primary mt-6">Sign in <ArrowRight size={16} aria-hidden /></button>
      </div>
    );
  }

  if (state === "loading") {
    return (
      <div className="space-y-4" aria-busy>
        <div className="h-40 animate-pulse rounded-[1.75rem] bg-maroon/20" />
        <div className="grid gap-4 sm:grid-cols-2">
          <div className="h-40 animate-pulse rounded-[1.5rem] bg-sand" />
          <div className="h-40 animate-pulse rounded-[1.5rem] bg-sand" />
        </div>
      </div>
    );
  }

  if (state === "error" || !data) {
    return (
      <div className="rounded-[1.75rem] border border-line bg-card p-8 text-center">
        <h2 className="font-display text-2xl text-ink">We couldn&apos;t load your account</h2>
        <p className="mt-2 text-sm text-muted">Check your connection and try again.</p>
        <button type="button" onClick={() => router.refresh()} className="button-primary mt-5">Try again</button>
      </div>
    );
  }

  const recentOrders = data.orders.slice(0, 6);
  const customerName = data.customer?.name ?? data.session.name;
  const roleLabel = data.customer?.role === "admin" ? "Admin" : "Customer";
  const active = data.customer?.isActive ?? false;

  return (
    <div className="space-y-10">
      <section className="rounded-[1.75rem] border border-line bg-card p-6 shadow-warm sm:p-9">
        <div className="flex flex-wrap items-start justify-between gap-5">
          <div className="flex items-start gap-4">
            <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-sand text-brand"><UserRound size={22} aria-hidden /></span>
            <div>
              <p className="eyebrow text-brand">Your account</p>
              <h2 className="font-display mt-1 text-3xl leading-none text-ink sm:text-4xl">{customerName}</h2>
              {data.customer?.phone && <p className="mt-3 text-sm text-muted">{data.customer.phone}</p>}
            </div>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <span className="rounded-full bg-sand px-3 py-1 text-[10px] font-bold uppercase tracking-[0.14em] text-ink">{roleLabel}</span>
            <span className={`rounded-full px-3 py-1 text-xs font-semibold ${active ? "bg-leaf/10 text-leaf" : "bg-sand text-muted"}`}>{active ? "Active" : "Inactive"}</span>
          </div>
        </div>
      </section>

      <section>
        <div className="flex flex-wrap items-end justify-between gap-3">
          <div>
            <p className="eyebrow text-brand">Preorders</p>
            <h2 className="font-display mt-2 text-3xl text-ink">Your orders</h2>
          </div>
          <button type="button" onClick={() => router.push("/menu")} className="inline-flex min-h-11 items-center text-sm font-semibold text-brand hover:underline">Start an order →</button>
        </div>
        <div className="mt-5">
          {recentOrders.length === 0 ? (
            <EmptyOrders />
          ) : (
            <div className="grid gap-3 sm:grid-cols-2">
              {recentOrders.map((order) => (
                <article key={order.id} className="rounded-2xl border border-line bg-card p-5">
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <p className="truncate text-sm font-semibold text-ink">{order.items.map((item) => item.name).join(", ")}</p>
                      <p className="mt-1 text-xs text-muted">Collect {new Date(order.pickupAt).toLocaleString("en-IN", { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" })}</p>
                    </div>
                    <span className={`shrink-0 rounded-full px-2.5 py-1 text-[9px] font-bold uppercase tracking-[0.12em] ${statusTone[order.status] ?? "bg-sand text-ink"}`}>{order.status}</span>
                  </div>
                  <p className="font-mono mt-4 text-lg text-brand">{formatINR(order.totalPaise)}</p>
                </article>
              ))}
            </div>
          )}
        </div>
      </section>
    </div>
  );
}
