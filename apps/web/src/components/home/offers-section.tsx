import Link from "next/link";
import { ArrowUpRight, LockKeyhole } from "lucide-react";
import { formatINRCompact } from "@/lib/money";
import type { Offer } from "@/lib/types";

type OffersSectionProps = {
  offers: Offer[];
  memberOfferCount: number;
};

function offerValue(offer: Offer): string {
  if (offer.kind === "percent" && offer.percentBps) return `${Math.round(offer.percentBps / 100)}% off`;
  if (offer.kind === "flat" && offer.flatOffPaise) return `${formatINRCompact(offer.flatOffPaise)} off`;
  return "At the counter";
}

export function OffersSection({ offers, memberOfferCount }: OffersSectionProps) {
  return (
    <section className="bg-cream" aria-labelledby="offers-heading">
      <div className="mx-auto max-w-[1440px] px-5 py-14 sm:px-8 lg:px-10 lg:py-20">
        <div className="flex flex-wrap items-end justify-between gap-x-10 gap-y-4 border-b-2 border-pine pb-5">
          <div>
            <p className="eyebrow text-brand">On the board</p>
            <h2
              id="offers-heading"
              className="font-display mt-2 max-w-[17ch] text-[clamp(2.1rem,4vw,3.7rem)] font-black leading-[0.98] tracking-[-0.015em] text-pine"
            >
              Offers, stamped where you can see them.
            </h2>
          </div>
          <Link
            href="/offers"
            className="group inline-flex min-h-11 items-center gap-2 font-mono text-[11px] uppercase tracking-[0.16em] text-brand"
          >
            All offers at the counter
            <ArrowUpRight size={14} aria-hidden className="transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
          </Link>
        </div>

        {offers.length > 0 ? (
          <ul className="mt-2">
            {offers.map((offer, index) => (
              <li key={offer.id}>
                <Link
                  href="/offers"
                  className="group grid grid-cols-[1.4rem_minmax(0,1fr)_auto] items-center gap-x-2.5 border-b border-ink/15 py-4 transition-colors hover:border-brand/60 sm:grid-cols-[1.9rem_minmax(0,1fr)_max-content_auto] sm:gap-x-4"
                >
                  <span className="font-mono text-[10px] text-brand/70">{String(index + 1).padStart(2, "0")}</span>
                  <span className="min-w-0">
                    <span className="font-display block text-[1.2rem] font-bold leading-tight text-ink group-hover:text-brand">
                      {offer.title}
                    </span>
                    <span className="mt-0.5 line-clamp-2 block text-[12.5px] leading-relaxed text-ink/55">
                      {offer.description}
                    </span>
                  </span>
                  <span className="hidden font-mono text-[11px] uppercase tracking-[0.12em] text-brand sm:block">
                    {offerValue(offer)}
                  </span>
                  <span className="flex items-center gap-3">
                    <span className="font-mono text-[11px] text-brand sm:hidden">{offerValue(offer)}</span>
                    <ArrowUpRight
                      size={16}
                      aria-hidden
                      className="text-ink/30 transition-all duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5 group-hover:text-brand"
                    />
                  </span>
                </Link>
              </li>
            ))}
          </ul>
        ) : (
          <p className="border-b border-ink/15 py-6 text-sm text-ink/60">
            No public offers on the board just now. The counter rates still stand.
          </p>
        )}

        <div className="mt-7 flex flex-wrap items-center justify-between gap-4 bg-marigold px-4 py-4 sm:px-6">
          <p className="flex items-center gap-2.5 text-sm font-semibold text-ink">
            <LockKeyhole size={16} aria-hidden className="text-pine" />
            {memberOfferCount > 0
              ? `${memberOfferCount} regulars-only ${memberOfferCount === 1 ? "offer sits" : "offers sit"} behind your card.`
              : "The regulars' offers sit behind your card."}
          </p>
          <Link
            href="/login"
            className="inline-flex min-h-11 items-center gap-2 font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-pine underline decoration-pine/40 underline-offset-4 hover:decoration-pine"
          >
            Sign in to open them
            <ArrowUpRight size={14} aria-hidden />
          </Link>
        </div>
      </div>
    </section>
  );
}
