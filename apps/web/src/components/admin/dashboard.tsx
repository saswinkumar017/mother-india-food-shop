"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { CalendarDays, IndianRupee, RefreshCw, TrendingUp, UserCheck, Users } from "lucide-react";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { LedgerEntry } from "@/lib/types";

interface DashboardData {
  todayOrders: number;
  todayRevenuePaise: number;
  totalOutstandingPaise: number;
  pendingApprovals: number;
  recentSettlements: Array<LedgerEntry & { customerName?: string }>;
}

const stats = [
  { key: "todayOrders", label: "Orders today", hint: "placed so far", icon: CalendarDays, money: false },
  { key: "todayRevenuePaise", label: "Today's revenue", hint: "completed orders", icon: TrendingUp, money: true },
  { key: "totalOutstandingPaise", label: "Outstanding", hint: "across all regulars", icon: IndianRupee, money: true },
  { key: "pendingApprovals", label: "Pending approvals", hint: "waiting at the counter", icon: UserCheck, money: false },
] as const;

export function Dashboard() {
  const router = useRouter();
  const { data, state, reload } = useAdminData<DashboardData>("/admin/dashboard");

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <p className="eyebrow text-brand">Counter overview</p>
          <h2 className="font-display mt-2 text-3xl leading-none tracking-[-0.02em] text-ink">Today at the counter</h2>
          <p className="mt-2 text-sm text-muted">Live orders, money outstanding and what needs attention.</p>
        </div>
        <button type="button" onClick={reload} className="button-secondary !min-h-10 !px-4 text-xs">
          <RefreshCw size={14} aria-hidden />Refresh
        </button>
      </div>

      {state === "loading" && (
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4" aria-busy>
          {stats.map((stat) => <div key={stat.key} className="h-32 animate-pulse rounded-2xl bg-sand" />)}
        </div>
      )}

      {state === "error" && (
        <div className="rounded-2xl border border-line bg-card p-8 text-center">
          <h3 className="font-display text-2xl text-ink">The dashboard could not be loaded</h3>
          <p className="mt-2 text-sm text-muted">The API is unreachable or your session has expired.</p>
          <button type="button" onClick={reload} className="button-primary mt-5">Try again</button>
        </div>
      )}

      {state === "ready" && data && (
        <>
          <div className="grid grid-cols-2 gap-3 xl:grid-cols-4">
            {stats.map((stat) => {
              const Icon = stat.icon;
              const value = data[stat.key];
              return (
                <article key={stat.key} className="rounded-2xl border border-line bg-card p-5 shadow-warm">
                  <div className="flex items-center justify-between gap-3">
                    <p className="text-[10px] font-semibold uppercase tracking-[0.16em] text-muted">{stat.label}</p>
                    <span className="flex h-8 w-8 items-center justify-center rounded-full bg-sand text-brand"><Icon size={15} aria-hidden /></span>
                  </div>
                  <p className="font-mono mt-4 text-[clamp(1.6rem,3vw,2.1rem)] leading-none text-ink">{stat.money ? formatINR(value) : value}</p>
                  <p className="mt-2 text-xs text-muted">{stat.hint}</p>
                </article>
              );
            })}
          </div>

          <div className="grid gap-4 lg:grid-cols-[1.6fr_0.9fr]">
            <section className="overflow-hidden rounded-2xl border border-line bg-card">
              <div className="flex items-center justify-between gap-3 border-b border-line px-5 py-4">
                <h3 className="font-display text-xl text-ink">Recent settlements</h3>
                <Link href="/admin/settlements" className="text-xs font-semibold text-brand hover:underline">All settlements →</Link>
              </div>
              {data.recentSettlements.length === 0 ? (
                <p className="px-5 py-10 text-center text-sm text-muted">No settlements yet. Cleared cards appear here.</p>
              ) : (
                <div className="divide-y divide-line">
                  <div className="hidden grid-cols-[1.1fr_0.9fr_0.7fr_0.7fr] gap-3 border-b border-line bg-sand/50 px-5 py-2 text-[10px] font-semibold uppercase tracking-[0.14em] text-muted sm:grid">
                    <span>Customer</span><span>Paid</span><span>Discount</span><span className="text-right">Method</span>
                  </div>
                  {data.recentSettlements.map((entry) => (
                    <div key={entry.id} className="grid grid-cols-[1fr_auto] items-center gap-3 px-5 py-3.5 sm:grid-cols-[1.1fr_0.9fr_0.7fr_0.7fr]">
                      <div className="min-w-0">
                        <p className="truncate text-sm font-semibold text-ink">{entry.customerName ?? "Customer"}</p>
                        <p className="text-[11px] text-muted">Paid {new Date(entry.createdAt).toLocaleString("en-IN", { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" })}</p>
                      </div>
                      <p className="hidden font-mono text-sm text-ink sm:block">{formatINR(entry.paidPaise)}</p>
                      <p className="hidden text-xs text-leaf sm:block">{entry.discountPaise > 0 ? `−${formatINR(entry.discountPaise)}` : "—"}</p>
                      <p className="hidden text-right text-xs font-medium capitalize text-muted sm:block">{entry.method ?? "cash"}</p>
                      <div className="text-right sm:hidden">
                        <p className="font-mono text-sm font-semibold text-ink">{formatINR(entry.paidPaise)}</p>
                        <p className="text-[10px] capitalize text-muted">{entry.method ?? "cash"}</p>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </section>

            <aside className="rounded-2xl border border-line bg-card p-5">
              <h3 className="font-display text-xl text-ink">Next at the counter</h3>
              <div className="mt-4 space-y-2">
                <button type="button" onClick={() => router.push("/admin/orders")} className="flex w-full items-center justify-between gap-3 rounded-xl bg-sand/70 px-4 py-3 text-left text-sm font-semibold text-ink transition hover:bg-sand">
                  Work the order queue <span aria-hidden>→</span>
                </button>
                <button type="button" onClick={() => router.push("/admin/settlements")} className="flex w-full items-center justify-between gap-3 rounded-xl bg-sand/70 px-4 py-3 text-left text-sm font-semibold text-ink transition hover:bg-sand">
                  Record a settlement <span aria-hidden>→</span>
                </button>
                <button type="button" onClick={() => router.push("/admin/customers")} className="flex w-full items-center justify-between gap-3 rounded-xl bg-sand/70 px-4 py-3 text-left text-sm font-semibold text-ink transition hover:bg-sand">
                  <span className="inline-flex items-center gap-2"><Users size={15} aria-hidden />Approve a regular</span>
                  {data.pendingApprovals > 0 && <span className="rounded-full bg-brand px-2 py-0.5 text-[10px] font-bold text-cream">{data.pendingApprovals}</span>}
                </button>
              </div>
              <p className="mt-5 text-xs leading-relaxed text-muted">Every action writes an audit row. Settlements are final and cannot be edited.</p>
            </aside>
          </div>
        </>
      )}
    </div>
  );
}
