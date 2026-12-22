"use client";

import { useCallback, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { Check } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { useCart, setQty, clearCart } from "@/lib/cart";
import type { Order } from "@/lib/types";

export function PreorderFlow() {
  const { api, role, uid } = useSession();
  const lines = useCart();
  const [pickupAt, setPickupAt] = useState("");
  const [note, setNote] = useState("");
  const [state, setState] = useState<"idle" | "sending" | "done" | "error">("idle");
  const [order, setOrder] = useState<Order | null>(null);
  const [message, setMessage] = useState("");

  const total = lines.reduce((sum, line) => sum + line.pricePaise * line.qty, 0);

  const submit = useCallback(async () => {
    if (role === "guest") { setMessage("Sign in to preorder."); return; }
    if (!pickupAt) { setMessage("Choose a pickup slot first."); return; }
    setState("sending");
    setMessage("");
    try {
      const key = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
      const response = await api("/orders", {
        method: "POST",
        headers: { "Idempotency-Key": key },
        body: JSON.stringify({
          userId: uid,
          items: lines.map((line) => ({ productId: line.productId, qty: line.qty })),
          pickupAt: new Date(pickupAt).toISOString(),
          note,
        }),
      });
      const data = await response.json() as { order?: Order; error?: { message: string } };
      if (!response.ok || !data.order) throw new Error(data.error?.message ?? "order_failed");
      setOrder(data.order);
      clearCart();
      setState("done");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Could not place the order.");
      setState("error");
    }
  }, [api, lines, note, pickupAt, role, uid]);

  if (state === "done" && order) {
    return (
      <div className="mx-auto max-w-xl rounded-[2rem] border border-line bg-card p-8 text-center shadow-warm">
        <span className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-leaf/10 text-leaf"><Check size={26} aria-hidden /></span>
        <h1 className="font-display mt-6 text-4xl">Preorder placed</h1>
        <p className="mt-3 text-muted">Collect at {new Date(order.pickupAt).toLocaleString("en-IN")}. We&apos;ll let you know when it&apos;s ready.</p>
        <p className="font-mono mt-5 text-xl text-brand">{formatINR(order.totalPaise)}</p>
        <p className="mt-2 text-xs text-muted">Order {order.id}</p>
        <div className="mt-8 flex flex-wrap justify-center gap-3">
          <Link href="/account" className="button-primary">View my orders</Link>
          <Link href="/menu" className="button-secondary">Back to menu</Link>
        </div>
      </div>
    );
  }

  if (lines.length === 0) {
    return (
      <div className="rounded-[2rem] border border-dashed border-line bg-card p-12 text-center">
        <h2 className="font-display text-3xl">Your basket is empty</h2>
        <p className="mt-3 text-muted">Add something from the counter to start a preorder.</p>
        <Link href="/menu" className="button-primary mt-6">Browse the menu</Link>
      </div>
    );
  }

  return (
    <div className="grid grid-cols-1 gap-8 lg:grid-cols-[1.3fr_0.7fr]">
      <div className="min-w-0 space-y-4">
        {lines.map((line) => (
          <div key={line.productId} className="flex flex-wrap items-center gap-x-4 gap-y-3 rounded-[1.5rem] border border-line bg-card p-4">
            <div className="relative h-20 w-20 shrink-0 overflow-hidden rounded-xl">
              <Image src={line.imageUrl} alt="" fill sizes="80px" className="object-cover" />
            </div>
            <div className="min-w-[8rem] flex-1">
              <p className="font-display text-lg text-ink">{line.name}</p>
              <p className="font-mono text-sm text-brand">{formatINR(line.pricePaise * line.qty)}</p>
            </div>
            <div className="ml-auto flex items-center gap-2">
              <button type="button" onClick={() => setQty(line.productId, line.qty - 1)} aria-label={`Remove one ${line.name}`} className="h-11 w-11 rounded-full border border-line">−</button>
              <span className="w-6 text-center font-mono text-sm">{line.qty}</span>
              <button type="button" onClick={() => setQty(line.productId, line.qty + 1)} aria-label={`Add one ${line.name}`} className="h-11 w-11 rounded-full border border-line">+</button>
            </div>
          </div>
        ))}
      </div>
      <aside className="h-fit min-w-0 rounded-[1.75rem] border border-line bg-sand p-6">
        <p className="eyebrow text-brand">Pickup & confirm</p>
        <label className="mt-5 block text-sm font-medium">Pickup slot
          <input type="datetime-local" value={pickupAt} onChange={(event) => setPickupAt(event.target.value)} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-card px-3 text-sm" />
        </label>
        <label className="mt-4 block text-sm font-medium">Note for the shop
          <textarea value={note} onChange={(event) => setNote(event.target.value)} rows={3} maxLength={500} className="mt-2 w-full rounded-xl border border-line bg-card p-3 text-sm" placeholder="Less sugar, extra packing…" />
        </label>
        <div className="mt-6 flex items-center justify-between border-t border-line pt-5">
          <span className="text-sm text-muted">Total</span>
          <span className="font-mono text-xl text-brand">{formatINR(total)}</span>
        </div>
        <button type="button" onClick={submit} disabled={state === "sending"} className="button-primary mt-5 w-full disabled:opacity-60">
          {state === "sending" ? "Placing order…" : "Confirm preorder"}
        </button>
        {message && <p role="alert" className="mt-3 text-sm text-brand">{message}</p>}
        <p className="mt-4 text-xs text-muted">Nothing is charged now. Pay at the counter when you collect your order.</p>
      </aside>
    </div>
  );
}
