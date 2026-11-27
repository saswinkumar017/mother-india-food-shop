"use client";

import { useEffect, useMemo, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { Plus, Search } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { addToCart } from "@/lib/cart";
import type { Category, Product } from "@/lib/types";

export function MenuBrowser({ initialCategories, initialProducts }: { initialCategories: Category[]; initialProducts: Product[] }) {
  const { api } = useSession();
  const [prices, setPrices] = useState<Record<string, number>>({});
  const [category, setCategory] = useState("all");
  const [query, setQuery] = useState("");
  const [status, setStatus] = useState<"loading" | "ready" | "error">("loading");
  const [added, setAdded] = useState<string | null>(null);

  useEffect(() => {
    let live = true;
    api("/prices")
      .then((response) => { if (!response.ok) throw new Error("prices_failed"); return response.json() as Promise<{ prices: Record<string, { pricePaise: number }> }>; })
      .then((data) => {
        if (!live) return;
        setPrices(Object.fromEntries(Object.entries(data.prices).map(([id, value]) => [id, value.pricePaise])));
        setStatus("ready");
      })
      .catch(() => { if (live) setStatus("error"); });
    return () => { live = false; };
  }, [api]);

  const visible = useMemo(() => initialProducts.filter((product) => {
    const matchesCategory = category === "all" || product.categoryId === category;
    const matchesQuery = `${product.name} ${product.nameTa} ${product.description}`.toLowerCase().includes(query.toLowerCase());
    return matchesCategory && matchesQuery && product.isAvailable;
  }), [initialProducts, category, query]);

  return (
    <div>
      <div className="sticky top-[72px] z-30 -mx-4 border-b border-line bg-cream/95 px-4 py-4 backdrop-blur-xl sm:mx-0 sm:rounded-2xl sm:border sm:px-4">
        <div className="flex flex-wrap items-center gap-3">
          <label className="relative flex-1">
            <span className="sr-only">Search the menu</span>
            <Search size={16} className="absolute left-4 top-1/2 -translate-y-1/2 text-muted" aria-hidden />
            <input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Search halwa, mysore pak…" className="min-h-11 w-full rounded-full border border-line bg-card pl-11 pr-4 text-sm text-ink outline-none focus:border-brand" />
          </label>
          <Link href="/preorder" className="button-primary !min-h-11 !px-5">Basket →</Link>
        </div>
        <div className="mt-3 flex gap-2 overflow-x-auto pb-1">
          <button type="button" onClick={() => setCategory("all")} className={`shrink-0 rounded-full px-4 py-2 text-xs font-semibold ${category === "all" ? "bg-maroon text-cream" : "bg-sand text-ink"}`}>All</button>
          {initialCategories.map((item) => (
            <button key={item.id} type="button" onClick={() => setCategory(item.id)} className={`shrink-0 rounded-full px-4 py-2 text-xs font-semibold ${category === item.id ? "bg-maroon text-cream" : "bg-sand text-ink"}`}>
              {item.name}
            </button>
          ))}
        </div>
      </div>

      {status === "loading" && <div className="mt-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">{Array.from({ length: 6 }).map((_, index) => <div key={index} className="h-80 animate-pulse rounded-[1.75rem] bg-sand" />)}</div>}
      {status === "error" && <p className="mt-10 text-muted">Prices are unavailable. Check your connection and try again.</p>}
      {status === "ready" && visible.length === 0 && <p className="mt-10 text-muted">Nothing matches that search. Try another name.</p>}

      {status === "ready" && visible.length > 0 && (
        <div className="mt-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {visible.map((product) => {
            const price = prices[product.id] ?? product.pricePaise;
            return (
              <article key={product.id} className="surface-card tilt-card overflow-hidden shadow-warm">
                <Link href={`/menu/${product.slug}`} className="relative block aspect-[4/3]">
                  <Image src={product.imageUrl} alt={product.name} fill sizes="(max-width: 640px) 100vw, 33vw" className="object-cover" />
                  {product.isFeatured && <span className="absolute left-4 top-4 rounded-full bg-marigold px-3 py-1 text-[10px] font-bold uppercase tracking-[0.14em] text-ink">Featured</span>}
                </Link>
                <div className="p-5">
                  <p className="font-tamil text-xs text-brand">{product.nameTa}</p>
                  <Link href={`/menu/${product.slug}`} className="font-display mt-1 block text-2xl text-ink">{product.name}</Link>
                  <p className="mt-2 line-clamp-2 text-sm text-muted">{product.description}</p>
                  <div className="mt-5 flex items-center justify-between">
                    <div>
                      <p className="eyebrow text-muted">From</p>
                      <p className="font-mono mt-1 text-lg text-brand">{formatINR(price)}</p>
                    </div>
                    <button type="button" onClick={() => { addToCart(product, price); setAdded(product.id); }} aria-label={`Add ${product.name} to basket`} className="flex h-11 w-11 items-center justify-center rounded-full bg-maroon text-cream transition hover:bg-brand">
                      <Plus size={19} aria-hidden />
                    </button>
                  </div>
                  {added === product.id && <p role="status" className="mt-3 text-xs text-leaf">Added to your basket</p>}
                </div>
              </article>
            );
          })}
        </div>
      )}
    </div>
  );
}
