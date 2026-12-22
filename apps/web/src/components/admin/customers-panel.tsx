"use client";

import { useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import type { Customer } from "@/lib/types";

interface CustomersData { customers: Customer[] }

export function CustomersPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<CustomersData>("/admin/customers");
  const [query, setQuery] = useState("");
  const [creating, setCreating] = useState(false);
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");

  async function setActive(uid: string, active: boolean, name: string) {
    if (!active && !window.confirm(`Deactivate ${name}? They will not be able to place new preorders.`)) return;
    await api(`/admin/customers/${uid}`, { method: "PATCH", body: JSON.stringify({ isActive: active }) });
    reload();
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
        <button type="button" onClick={() => setCreating(true)} className="button-primary !min-h-10">New customer</button>
      </div>
      <p className="mt-2 text-sm text-muted">Every active customer can sign in, see offers and preorder alike.</p>
      <input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Search name or phone" aria-label="Search customers" className="mt-5 min-h-11 w-full rounded-xl border border-line bg-card px-4" />
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && (
        <div className="mt-5 space-y-3">
          {filtered.map((customer) => (
            <div key={customer.uid} className="flex flex-wrap items-center gap-4 rounded-[1.25rem] border border-line bg-card p-5">
              <div className="min-w-0 flex-1">
                <p className="font-display text-lg">{customer.name}</p>
                <p className="text-xs text-muted">{customer.phone}</p>
              </div>
              <span className="rounded-full bg-sand px-3 py-1 text-xs text-ink">{customer.role === "admin" ? "Admin" : "Customer"}</span>
              <span className={`rounded-full px-3 py-1 text-xs ${customer.isActive ? "bg-leaf/10 text-leaf" : "bg-sand text-muted"}`}>{customer.isActive ? "Active" : "Inactive"}</span>
              <button type="button" onClick={() => setActive(customer.uid, !customer.isActive, customer.name)} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand">{customer.isActive ? "Deactivate" : "Reactivate"}</button>
            </div>
          ))}
        </div>
      )}

      {creating && (
        <form className="mt-8 space-y-4 rounded-[1.5rem] border border-line bg-card p-6" onSubmit={(event) => { event.preventDefault(); create(); }}>
          <h3 className="font-display text-xl">New customer account</h3>
          <label className="block text-sm font-medium">Name<input required value={name} onChange={(e) => setName(e.target.value)} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
          <label className="block text-sm font-medium">Phone<input required value={phone} onChange={(e) => setPhone(e.target.value)} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
          <div className="flex gap-3"><button className="button-primary" type="submit">Create</button><button type="button" onClick={() => setCreating(false)} className="button-secondary">Cancel</button></div>
        </form>
      )}
    </div>
  );
}
