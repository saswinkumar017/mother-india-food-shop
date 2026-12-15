"use client";

import { useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { Audience, Offer } from "@/lib/types";

interface OffersData { offers: Offer[] }

const blank = (): Offer => ({
  id: `o-${Date.now()}`, title: "", titleTa: "", description: "", audience: "public", kind: "percent",
  percentBps: 1000, flatOffPaise: null, productIds: [], startsAt: "2020-01-01T00:00:00+05:30",
  endsAt: "2099-12-31T23:59:59+05:30", isActive: true, bannerImageUrl: "/images/hero-festive-sweets.jpg", sortOrder: 99,
});

export function OffersPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<OffersData>("/admin/offers");
  const [editing, setEditing] = useState<Offer | null>(null);

  async function save(offer: Offer) {
    const exists = data?.offers.some((item) => item.id === offer.id);
    await api(`/admin/offers${exists ? `/${offer.id}` : ""}`, { method: exists ? "PATCH" : "POST", body: JSON.stringify({ ...offer, id: exists ? offer.id : `o-${offer.title.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/(^-|-$)/g, "")}` }) });
    setEditing(null); reload();
  }

  return (
    <div>
      <div className="flex items-center justify-between"><h2 className="font-display text-2xl">Offers</h2><button type="button" onClick={() => setEditing(blank())} className="button-primary !min-h-10">New offer</button></div>
      <p className="mt-2 text-sm text-muted">Audience is configuration: everyone or regulars only. Guests never receive member offers.</p>
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && (
        <div className="mt-6 space-y-3">
          {data?.offers.map((offer) => (
            <div key={offer.id} className="flex flex-wrap items-center gap-4 rounded-[1.25rem] border border-line bg-card p-5">
              <div className="flex-1"><p className="font-display text-lg">{offer.title}</p><p className="mt-1 text-sm text-muted">{offer.description}</p></div>
              <span className={`rounded-full px-3 py-1 text-xs ${offer.audience === "regular" ? "bg-maroon text-cream" : "bg-sand text-ink"}`}>{offer.audience === "regular" ? "Regulars only" : "Everyone"}</span>
              <span className="font-mono text-sm text-brand">{offer.kind === "percent" ? `${(offer.percentBps ?? 0) / 100}%` : formatINR(offer.flatOffPaise ?? 0)}</span>
              <button type="button" onClick={() => setEditing(offer)} className="min-h-11 rounded-xl border border-line px-3 text-xs">Edit</button>
              <button type="button" onClick={async () => { if (window.confirm("Remove this offer?")) { await api(`/admin/offers/${offer.id}`, { method: "DELETE" }); reload(); } }} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand">Remove</button>
            </div>
          ))}
        </div>
      )}
      {editing && (
        <form className="mt-8 space-y-4 rounded-[1.5rem] border border-line bg-card p-6" onSubmit={(event) => { event.preventDefault(); save(editing); }}>
          <h3 className="font-display text-xl">Offer details</h3>
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="text-sm font-medium">Title<input required value={editing.title} onChange={(e) => setEditing({ ...editing, title: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            <label className="text-sm font-medium">Tamil title<input value={editing.titleTa} onChange={(e) => setEditing({ ...editing, titleTa: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            <label className="text-sm font-medium">Audience<select value={editing.audience} onChange={(e) => setEditing({ ...editing, audience: e.target.value as Audience })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"><option value="public">Everyone</option><option value="regular">Regulars only</option></select></label>
            <label className="text-sm font-medium">Kind<select value={editing.kind} onChange={(e) => setEditing({ ...editing, kind: e.target.value as Offer["kind"] })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"><option value="percent">Percent</option><option value="flat">Flat amount</option></select></label>
            <label className="text-sm font-medium">Percent off<input type="number" value={(editing.percentBps ?? 0) / 100} onChange={(e) => setEditing({ ...editing, percentBps: Number(e.target.value) * 100 })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            <label className="text-sm font-medium">Flat off (₹)<input type="number" step="0.01" value={(editing.flatOffPaise ?? 0) / 100} onChange={(e) => setEditing({ ...editing, flatOffPaise: Math.round(Number(e.target.value) * 100) })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
          </div>
          <label className="block text-sm font-medium">Description<textarea value={editing.description} onChange={(e) => setEditing({ ...editing, description: e.target.value })} rows={2} className="mt-2 w-full rounded-xl border border-line bg-cream p-3" /></label>
          <div className="flex gap-3"><button className="button-primary" type="submit">Save offer</button><button type="button" onClick={() => setEditing(null)} className="button-secondary">Cancel</button></div>
        </form>
      )}
    </div>
  );
}
