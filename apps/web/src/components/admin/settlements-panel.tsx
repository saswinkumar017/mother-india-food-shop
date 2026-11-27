"use client";

import { useEffect, useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { Customer, LedgerEntry } from "@/lib/types";

interface Preview {
  discountPaise: number;
  paidPaise: number;
  balanceAfterPaise: number;
}

interface CustomersData { customers: Customer[] }

export function SettlementsPanel() {
  const { api } = useSession();
  const { data, state } = useAdminData<CustomersData>("/admin/customers");
  const [uid, setUid] = useState("");
  const [mode, setMode] = useState<"full" | "partial">("full");
  const [paidRupees, setPaidRupees] = useState("");
  const [method, setMethod] = useState<"cash" | "upi">("cash");
  const [note, setNote] = useState("");
  const [reauth, setReauth] = useState(false);
  const [busy, setBusy] = useState(false);
  const [receipt, setReceipt] = useState<LedgerEntry | null>(null);
  const [message, setMessage] = useState("");
  const [preview, setPreview] = useState<Preview | null>(null);

  const customer = data?.customers.find((item) => item.uid === uid);
  const balance = customer?.balancePaise ?? 0;

  const previewPath = uid
    ? `/admin/settlements/preview?userId=${encodeURIComponent(uid)}&mode=${mode}&paidPaise=${mode === "partial" ? Math.round(Number(paidRupees) * 100) : 0}`
    : null;

  useEffect(() => {
    if (!previewPath) return;
    let live = true;
    api(previewPath)
      .then((response) => response.ok ? response.json() as Promise<{ preview: Preview | null }> : Promise.resolve({ preview: null }))
      .then((body) => { if (live) setPreview(body.preview); })
      .catch(() => { if (live) setPreview(null); });
    return () => { live = false; };
  }, [api, previewPath]);

  async function submit() {
    if (!reauth) { setMessage("Confirm fresh re-authentication before recording money."); return; }
    setBusy(true); setMessage("");
    const key = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
    const response = await api("/settlements", {
      method: "POST",
      headers: { "Idempotency-Key": key },
      body: JSON.stringify({
        userId: uid, mode, paidPaise: mode === "partial" ? Math.round(Number(paidRupees) * 100) : undefined,
        method, note,
      }),
    });
    const result = await response.json() as { entry?: LedgerEntry; error?: { message: string } };
    setBusy(false);
    if (!response.ok || !result.entry) { setMessage(result.error?.message ?? "Settlement failed."); return; }
    setReceipt(result.entry); setReauth(false); setPaidRupees(""); setNote("");
  }

  return (
    <div>
      <h2 className="font-display text-2xl">Record a settlement</h2>
      <p className="mt-2 text-sm text-muted">The server computes the discount. Partial payments earn none.</p>
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && (
        <div className="mt-6 grid gap-6 lg:grid-cols-[1fr_0.9fr]">
          <div className="space-y-4 rounded-[1.5rem] border border-line bg-card p-6">
            <label className="block text-sm font-medium">Customer
              <select value={uid} onChange={(event) => { setUid(event.target.value); setReceipt(null); }} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"><option value="">Choose a customer</option>{data?.customers.map((item) => <option key={item.uid} value={item.uid}>{item.name} · {formatINR(item.balancePaise)}</option>)}</select>
            </label>
            <label className="block text-sm font-medium">Mode
              <select value={mode} onChange={(event) => setMode(event.target.value as "full" | "partial")} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"><option value="full">Full settlement (10% off)</option><option value="partial">Partial payment (no discount)</option></select>
            </label>
            {mode === "partial" && <label className="block text-sm font-medium">Amount received (₹)<input type="number" step="0.01" value={paidRupees} onChange={(e) => setPaidRupees(e.target.value)} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>}
            <label className="block text-sm font-medium">Method<select value={method} onChange={(e) => setMethod(e.target.value as "cash" | "upi")} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"><option value="cash">Cash</option><option value="upi">UPI</option></select></label>
            <label className="block text-sm font-medium">Note<textarea value={note} onChange={(e) => setNote(e.target.value)} rows={2} className="mt-2 w-full rounded-xl border border-line bg-cream p-3" /></label>
            <label className="flex items-start gap-3 rounded-xl bg-sand p-4 text-sm"><input type="checkbox" checked={reauth} onChange={(e) => setReauth(e.target.checked)} className="mt-1 h-4 w-4" />I re-authenticated with the customer present.</label>
            <button type="button" onClick={submit} disabled={busy || !uid} className="button-primary w-full disabled:opacity-50">{busy ? "Recording…" : "Confirm settlement"}</button>
            {message && <p role="alert" className="text-sm text-brand">{message}</p>}
          </div>

          <div className="h-fit rounded-[1.5rem] border border-line bg-maroon p-6 text-cream">
            <p className="eyebrow text-marigold">Math before confirming</p>
            {!customer ? <p className="mt-5 text-cream/70">Choose a customer to see the settlement.</p> : (
              <div className="mt-5 space-y-4 text-sm">
                <div className="flex justify-between"><span className="text-cream/65">Outstanding</span><span className="font-mono">{formatINR(balance)}</span></div>
                <div className="flex justify-between"><span className="text-cream/65">Discount</span><span className="font-mono text-marigold">{formatINR(preview?.discountPaise ?? 0)}</span></div>
                <div className="flex justify-between border-t border-cream/20 pt-4"><span className="text-cream/65">To collect</span><span className="font-mono text-lg text-marigold">{formatINR(preview?.paidPaise ?? 0)}</span></div>
                <div className="flex justify-between"><span className="text-cream/65">Balance after</span><span className="font-mono">{formatINR(preview?.balanceAfterPaise ?? balance)}</span></div>
              </div>
            )}
            {receipt && (
              <div className="mt-6 rounded-xl border border-cream/20 bg-cream/10 p-4">
                <p className="text-xs uppercase tracking-widest text-marigold">Receipt</p>
                <p className="mt-2 font-mono text-sm">{receipt.id}</p>
                <p className="mt-1 text-sm">Collected {formatINR(receipt.paidPaise)} · {receipt.method}</p>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
