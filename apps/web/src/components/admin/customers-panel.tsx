"use client";

import { useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { Customer, LedgerEntry, Order } from "@/lib/types";

interface CustomersData { customers: Customer[] }
interface Detail { customer: Customer; ledger: LedgerEntry[]; orders: Order[] }

export function CustomersPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<CustomersData>("/admin/customers");
  const [query, setQuery] = useState("");
  const [detail, setDetail] = useState<Detail | null>(null);
  const [creating, setCreating] = useState(false);
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");

  async function setStatus(uid: string, action: "approve" | "revoke") {
    if (action === "revoke" && !window.confirm("Remove regular status? Member offers will disappear immediately.")) return;
    await api(`/admin/customers/${uid}/${action}`, { method: "POST" });
    reload();
  }

  async function openDetail(uid: string) {
    const response = await api(`/admin/customers/${uid}`);
    if (response.ok) setDetail(await response.json() as Detail);
  }

  async function create() {
    await api("/admin/customers", { method: "POST", body: JSON.stringify({ name, phone }) });
    setCreating(false); setName(""); setPhone(""); reload();
  }

  const filtered = data?.customers.filter((customer) => `${customer.name} ${customer.phone}`.toLowerCase().includes(query.toLowerCase())) ?? [];

  return (
    <div>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h2 className="font-display text-2xl">Customers</h2>
        <button type="button" onClick={() => setCreating(true)} className="button-primary !min-h-10">New regular</button>
      </div>
      <input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Search name or phone" aria-label="Search customers" className="mt-5 min-h-11 w-full rounded-xl border border-line bg-card px-4" />
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && (
        <div className="mt-5 space-y-3">
          {filtered.map((customer) => (
            <div key={customer.uid} className="flex flex-wrap items-center gap-4 rounded-[1.25rem] border border-line bg-card p-5">
              <div className="flex-1"><p className="font-display text-lg">{customer.name}</p><p className="text-xs text-muted">{customer.phone}</p></div>
              <p className="font-mono text-sm text-brand">{formatINR(customer.balancePaise)}</p>
              <span className={`rounded-full px-3 py-1 text-xs ${customer.isActive ? "bg-leaf/10 text-leaf" : "bg-sand text-muted"}`}>{customer.isActive ? "Approved" : "Pending"}</span>
              <div className="flex gap-2">
                <button type="button" onClick={() => openDetail(customer.uid)} className="min-h-11 rounded-xl border border-line px-3 text-xs">Ledger</button>
                <button type="button" onClick={() => setStatus(customer.uid, customer.isActive ? "revoke" : "approve")} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand">{customer.isActive ? "Revoke" : "Approve"}</button>
              </div>
            </div>
          ))}
        </div>
      )}

      {creating && (
        <form className="mt-8 space-y-4 rounded-[1.5rem] border border-line bg-card p-6" onSubmit={(event) => { event.preventDefault(); create(); }}>
          <h3 className="font-display text-xl">New regular account</h3>
          <label className="block text-sm font-medium">Name<input required value={name} onChange={(e) => setName(e.target.value)} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
          <label className="block text-sm font-medium">Phone<input required value={phone} onChange={(e) => setPhone(e.target.value)} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
          <div className="flex gap-3"><button className="button-primary" type="submit">Create</button><button type="button" onClick={() => setCreating(false)} className="button-secondary">Cancel</button></div>
        </form>
      )}

      {detail && (
        <div className="mt-8 rounded-[1.5rem] border border-line bg-sand p-6">
          <div className="flex items-center justify-between"><h3 className="font-display text-xl">{detail.customer.name} · ledger</h3><button type="button" onClick={() => setDetail(null)} className="text-sm text-brand underline">Close</button></div>
          <div className="mt-4 divide-y divide-line rounded-xl bg-card">
            {detail.ledger.length === 0 ? <p className="p-5 text-sm text-muted">No entries yet.</p> : detail.ledger.map((entry) => (
              <div key={entry.id} className="flex items-start justify-between gap-4 p-4 text-sm">
                <div>
                  <p className="font-medium capitalize">{entry.type}</p>
                  <p className="mt-0.5 text-xs text-muted">{new Date(entry.createdAt).toLocaleDateString("en-IN")}{entry.note ? ` · ${entry.note}` : ""}</p>
                </div>
                <div className="shrink-0 text-right font-mono">
                  {entry.chargePaise > 0 && <p>+{formatINR(entry.chargePaise)}</p>}
                  {entry.paidPaise > 0 && <p className="text-leaf">−{formatINR(entry.paidPaise)} paid</p>}
                  {entry.discountPaise > 0 && <p className="text-brand">−{formatINR(entry.discountPaise)} discount</p>}
                  <p className="mt-1 text-[10px] text-muted">balance {formatINR(entry.balanceAfterPaise)}</p>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
