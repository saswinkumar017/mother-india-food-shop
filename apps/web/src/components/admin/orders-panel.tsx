"use client";

import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { Order, OrderStatus } from "@/lib/types";

interface OrdersData { orders: Order[] }
const nextStatus: Partial<Record<OrderStatus, OrderStatus>> = {
  placed: "confirmed", confirmed: "ready", ready: "completed",
};

export function OrdersPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<OrdersData>("/admin/orders");

  async function move(order: Order, status: OrderStatus) {
    await api(`/admin/orders/${order.id}/status`, { method: "POST", body: JSON.stringify({ status }) });
    reload();
  }

  return (
    <div>
      <h2 className="font-display text-2xl">Order queue</h2>
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && data?.orders.length === 0 && <p className="mt-6 text-muted">No preorders yet.</p>}
      {state === "ready" && data && data.orders.length > 0 && (
        <div className="mt-6 space-y-4">
          {data.orders.map((order) => (
            <div key={order.id} className="rounded-[1.5rem] border border-line bg-card p-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div><p className="font-display text-lg">{order.customerName}</p><p className="text-xs text-muted">Collect {new Date(order.pickupAt).toLocaleString("en-IN")}</p></div>
                <div className="text-right"><p className="font-mono text-lg text-brand">{formatINR(order.totalPaise)}</p><p className="text-xs uppercase tracking-wider text-muted">{order.status}</p></div>
              </div>
              <p className="mt-3 text-sm text-muted">{order.items.map((item) => `${item.qty} × ${item.name}`).join(" · ")}</p>
              {order.note && <p className="mt-2 rounded-xl bg-sand p-3 text-sm">Note: {order.note}</p>}
              <div className="mt-4 flex flex-wrap gap-2">
                {nextStatus[order.status] && <button type="button" onClick={() => move(order, nextStatus[order.status]!)} className="button-primary !min-h-10 !px-4 !text-xs">Mark {nextStatus[order.status]}</button>}
                {(order.status === "placed" || order.status === "confirmed") && <button type="button" onClick={() => move(order, "cancelled")} className="button-secondary !min-h-10 !px-4 !text-xs">Cancel</button>}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
