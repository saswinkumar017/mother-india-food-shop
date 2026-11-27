"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { Lock } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import type { Offer } from "@/lib/types";

export function OffersPage() {
  const { api, role } = useSession();
  const [offers, setOffers] = useState<Offer[]>([]);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  useEffect(() => {
    let live = true;
    api("/offers")
      .then((response) => { if (!response.ok) throw new Error("offers_failed"); return response.json() as Promise<{ offers: Offer[] }>; })
      .then((data) => { if (live) { setOffers(data.offers); setState("ready"); } })
      .catch(() => { if (live) setState("error"); });
    return () => { live = false; };
  }, [api]);

  const memberOffers = offers.filter((offer) => offer.audience === "regular");
  const publicOffers = offers.filter((offer) => offer.audience === "public");

  return (
    <div>
      {state === "loading" && <div className="mt-10 h-72 animate-pulse rounded-[2rem] bg-sand" aria-label="Loading offers" />}
      {state === "error" && <p className="mt-10 text-muted">Offers could not be loaded. Check your connection.</p>}
      {state === "ready" && (
        <>
          <h2 className="font-display mt-12 text-3xl">For everyone</h2>
          <div className="mt-6 grid gap-5 md:grid-cols-2">
            {publicOffers.map((offer) => (
              <article key={offer.id} className="surface-card overflow-hidden shadow-warm">
                <div className="relative h-48">
                  <Image src={offer.bannerImageUrl} alt="" fill sizes="(max-width: 768px) 100vw, 50vw" className="object-cover" />
                  <div className="absolute inset-0 bg-gradient-to-t from-maroon/70 to-transparent" aria-hidden />
                </div>
                <div className="p-6">
                  <p className="font-tamil text-xs text-brand">{offer.titleTa}</p>
                  <h3 className="font-display mt-1 text-2xl">{offer.title}</h3>
                  <p className="mt-3 text-sm text-muted">{offer.description}</p>
                  <p className="font-mono mt-4 text-lg text-brand">{offer.kind === "percent" ? `${(offer.percentBps ?? 0) / 100}% off` : `${formatINR(offer.flatOffPaise ?? 0)} off`}</p>
                </div>
              </article>
            ))}
          </div>

          <h2 className="font-display mt-16 text-3xl">For regular customers</h2>
          {role === "guest" ? (
            <div className="mt-6 flex flex-wrap items-center gap-6 rounded-[1.75rem] border border-dashed border-brand/40 bg-sand p-8">
              <Lock className="text-brand" size={24} aria-hidden />
              <div className="flex-1">
                <p className="font-display text-2xl">{memberOffers.length} member-only offers</p>
                <p className="mt-1 text-sm text-muted">These are shown only to approved regular customers. Ask at the counter.</p>
              </div>
              <Link href="/login" className="button-primary">Sign in</Link>
            </div>
          ) : (
            <div className="mt-6 grid gap-5 md:grid-cols-2">
              {memberOffers.map((offer) => (
                <article key={offer.id} className="rounded-[1.75rem] border border-brand/20 bg-brand/5 p-6">
                  <p className="eyebrow text-brand">Regulars only</p>
                  <h3 className="font-display mt-3 text-2xl">{offer.title}</h3>
                  <p className="font-tamil mt-1 text-sm text-muted">{offer.titleTa}</p>
                  <p className="mt-3 text-sm text-muted">{offer.description}</p>
                  <p className="font-mono mt-4 text-lg text-brand">{offer.kind === "percent" ? `${(offer.percentBps ?? 0) / 100}% off` : `${formatINR(offer.flatOffPaise ?? 0)} off`}</p>
                </article>
              ))}
            </div>
          )}
        </>
      )}
    </div>
  );
}
