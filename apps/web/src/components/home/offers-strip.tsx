"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Lock } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import type { Offer } from "@/lib/types";

export function OffersStrip() {
  const { api, role } = useSession();
  const [offers, setOffers] = useState<Offer[]>([]);
  const [memberCount, setMemberCount] = useState(0);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  useEffect(() => {
    let live = true;
    api("/offers")
      .then((response) => {
        if (!response.ok) throw new Error("offers_failed");
        return response.json() as Promise<{ offers: Offer[]; memberOfferCount?: number }>;
      })
      .then((data) => {
        if (!live) return;
        setOffers(data.offers.filter((offer) => offer.audience === "public"));
        setMemberCount(data.memberOfferCount ?? data.offers.filter((offer) => offer.audience === "regular").length);
        setState("ready");
      })
      .catch(() => { if (live) setState("error"); });
    return () => { live = false; };
  }, [api]);

  return (
    <section className="mx-auto max-w-7xl px-4 py-20 sm:px-6 sm:py-28">
      <div className="flex flex-wrap items-end justify-between gap-6">
        <div>
          <p className="eyebrow text-brand">05 · Offers</p>
          <h2 className="font-display mt-4 text-[clamp(2.4rem,5vw,4rem)] leading-[1.02] tracking-[-0.03em]">
            A little <em>extra</em>.
          </h2>
        </div>
        <Link href="/offers" className="button-secondary">All offers →</Link>
      </div>

      {state === "loading" && <div className="mt-10 h-40 animate-pulse rounded-[1.75rem] bg-sand" aria-label="Loading offers" />}
      {state === "error" && <p className="mt-10 text-muted">Offers are unavailable right now. Please try again.</p>}
      {state === "ready" && (
        <div className="mt-10 grid gap-4 md:grid-cols-3">
          {offers.map((offer) => (
            <article key={offer.id} className="surface-card relative overflow-hidden p-6 shadow-warm">
              <p className="eyebrow text-brand">{offer.audience === "public" ? "For everyone" : "Regulars only"}</p>
              <h3 className="font-display mt-3 text-2xl text-ink">{offer.title}</h3>
              <p className="font-tamil mt-1 text-sm text-muted">{offer.titleTa}</p>
              <p className="mt-4 text-sm leading-relaxed text-muted">{offer.description}</p>
              <p className="font-mono mt-6 text-lg text-brand">
                {offer.kind === "percent" ? `${(offer.percentBps ?? 0) / 100}% off` : `${formatINR(offer.flatOffPaise ?? 0)} off`}
              </p>
            </article>
          ))}
          {role === "guest" ? (
            <article className="relative flex flex-col justify-between overflow-hidden rounded-[1.75rem] border border-dashed border-brand/40 bg-sand p-6">
              <Lock className="text-brand" size={22} aria-hidden />
              <div>
                <p className="font-display mt-6 text-2xl text-ink">{memberCount} more for regulars</p>
                <p className="mt-2 text-sm text-muted">Our privilege card holders get extra festival offers. Ask at the counter.</p>
              </div>
              <Link href="/login" className="mt-6 text-sm font-semibold text-brand underline underline-offset-4">Sign in as a regular →</Link>
            </article>
          ) : (
            <article className="flex flex-col justify-between rounded-[1.75rem] border border-brand/20 bg-brand/5 p-6">
              <p className="eyebrow text-brand">Privilege active</p>
              <div>
                <p className="font-display mt-6 text-2xl text-ink">Member prices unlocked</p>
                <p className="mt-2 text-sm text-muted">Your extra offers appear on the menu and at checkout.</p>
              </div>
              <Link href="/menu" className="mt-6 text-sm font-semibold text-brand underline underline-offset-4">See member prices →</Link>
            </article>
          )}
        </div>
      )}
    </section>
  );
}
