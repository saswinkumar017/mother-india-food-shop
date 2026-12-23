"use client";

import { useCallback, useEffect, useState } from "react";
import { Tag } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINRCompact } from "@/lib/money";
import type { Offer } from "@/lib/types";

function valueLabel(offer: Offer) {
  return offer.kind === "percent" ? `${(offer.percentBps ?? 0) / 100}% off` : `${formatINRCompact(offer.flatOffPaise ?? 0)} off`;
}

function OfferCard({ offer }: { offer: Offer }) {
  return (
    <article className="surface-card group overflow-hidden">
      <div className="relative h-52 overflow-hidden">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={offer.bannerImageUrl || "/images/hero-festive-sweets.jpg"}
          alt=""
          width={2000}
          height={1500}
          loading="lazy"
          decoding="async"
          className="h-full w-full object-cover transition duration-700 group-hover:scale-105"
        />
        <div className="absolute inset-0 bg-gradient-to-t from-maroon/70 via-maroon/10 to-transparent" aria-hidden />
        <span className="absolute left-4 top-4 inline-flex items-center gap-1.5 rounded-full bg-marigold px-3 py-1.5 text-[11px] font-bold uppercase tracking-[0.12em] text-ink">
          <Tag size={12} aria-hidden />{valueLabel(offer)}
        </span>
        <p className="absolute bottom-4 left-4 right-4 font-tamil text-sm text-cream/90">{offer.titleTa}</p>
      </div>
      <div className="p-5">
        <h3 className="font-display text-2xl leading-tight text-ink">{offer.title}</h3>
        <p className="mt-2 text-sm leading-relaxed text-muted">{offer.description}</p>
      </div>
    </article>
  );
}

export function OffersPage({ initialOffers = [] }: { initialOffers?: Offer[] }) {
  const { api } = useSession();
  const [offers, setOffers] = useState<Offer[]>(initialOffers);
  const [state, setState] = useState<"loading" | "ready" | "error">(
    initialOffers.length > 0 ? "ready" : "loading",
  );
  const [degraded, setDegraded] = useState(false);

  const fetchOffers = useCallback(async () => {
    const response = await api("/offers");
    if (!response.ok) throw new Error("offers_failed");
    const data = (await response.json()) as { offers: Offer[] };
    return data.offers;
  }, [api]);

  function applyOffers(next: Offer[]) {
    setOffers(next);
    setDegraded(false);
    setState("ready");
  }

  function applyFailure() {
    if (initialOffers.length > 0) {
      // Keep showing the server-seeded board; flag degraded.
      setState("ready");
      setDegraded(true);
    } else {
      setState("error");
    }
  }

  function load() {
    if (offers.length === 0) setState("loading");
    fetchOffers().then(applyOffers).catch(applyFailure);
  }

  useEffect(() => {
    let live = true;
    fetchOffers()
      .then((next) => { if (live) applyOffers(next); })
      .catch(() => { if (live) applyFailure(); });
    return () => { live = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [fetchOffers]);

  if (state === "loading") {
    return (
      <div className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3" aria-busy>
        {Array.from({ length: 3 }).map((_, index) => <div key={index} className="h-72 animate-pulse rounded-[1.75rem] bg-sand" />)}
      </div>
    );
  }

  if (state === "error") {
    return (
      <div className="mt-10 rounded-[1.75rem] border border-line bg-card p-8 text-center">
        <h2 className="font-display text-2xl text-ink">The board is out of reach</h2>
        <p className="mt-2 text-sm text-muted">Check your connection and try again.</p>
        <button type="button" onClick={load} className="button-primary mt-5">Try again</button>
      </div>
    );
  }

  return (
    <div className="mt-12 space-y-10">
      {degraded ? (
        <div role="status" className="flex flex-wrap items-center justify-between gap-4 rounded-[1.75rem] border border-line bg-card px-6 py-5">
          <p className="max-w-xl text-sm leading-relaxed text-muted">
            The live offer board couldn&apos;t be reached, so you&apos;re seeing the offers
            published with this page. They refresh when the connection returns.
          </p>
          <button type="button" onClick={load} className="button-primary min-h-11 shrink-0">Try again</button>
        </div>
      ) : null}
      <section>
        <div>
          <p className="eyebrow text-brand">At the counter</p>
          <h2 className="font-display mt-2 text-[clamp(1.8rem,3vw,2.6rem)] leading-tight tracking-[-0.02em] text-ink">Live offers.</h2>
          <p className="mt-2 text-xs text-muted">{offers.length} {offers.length === 1 ? "offer" : "offers"}</p>
        </div>
        {offers.length === 0 ? (
          <div className="mt-6 rounded-[1.75rem] border border-dashed border-line bg-card/60 px-6 py-10 text-center">
            <h3 className="font-display text-2xl text-ink">No offers to show right now</h3>
            <p className="mx-auto mt-2 max-w-md text-sm text-muted">Check back soon for festival offers from the shop.</p>
          </div>
        ) : (
          <div className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {offers.map((offer) => <OfferCard key={offer.id} offer={offer} />)}
          </div>
        )}
      </section>
    </div>
  );
}
