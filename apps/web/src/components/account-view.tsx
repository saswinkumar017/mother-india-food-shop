"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { statement } from "@/lib/ledger";
import type { Customer, LedgerEntry, Order } from "@/lib/types";

interface MeResponse {
  session: { role: string; name: string };
  customer: Customer | null;
  balancePaise: number;
  ledger: LedgerEntry[];
  orders: Order[];
}

export function AccountView({ focus = "all" }: { focus?: "all" | "card" }) {
  const { api, role } = useSession();
  const [data, setData] = useState<MeResponse | null>(null);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  useEffect(() => {
    if (role === "guest") return;
    let live = true;
    api("/me")
      .then((response) => { if (!response.ok) throw new Error("me_failed"); return response.json() as Promise<MeResponse>; })
      .then((value) => { if (live) { setData(value); setState("ready"); } })
      .catch(() => { if (live) setState("error"); });
    return () => { live = false; };
  }, [api, role]);

  const visibleState = role === "guest" ? "ready" : state;

  if (role === "guest") {
    return (
      <div className="rounded-[2rem] border border-line bg-card p-10 text-center">
        <h2 className="font-display text-3xl">Sign in to see your card</h2>
        <p className="mt-3 text-muted">Your balance and statement are private to you.</p>
        <Link href="/login" className="button-primary mt-6">Sign in</Link>
      </div>
    );
  }
  if (visibleState === "loading") return <div className="h-96 animate-pulse rounded-[2rem] bg-sand" aria-label="Loading your account" />;
  if (visibleState === "error" || !data) return <p role="alert" className="text-muted">We couldn&apos;t load your account right now. Try again.</p>;

  const lines = statement(data.ledger).slice().reverse();
  const recentOrders = data.orders.slice(0, 6);

  return (
    <div className="space-y-10">
      <section className="noise relative overflow-hidden rounded-[2rem] bg-gradient-to-br from-brand to-maroon p-8 text-cream shadow-warm sm:p-10">
        <div className="kolam pointer-events-none absolute inset-0 opacity-[0.09]" aria-hidden />
        <div className="relative">
          <div className="flex items-start justify-between">
            <div><p className="eyebrow text-marigold">Mother India · Privilege card</p><p className="font-display mt-2 text-2xl">{data.customer?.name ?? data.session.name}</p></div>
            <span className="rounded-full border border-marigold/70 px-4 py-1.5 text-[10px] uppercase tracking-[0.2em] text-marigold">Regular</span>
          </div>
          <p className="mt-10 text-xs uppercase tracking-[0.18em] text-cream/60">Outstanding balance</p>
          <p className="font-display mt-1 text-6xl tracking-tight">{formatINR(data.balancePaise)}</p>
          <div className="mt-8 grid gap-5 border-t border-cream/20 pt-6 text-sm sm:grid-cols-3">
            <div><p className="text-cream/55">Settlement discount</p><p className="font-mono mt-1 text-marigold">10%</p></div>
            <div><p className="text-cream/55">Oldest unpaid</p><p className="font-mono mt-1">{data.customer?.oldestUnpaidAt ? new Date(data.customer.oldestUnpaidAt).toLocaleDateString("en-IN") : "—"}</p></div>
            <div><p className="text-cream/55">Card status</p><p className="font-mono mt-1">{data.customer?.isActive ? "Active" : "Pending"}</p></div>
          </div>
        </div>
      </section>

      {focus === "all" && (
        <>
          <section>
            <h2 className="font-display text-3xl">Orders</h2>
            {recentOrders.length === 0 ? (
              <p className="mt-4 text-muted">No preorders yet. <Link href="/menu" className="text-brand underline">Start one</Link>.</p>
            ) : (
              <div className="mt-5 space-y-3">
                {recentOrders.map((order) => (
                  <div key={order.id} className="flex flex-wrap items-center justify-between gap-3 rounded-[1.25rem] border border-line bg-card p-5">
                    <div><p className="font-display text-lg">{order.items.map((item) => item.name).join(", ")}</p><p className="mt-1 text-xs text-muted">Collect {new Date(order.pickupAt).toLocaleString("en-IN")}</p></div>
                    <div className="text-right"><p className="font-mono text-lg text-brand">{formatINR(order.totalPaise)}</p><p className="mt-1 text-xs uppercase tracking-wider text-muted">{order.status}</p></div>
                  </div>
                ))}
              </div>
            )}
          </section>

          <section>
            <h2 className="font-display text-3xl">Statement</h2>
            {lines.length === 0 ? (
              <p className="mt-4 text-muted">Your statement is empty. It will fill up as orders are completed.</p>
            ) : (
              <div className="mt-5 overflow-hidden rounded-[1.5rem] border border-line bg-card">
                {lines.map((line) => (
                  <div key={line.id} className="flex flex-wrap items-center justify-between gap-3 border-b border-line p-5 last:border-0">
                    <div><p className="font-medium">{line.type === "charge" ? "Order charge" : line.type === "settlement" ? "Payment" : "Adjustment"}</p><p className="text-xs text-muted">{new Date(line.createdAt).toLocaleDateString("en-IN")} · {line.note}</p></div>
                    <div className="text-right">
                      <p className="font-mono text-sm text-ink">{line.chargePaise > 0 ? `+ ${formatINR(line.chargePaise)}` : line.paidPaise > 0 ? `− ${formatINR(line.paidPaise)}` : `− ${formatINR(line.discountPaise)}`}</p>
                      <p className="font-mono mt-1 text-xs text-muted">Balance {formatINR(line.runningBalancePaise)}</p>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>
        </>
      )}

      {focus === "card" && (
        <section className="rounded-[1.5rem] border border-line bg-card p-6">
          <h2 className="font-display text-2xl">How your card works</h2>
          <ul className="mt-4 space-y-3 text-sm text-muted">
            <li>• Completed preorders are added to your tab — we never edit an entry.</li>
            <li>• You can pay part or the full balance. Only a full settlement earns 10% off.</li>
            <li>• Every line stays in your statement with a running balance.</li>
          </ul>
        </section>
      )}
    </div>
  );
}
