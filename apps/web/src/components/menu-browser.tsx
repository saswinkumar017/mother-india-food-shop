"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { Check, Plus, Search } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { addToCart } from "@/lib/cart";
import type { Category, Product } from "@/lib/types";

function ProductCard({ product, price, onAdded }: { product: Product; price: number; onAdded: (id: string) => void }) {
  return (
    <article className="surface-card tilt-card flex h-full flex-col overflow-hidden shadow-warm">
      <Link href={`/menu/${product.slug}`} className="relative block aspect-square shrink-0 overflow-hidden">
        <Image src={product.imageUrl} alt={product.name} fill sizes="(max-width: 640px) 100vw, (max-width: 1024px) 50vw, 33vw" className="object-cover" />
        {product.isFeatured && <span className="absolute left-4 top-4 rounded-full bg-marigold px-3 py-1 text-[10px] font-bold uppercase tracking-[0.14em] text-ink">Featured</span>}
      </Link>
      <div className="flex flex-1 flex-col p-5">
        <p className="font-tamil line-clamp-1 min-h-4 text-xs leading-relaxed text-brand">{product.nameTa}</p>
        <Link href={`/menu/${product.slug}`} className="font-display mt-1 line-clamp-2 min-h-11 block text-2xl leading-tight text-ink">{product.name}</Link>
        <p className="mt-2 line-clamp-2 text-sm leading-relaxed text-muted">{product.description}</p>
        <div className="mt-auto flex items-end justify-between gap-3 pt-5">
          <div>
            <p className="eyebrow text-muted">From</p>
            <p className="font-mono mt-1 text-lg leading-none text-brand">{formatINR(price)}</p>
          </div>
          <button type="button" onClick={() => onAdded(product.id)} aria-label={`Add ${product.name} to basket`} className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-maroon text-cream transition hover:bg-brand">
            <Plus size={19} aria-hidden />
          </button>
        </div>
      </div>
    </article>
  );
}

function CategoryChips({ categories, category, onSelect, className = "" }: { categories: Category[]; category: string; onSelect: (id: string) => void; className?: string }) {
  return (
    <div className={`flex gap-2 ${className}`}>
      <button type="button" onClick={() => onSelect("all")} className={`inline-flex min-h-11 shrink-0 items-center rounded-full px-4 py-2 text-xs font-semibold transition ${category === "all" ? "bg-maroon text-cream" : "bg-sand text-ink hover:bg-sand/70"}`}>All</button>
      {categories.map((item) => (
        <button key={item.id} type="button" onClick={() => onSelect(item.id)} className={`inline-flex min-h-11 shrink-0 items-center rounded-full px-4 py-2 text-xs font-semibold transition ${category === item.id ? "bg-maroon text-cream" : "bg-sand text-ink hover:bg-sand/70"}`}>
          {item.name}
        </button>
      ))}
    </div>
  );
}

export function MenuBrowser({ initialCategories, initialProducts, initialCategory = "all" }: { initialCategories: Category[]; initialProducts: Product[]; initialCategory?: string }) {
  const { api } = useSession();
  const [prices, setPrices] = useState<Record<string, number>>({});
  const [category, setCategory] = useState(initialCategory);
  const [query, setQuery] = useState("");
  const [status, setStatus] = useState<"loading" | "ready" | "error">("loading");
  const [added, setAdded] = useState<string | null>(null);

  useEffect(() => {
    if (!added) return;
    const timer = window.setTimeout(() => setAdded(null), 2600);
    return () => window.clearTimeout(timer);
  }, [added]);

  // Live offer prices are an enhancement over the
  // server-rendered catalogue: if the fetch fails we still show every
  // product at its catalogue price, with a retry — never a blank menu.
  const fetchPrices = useCallback(async () => {
    const response = await api("/prices");
    if (!response.ok) throw new Error("prices_failed");
    const data = (await response.json()) as { prices: Record<string, { pricePaise: number }> };
    return Object.fromEntries(Object.entries(data.prices).map(([id, value]) => [id, value.pricePaise]));
  }, [api]);

  const loadPrices = useCallback(() => {
    setStatus("loading");
    fetchPrices()
      .then((map) => { setPrices(map); setStatus("ready"); })
      .catch(() => setStatus("error"));
  }, [fetchPrices]);

  useEffect(() => {
    let live = true;
    fetchPrices()
      .then((map) => { if (live) { setPrices(map); setStatus("ready"); } })
      .catch(() => { if (live) setStatus("error"); });
    return () => { live = false; };
  }, [fetchPrices]);

  const visible = useMemo(() => initialProducts.filter((product) => {
    const matchesCategory = category === "all" || product.categoryId === category;
    const haystack = `${product.name} ${product.nameTa} ${product.description} ${product.tags.join(" ")}`.toLowerCase();
    return matchesCategory && haystack.includes(query.trim().toLowerCase()) && product.isAvailable;
  }), [initialProducts, category, query]);

  const groups = useMemo(() => initialCategories
    .map((item) => ({ category: item, products: visible.filter((product) => product.categoryId === item.id) }))
    .filter((group) => group.products.length > 0), [initialCategories, visible]);

  const grouped = category === "all" && query.trim() === "";
  const add = (product: Product) => {
    addToCart(product, prices[product.id] ?? product.pricePaise);
    setAdded(product.name);
  };

  return (
    <div>
      <div className="sticky top-[var(--mi-head)] z-30 -mx-4 border-b border-line bg-cream/95 px-4 py-3 shadow-[0_14px_24px_-24px_rgba(67,11,18,0.55)] backdrop-blur-xl sm:mx-0 sm:rounded-2xl sm:border sm:px-4">
        <div className="flex flex-wrap items-center gap-3">
          <label className="relative min-w-[220px] flex-1">
            <span className="sr-only">Search the menu</span>
            <Search size={16} className="absolute left-4 top-1/2 -translate-y-1/2 text-muted" aria-hidden />
            <input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Search halwa, mysore pak…" className="min-h-11 w-full rounded-full border border-line bg-card pl-11 pr-4 text-sm text-ink outline-none focus:border-brand" />
          </label>
          <Link href="/preorder" className="button-primary !min-h-11 !px-5">Basket →</Link>
        </div>
        <div className="mt-2 hidden items-center justify-between gap-3 sm:flex">
          <CategoryChips categories={initialCategories} category={category} onSelect={setCategory} />
          {status === "loading" ? (
            <span role="status" className="shrink-0 text-[11px] font-semibold uppercase tracking-[0.14em] text-muted">Live prices…</span>
          ) : null}
        </div>
      </div>
      <div className="mt-3 sm:hidden">
        <CategoryChips categories={initialCategories} category={category} onSelect={setCategory} className="flex-wrap" />
      </div>

      {status === "error" && (
        <div role="status" className="mt-10 flex flex-wrap items-center justify-between gap-4 rounded-[1.5rem] border border-line bg-card px-6 py-5">
          <p className="max-w-xl text-sm leading-relaxed text-muted">
            Live counter prices couldn&apos;t be loaded just now — you&apos;re seeing the shop&apos;s
            catalogue prices below. Offer prices apply in your basket once prices reload.
          </p>
          <button type="button" onClick={loadPrices} className="button-primary min-h-11 shrink-0">Try again</button>
        </div>
      )}
      {visible.length === 0 && (
        <div className="mt-10 rounded-[1.5rem] border border-dashed border-line bg-card/60 px-6 py-12 text-center">
          <h3 className="font-display text-2xl text-ink">Nothing matches that search</h3>
          <p className="mt-2 text-sm text-muted">Try another sweet, savoury or bakery line.</p>
        </div>
      )}

      {visible.length > 0 && (
        <div className="mt-8" aria-live="polite" aria-busy={status === "loading"}>
          {grouped ? (
            <div className="space-y-12">
              {groups.map(({ category: group, products }) => (
                <section key={group.id}>
                  <div className="flex flex-wrap items-end justify-between gap-3 border-b border-line pb-3">
                    <div>
                      <p className="font-tamil text-xs text-brand">{group.nameTa}</p>
                      <h2 className="font-display text-3xl leading-tight text-ink">{group.name}</h2>
                    </div>
                    <span className="text-xs text-muted">{products.length} {products.length === 1 ? "item" : "items"}</span>
                  </div>
                  <div className="mt-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                    {products.map((product) => <ProductCard key={product.id} product={product} price={prices[product.id] ?? product.pricePaise} onAdded={() => add(product)} />)}
                  </div>
                </section>
              ))}
            </div>
          ) : (
            <>
              <div className="flex items-end justify-between gap-3 border-b border-line pb-3">
                <h2 className="font-display text-3xl text-ink">{category === "all" ? "Search results" : initialCategories.find((item) => item.id === category)?.name ?? "The counter"}</h2>
                <span className="text-xs text-muted">{visible.length} {visible.length === 1 ? "item" : "items"}</span>
              </div>
              <div className="mt-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                {visible.map((product) => <ProductCard key={product.id} product={product} price={prices[product.id] ?? product.pricePaise} onAdded={() => add(product)} />)}
              </div>
            </>
          )}
        </div>
      )}

      <div role="status" aria-live="polite" className={`fixed bottom-24 left-1/2 z-40 -translate-x-1/2 transition duration-300 sm:bottom-8 ${added ? "translate-y-0 opacity-100" : "pointer-events-none translate-y-2 opacity-0"}`}>
        <p className="flex items-center gap-2 rounded-full bg-maroon px-5 py-3 text-sm font-semibold text-cream shadow-warm">
          <Check size={15} className="text-marigold" aria-hidden />{added ? `${added} added to your basket` : "Added to your basket"}
        </p>
      </div>
    </div>
  );
}
