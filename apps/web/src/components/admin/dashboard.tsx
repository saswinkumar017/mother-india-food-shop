"use client";

import Link from "next/link";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { LedgerEntry } from "@/lib/types";

interface DashboardData {
  todayOrders: number;
  todayRevenuePaise: number;
  totalOutstandingPaise: number;
  pendingApprovals: number;
  recentSettlements: LedgerEntry[];
}

export function Dashboard() {
  const { data, state, reload } = useAdminData<DashboardData>("/admin/dashboard");
  return (
    <div>
      <div className="flex items-center justify-between">
        <h2 className="font-display text-2xl">Today at the counter</h2>
        <button type="button" onClick={reload} className="text-sm text-brand underline underline-offset-4">Refresh</button>
      </div>
      {state === "loading" && <div className="mt-6 h-48 animate-pulse rounded-[1.5rem] bg-sand" aria-label="Loading dashboard" />}
      {state === "error" && <p className="mt-6 text-muted">Dashboard unavailable.</p>}
      {state === "ready" && data && (
        <>
          <div className="mt-6 grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            {[
              { label: "Orders today", value: String(data.todayOrders), hint: "placed so far" },
              { label: "Today's revenue", value: formatINR(data.todayRevenuePaise), hint: "completed orders" },
              { label: "Outstanding", value: formatINR(data.totalOutstandingPaise), hint: "across all regulars" },
              { label: "Pending approvals", value: String(data.pendingApprovals), hint: "waiting at the counter" },
            ].map((card) => (
              <div key={card.label} className="rounded-[1.5rem] border border-line bg-card p-6 shadow-warm">
                <p className="eyebrow text-muted">{card.label}</p>
                <p className="font-display mt-3 text-3xl text-ink">{card.value}</p>
                <p className="mt-2 text-xs text-muted">{card.hint}</p>
              </div>
            ))}
          </div>
          <div className="mt-8 rounded-[1.5rem] border border-line bg-card p-6">
            <h3 className="font-display text-xl">Recent settlements</h3>
            {data.recentSettlements.length === 0 ? <p className="mt-4 text-sm text-muted">No settlements yet.</p> : (
              <div className="mt-4 divide-y divide-line">
                {data.recentSettlements.map((entry) => (
                  <div key={entry.id} className="flex justify-between py-3 text-sm">
                    <span className="text-muted">{new Date(entry.createdAt).toLocaleString("en-IN")}</span>
                    <span className="font-mono text-brand">{formatINR(entry.paidPaise)}</span>
                  </div>
                ))}
              </div>
            )}
          </div>
          <div className="mt-8 flex flex-wrap gap-3">
            <Link href="/admin/orders" className="button-primary">Work the order queue</Link>
            <Link href="/admin/settlements" className="button-secondary">Record a settlement</Link>
          </div>
        </>
      )}
    </div>
  );
}
