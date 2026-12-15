"use client";

import { useCallback, useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowRight, LockKeyhole, Sparkles, Tag } from "lucide-react";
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
        <img src={offer.bannerImageUrl || "/images/hero-festive-sweets.jpg"} alt="" className="h-full w-full object-cover transition duration-700 group-hover:scale-105" />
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

export function OffersPage({
  initialOffers = [],
  initialMemberCount = 0,
}: {
  initialOffers?: Offer[];
  initialMemberCount?: number;
}) {
  const { api, role } = useSession();
  const router = useRouter();
  const [offers, setOffers] = useState<Offer[]>(initialOffers);
  const [state, setState] = useState<"loading" | "ready" | "error">(
    initialOffers.length > 0 || initialMemberCount > 0 ? "ready" : "loading",
  );
  const [degraded, setDegraded] = useState(false);
  const [fetched, setFetched] = useState(false);

  const fetchOffers = useCallback(async () => {
    const response = await api("/offers");
    if (!response.ok) throw new Error("offers_failed");
    const data = (await response.json()) as { offers: Offer[] };
    return data.offers;
  }, [api]);

  function applyOffers(next: Offer[]) {
    setOffers(next);
    setFetched(true);
    setDegraded(false);
    setState("ready");
  }

  function applyFailure() {
    if (initialOffers.length > 0 || initialMemberCount > 0) {
      // Keep showing the server-seeded public board; flag degraded.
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

  const memberOffers = offers.filter((offer) => offer.audience === "regular");
  const publicOffers = offers.filter((offer) => offer.audience === "public");
  const memberCount = fetched ? memberOffers.length : Math.max(memberOffers.length, initialMemberCount);
  const isGuest = role === "guest";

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
    <div className="mt-12 space-y-16">
      {degraded ? (
        <div role="status" className="flex flex-wrap items-center justify-between gap-4 rounded-[1.75rem] border border-line bg-card px-6 py-5">
          <p className="max-w-xl text-sm leading-relaxed text-muted">
            The live offer board couldn&apos;t be reached — you&apos;re seeing the public offers
            published with this page. Member offers refresh when the connection returns.
          </p>
          <button type="button" onClick={load} className="button-primary min-h-11 shrink-0">Try again</button>
        </div>
      ) : null}
      <section>
        <div>
          <p className="eyebrow text-brand">For everyone</p>
          <h2 className="font-display mt-2 text-[clamp(1.8rem,3vw,2.6rem)] leading-tight tracking-[-0.02em] text-ink">At the counter, today.</h2>
          <p className="mt-2 text-xs text-muted">{publicOffers.length} public {publicOffers.length === 1 ? "offer" : "offers"}</p>
        </div>
        <div className="mt-6 grid gap-4 sm:grid-cols-2">
          {publicOffers.map((offer) => <OfferCard key={offer.id} offer={offer} />)}
        </div>
      </section>

      <section>
        <div>
          <p className="eyebrow text-brand">For regular customers</p>
          <h2 className="font-display mt-2 text-[clamp(1.8rem,3vw,2.6rem)] leading-tight tracking-[-0.02em] text-ink">Your card pays off.</h2>
        </div>

        {isGuest ? (
          <div className="mt-6 overflow-hidden rounded-[1.75rem] border border-line bg-maroon p-7 text-cream sm:p-9">
            <div className="flex flex-col gap-6 sm:flex-row sm:items-center sm:justify-between">
              <div className="max-w-lg">
                <p className="inline-flex items-center gap-2 text-xs font-semibold uppercase tracking-[0.18em] text-marigold"><LockKeyhole size={14} aria-hidden />{memberCount} member-only {memberCount === 1 ? "offer" : "offers"}</p>
                <h3 className="font-display mt-3 text-3xl leading-tight">Unlocked when the shop approves your card.</h3>
                <p className="mt-2 text-sm text-cream/70">Ask at the counter, then sign in to see member prices and offers automatically.</p>
              </div>
              <button type="button" onClick={() => router.push("/login")} className="button-primary shrink-0 !bg-marigold !text-ink hover:!bg-cream">
                Sign in <ArrowRight size={16} aria-hidden />
              </button>
            </div>
          </div>
        ) : memberOffers.length === 0 ? (
          <div className="mt-6 rounded-[1.75rem] border border-dashed border-line bg-card/60 px-6 py-10 text-center">
            <h3 className="font-display text-2xl text-ink">No member offers to show right now</h3>
            <p className="mx-auto mt-2 max-w-md text-sm text-muted">
              {degraded
                ? "Member offers are part of the live board — try again when the connection is back."
                : "When the shop publishes regulars-only offers, they appear here automatically."}
            </p>
            {degraded ? (
              <button type="button" onClick={load} className="button-primary mt-5 min-h-11">Try again</button>
            ) : null}
          </div>
        ) : (
          <div className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {memberOffers.map((offer) => (
              <article key={offer.id} className="relative flex h-full flex-col overflow-hidden rounded-[1.75rem] border border-marigold/40 bg-card p-6 shadow-warm">
                <Sparkles className="absolute right-5 top-5 text-marigold" size={22} aria-hidden />
                <span className="inline-flex w-fit rounded-full bg-marigold/15 px-3 py-1 text-[10px] font-bold uppercase tracking-[0.14em] text-brand">Regulars only</span>
                <h3 className="font-display mt-4 max-w-[85%] text-2xl leading-tight text-ink">{offer.title}</h3>
                <p className="font-tamil mt-1 text-xs text-brand">{offer.titleTa}</p>
                <p className="mt-3 text-sm leading-relaxed text-muted">{offer.description}</p>
                <p className="font-mono mt-auto pt-5 text-xl text-brand">{valueLabel(offer)}</p>
              </article>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
