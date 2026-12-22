"use client";

import { useRouter } from "next/navigation";
import { Bell, CalendarDays, RefreshCw, TrendingUp, UserCheck, Users } from "lucide-react";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";

interface DashboardData {
  todayOrders: number;
  todayRevenuePaise: number;
  activeCustomers: number;
}

const stats = [
  { key: "todayOrders", label: "Orders today", hint: "placed so far", icon: CalendarDays, money: false },
  { key: "todayRevenuePaise", label: "Today's revenue", hint: "completed orders", icon: TrendingUp, money: true },
  { key: "activeCustomers", label: "Active customers", hint: "can order now", icon: UserCheck, money: false },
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
          <p className="mt-2 text-sm text-muted">Live orders, active customers and what needs attention.</p>
        </div>
        <button type="button" onClick={reload} className="button-secondary !min-h-10 !px-4 text-xs">
          <RefreshCw size={14} aria-hidden />Refresh
        </button>
      </div>

      {state === "loading" && (
        <div className="grid gap-3 sm:grid-cols-3" aria-busy>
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
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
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

          <section className="rounded-2xl border border-line bg-card p-5">
            <h3 className="font-display text-xl text-ink">Next at the counter</h3>
            <div className="mt-4 grid gap-2 sm:grid-cols-3">
              <button type="button" onClick={() => router.push("/admin/orders")} className="flex w-full items-center justify-between gap-3 rounded-xl bg-sand/70 px-4 py-3 text-left text-sm font-semibold text-ink transition hover:bg-sand">
                Work the order queue <span aria-hidden>→</span>
              </button>
              <button type="button" onClick={() => router.push("/admin/customers")} className="flex w-full items-center justify-between gap-3 rounded-xl bg-sand/70 px-4 py-3 text-left text-sm font-semibold text-ink transition hover:bg-sand">
                <span className="inline-flex items-center gap-2"><Users size={15} aria-hidden />Manage customers</span>
                <span aria-hidden>→</span>
              </button>
              <button type="button" onClick={() => router.push("/admin/notifications")} className="flex w-full items-center justify-between gap-3 rounded-xl bg-sand/70 px-4 py-3 text-left text-sm font-semibold text-ink transition hover:bg-sand">
                <span className="inline-flex items-center gap-2"><Bell size={15} aria-hidden />Send a notification</span>
                <span aria-hidden>→</span>
              </button>
            </div>
            <p className="mt-5 text-xs leading-relaxed text-muted">Every action writes an audit row.</p>
          </section>
        </>
      )}
    </div>
  );
}
