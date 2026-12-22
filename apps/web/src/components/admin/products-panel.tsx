"use client";

import { useState } from "react";
import Image from "next/image";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { Category, Product } from "@/lib/types";

interface ProductsData { products: Product[] }
interface CategoriesData { categories: Category[] }

type Availability = NonNullable<Product["availability"]>;

const availabilityLabels: Record<Availability, string> = {
  available: "Available",
  sold_out: "Sold out",
  temporarily_unavailable: "Temporarily unavailable",
};

function availabilityOf(product: Product): Availability {
  return product.availability ?? (product.isAvailable ? "available" : "sold_out");
}

export function ProductsPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<ProductsData>("/admin/products");
  const { data: categoryData } = useAdminData<CategoriesData>("/admin/categories");
  const [editing, setEditing] = useState<Product | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function save(product: Product) {
    setBusy(true); setMessage("");
    const exists = data?.products.some((item) => item.id === product.id) ?? false;
    const payload = exists ? product : { ...product, id: product.slug };
    const response = await api(`/admin/products${exists ? `/${product.id}` : ""}`, {
      method: exists ? "PATCH" : "POST",
      body: JSON.stringify(payload),
    });
    setBusy(false);
    if (!response.ok) { setMessage("Could not save the product."); return; }
    setEditing(null); reload();
  }

  async function toggle(product: Product) {
    await api(`/admin/products/${product.id}/availability`, { method: "POST" });
    reload();
  }

  async function remove(product: Product) {
    if (!window.confirm(`Archive ${product.name}? This cannot be undone.`)) return;
    await api(`/admin/products/${product.id}`, { method: "DELETE" });
    reload();
  }

  return (
    <div>
      <div className="flex items-center justify-between"><h2 className="font-display text-2xl">Products</h2><button type="button" onClick={() => setEditing({ id: `p-${Date.now()}`, slug: "", name: "", nameTa: "", description: "", descriptionTa: "", categoryId: categoryData?.categories[0]?.id ?? "cat-sweets", pricePaise: 0, imageUrl: "/images/mysore-pak.jpg", isAvailable: true, availability: "available", sortOrder: 99, tags: [], isFeatured: false })} className="button-primary !min-h-10">New product</button></div>
      <p className="mt-2 text-sm text-muted">Prices are in rupees here; the API stores integer paise.</p>
      {message && <p role="alert" className="mt-3 text-sm text-brand">{message}</p>}
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "error" && <p className="mt-6 text-muted">Products unavailable.</p>}
      {state === "ready" && (
        <div className="mt-6 space-y-3">
          {data?.products.map((product) => (
            <div key={product.id} className="flex flex-wrap items-center gap-4 rounded-[1.25rem] border border-line bg-card p-4">
              <div className="relative h-16 w-16 shrink-0 overflow-hidden rounded-xl"><Image src={product.imageUrl} alt="" fill sizes="64px" className="object-cover" /></div>
              <div className="min-w-0 flex-1"><p className="font-display text-lg">{product.name}</p><p className="font-mono text-sm text-brand">{formatINR(product.pricePaise)}</p></div>
              <span className={`rounded-full px-3 py-1 text-xs ${availabilityOf(product) === "available" ? "bg-leaf/10 text-leaf" : "bg-sand text-muted"}`}>{availabilityLabels[availabilityOf(product)]}</span>
              <div className="flex gap-2">
                <button type="button" onClick={() => toggle(product)} className="min-h-11 rounded-xl border border-line px-3 text-xs">Toggle</button>
                <button type="button" onClick={() => setEditing(product)} className="min-h-11 rounded-xl border border-line px-3 text-xs">Edit</button>
                <button type="button" onClick={() => remove(product)} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand">Archive</button>
              </div>
            </div>
          ))}
        </div>
      )}

      {editing && (
        <form className="mt-8 space-y-4 rounded-[1.5rem] border border-line bg-card p-6" onSubmit={(event) => { event.preventDefault(); save(editing); }}>
          <h3 className="font-display text-xl">{data?.products.some((item) => item.id === editing.id) ? "Edit product" : "New product"}</h3>
          <div className="grid gap-4 sm:grid-cols-2">
            {([
              ["name", "Name", editing.name], ["nameTa", "Tamil name", editing.nameTa],
              ["slug", "Slug", editing.slug], ["imageUrl", "Image URL", editing.imageUrl],
            ] as const).map(([field, label, value]) => (
              <label key={field} className="text-sm font-medium">{label}<input required={field === "name" || field === "slug"} value={value} onChange={(event) => setEditing({ ...editing, [field]: event.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            ))}
            <label className="text-sm font-medium">Price (₹)<input type="number" step="0.01" value={editing.pricePaise / 100} onChange={(event) => setEditing({ ...editing, pricePaise: Math.round(Number(event.target.value) * 100) })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            <label className="text-sm font-medium">Category
              <select value={editing.categoryId} onChange={(event) => setEditing({ ...editing, categoryId: event.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3">
                {(categoryData?.categories ?? []).map((category) => <option key={category.id} value={category.id}>{category.name}</option>)}
              </select>
            </label>
            <label className="text-sm font-medium">Availability
              <select
                value={availabilityOf(editing)}
                onChange={(event) => {
                  const availability = event.target.value as Availability;
                  setEditing({ ...editing, availability, isAvailable: availability === "available" });
                }}
                className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
              >
                {(Object.keys(availabilityLabels) as Availability[]).map((value) => <option key={value} value={value}>{availabilityLabels[value]}</option>)}
              </select>
            </label>
          </div>
          <label className="block text-sm font-medium">Description<textarea value={editing.description} onChange={(event) => setEditing({ ...editing, description: event.target.value })} rows={2} className="mt-2 w-full rounded-xl border border-line bg-cream p-3" /></label>
          <div className="flex flex-wrap gap-3"><button type="submit" disabled={busy} className="button-primary disabled:opacity-60">{busy ? "Saving…" : "Save product"}</button><button type="button" onClick={() => setEditing(null)} className="button-secondary">Cancel</button></div>
        </form>
      )}
    </div>
  );
}
