"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { Plus } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { addToCart } from "@/lib/cart";
import type { Product } from "@/lib/types";

export function ProductDetail({ product }: { product: Product }) {
  const { api } = useSession();
  const [price, setPrice] = useState(product.pricePaise);
  const [added, setAdded] = useState(false);

  useEffect(() => {
    let live = true;
    api("/prices")
      .then((response) => response.json() as Promise<{ prices: Record<string, { pricePaise: number }> }>)
      .then((data) => { if (live && data.prices[product.id]) setPrice(data.prices[product.id].pricePaise); })
      .catch(() => undefined);
    return () => { live = false; };
  }, [api, product.id]);

  return (
    <div className="grid gap-10 lg:grid-cols-[1.05fr_0.95fr]">
      <div className="relative aspect-square overflow-hidden rounded-[2rem] border border-line bg-card shadow-warm">
        <Image src={product.imageUrl} alt={product.name} fill sizes="(max-width: 1024px) 100vw, 50vw" className="object-cover" priority />
      </div>
      <div className="flex flex-col justify-center">
        <Link href="/menu" className="eyebrow text-brand inline-flex min-h-11 w-fit items-center">← Back to menu</Link>
        <p className="font-tamil mt-4 text-sm text-brand">{product.nameTa}</p>
        <h1 className="font-display mt-2 text-[clamp(2.8rem,6vw,4.5rem)] leading-[0.98] tracking-[-0.03em]">{product.name}</h1>
        <p className="mt-5 max-w-lg text-base leading-relaxed text-muted">{product.description}</p>
        <p className="font-tamil mt-3 text-sm text-muted">{product.descriptionTa}</p>
        <div className="mt-8 flex items-end gap-4">
          <p className="font-mono text-3xl text-brand">{formatINR(price)}</p>
          <p className="text-xs text-muted">set by the shop</p>
        </div>
        <div className="mt-8 flex flex-wrap gap-3">
          <button type="button" onClick={() => { addToCart(product, price); setAdded(true); }} className="button-primary">
            <Plus size={17} aria-hidden /> Add to basket
          </button>
          <Link href="/preorder" className="button-secondary">Go to basket</Link>
        </div>
        {added && <p role="status" className="mt-4 text-sm text-leaf">Added. You can preorder it now.</p>}
      </div>
    </div>
  );
}
