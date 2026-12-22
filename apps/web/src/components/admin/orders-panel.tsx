"use client";

import { useMemo, useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatPickup } from "@/lib/dates";
import { formatINR } from "@/lib/money";
import type { Order, OrderStatus } from "@/lib/types";

interface OrdersData { orders: Order[] }
const nextStatus: Partial<Record<OrderStatus, OrderStatus>> = {
  placed: "confirmed", confirmed: "ready", ready: "completed",
};
const activeStatuses: OrderStatus[] = ["placed", "confirmed", "ready"];
const filters = [
  { id: "active", label: "Active" },
  { id: "completed", label: "Completed" },
  { id: "cancelled", label: "Cancelled" },
  { id: "all", label: "All" },
] as const;
type FilterId = (typeof filters)[number]["id"];

function inFilter(order: Order, filter: FilterId) {
  if (filter === "all") return true;
  if (filter === "active") return activeStatuses.includes(order.status);
  return order.status === filter;
}

export function OrdersPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<OrdersData>("/admin/orders");
  const [filter, setFilter] = useState<FilterId>("active");

  const orders = useMemo(() => data?.orders ?? [], [data]);
  const visible = useMemo(() => orders.filter((order) => inFilter(order, filter)), [orders, filter]);
  const count = (id: FilterId) => orders.filter((order) => inFilter(order, id)).length;

  async function move(order: Order, status: OrderStatus) {
    await api(`/orders/${order.id}/status`, { method: "POST", body: JSON.stringify({ status }) });
    reload();
  }

  const emptyCopy = filter === "active"
    ? "No active preorders. Completed and cancelled orders are under their tabs."
    : filter === "completed"
      ? "No completed orders yet."
      : filter === "cancelled"
        ? "No cancelled orders."
        : "No preorders yet.";

  return (
    <div>
      <h2 className="font-display text-2xl">Order queue</h2>
      <p className="mt-2 text-sm text-muted">Active preorders first; history stays one tab away.</p>
      <div role="group" aria-label="Filter orders" className="mt-4 grid grid-cols-2 gap-2 sm:flex sm:flex-wrap">
        {filters.map((item) => (
          <button
            key={item.id}
            type="button"
            aria-pressed={filter === item.id}
            onClick={() => setFilter(item.id)}
            className={`min-h-11 rounded-full px-4 text-xs font-semibold transition ${filter === item.id ? "bg-maroon text-cream" : "border border-line bg-card text-muted hover:text-ink"}`}
          >
            {item.label} <span className={`ml-1 font-mono ${filter === item.id ? "text-marigold" : "text-muted/70"}`}>{count(item.id)}</span>
          </button>
        ))}
      </div>

      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && visible.length === 0 && <p className="mt-6 text-muted">{emptyCopy}</p>}
      {state === "ready" && visible.length > 0 && (
        <div className="mt-6 space-y-4">
          {visible.map((order) => (
            <div key={order.id} className="rounded-[1.5rem] border border-line bg-card p-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div><p className="font-display text-lg">{order.customerName}</p><p className="text-xs text-muted">Collect {formatPickup(order.pickupAt)}</p></div>
                <div className="text-right"><p className="font-mono text-lg text-brand">{formatINR(order.totalPaise)}</p><p className="text-xs uppercase tracking-wider text-muted">{order.status}</p></div>
              </div>
              <p className="mt-3 text-sm text-muted">{order.items.map((item) => `${item.qty} × ${item.name}`).join(" · ")}</p>
              {order.note && <p className="mt-2 rounded-xl bg-sand p-3 text-sm">Note: {order.note}</p>}
              <div className="mt-4 flex flex-wrap gap-2">
                {nextStatus[order.status] && <button type="button" onClick={() => move(order, nextStatus[order.status]!)} className="button-primary !min-h-11 !px-4 !text-xs">Mark {nextStatus[order.status]}</button>}
                {(order.status === "placed" || order.status === "confirmed") && <button type="button" onClick={() => move(order, "cancelled")} className="button-secondary !min-h-11 !px-4 !text-xs">Cancel</button>}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
