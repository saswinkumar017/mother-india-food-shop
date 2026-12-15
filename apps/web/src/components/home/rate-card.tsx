import Link from "next/link";
import { ArrowUpRight } from "lucide-react";
import { formatINRCompact } from "@/lib/money";

export type RateRow = {
  slug: string;
  name: string;
  nameTa: string;
  description: string;
  pricePaise: number;
  categoryName: string;
};

type RateCardProps = {
  rows: RateRow[];
  totalLines: number;
  discountRateBps: number;
};

export function RateCard({ rows, totalLines, discountRateBps }: RateCardProps) {
  const discountPercent = Math.round(discountRateBps / 100);

  return (
    <section className="bg-cream" aria-labelledby="rates-heading">
      <div className="mx-auto max-w-[1440px] px-5 py-14 sm:px-8 lg:px-10 lg:py-20">
        <div className="flex flex-wrap items-end justify-between gap-x-10 gap-y-6 border-b-2 border-pine pb-5">
          <div>
            <p className="eyebrow text-brand">Printed rates</p>
            <h2
              id="rates-heading"
              className="font-display mt-2 max-w-[16ch] text-[clamp(2.1rem,4vw,3.7rem)] font-black leading-[0.98] tracking-[-0.015em] text-pine"
            >
              The whole counter, priced in the open.
            </h2>
          </div>
          <div className="max-w-[26rem]">
            <p className="text-sm leading-relaxed text-ink/65">
              These are the rates at the counter today. Pick a line, read what is in it, and
              order it for pickup.
            </p>
            <Link
              href="/menu"
              className="group mt-3 inline-flex min-h-11 items-center gap-2 font-mono text-[11px] uppercase tracking-[0.16em] text-brand"
            >
              All {totalLines} lines on the menu
              <ArrowUpRight size={14} aria-hidden className="transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
            </Link>
          </div>
        </div>

        <div className="mt-2 grid gap-x-16 lg:grid-cols-2">
          {rows.map((row, index) => (
            <Link
              key={row.slug}
              href={`/menu/${row.slug}`}
              className="group grid grid-cols-[1.4rem_minmax(0,1fr)_auto] items-baseline gap-x-2 border-b border-ink/15 py-4 transition-colors hover:border-brand/60 sm:grid-cols-[1.9rem_minmax(0,1fr)_minmax(1.5rem,0.35fr)_auto] sm:gap-x-3"
            >
              <span className="font-mono text-[10px] text-brand/70">{String(index + 1).padStart(2, "0")}</span>
              <span className="min-w-0">
                <span className="font-mono text-[10px] uppercase tracking-[0.16em] text-ink/50">{row.categoryName}</span>
                <span className="font-display mt-0.5 flex items-baseline gap-2 text-[1.2rem] font-bold leading-tight text-ink group-hover:text-brand">
                  {row.name}
                  <span lang="ta" className="font-tamil truncate text-[12px] font-normal text-ink/55">
                    {row.nameTa}
                  </span>
                </span>
                <span className="mt-0.5 line-clamp-1 text-[12px] leading-relaxed text-ink/55">{row.description}</span>
              </span>
              <span aria-hidden className="mb-1 hidden self-end border-b border-dotted border-ink/30 sm:block" />
              <span className="font-mono text-[13px] font-medium text-ink">{formatINRCompact(row.pricePaise)}</span>
            </Link>
          ))}
        </div>

        <div className="mt-8 flex flex-wrap items-center justify-between gap-4 border-y-2 border-marigold bg-paper px-4 py-4 sm:px-6">
          <p className="text-sm text-ink/75">
            <span className="font-display text-base font-bold text-ink">Regulars settle the tab.</span>{" "}
            A full settlement takes {discountPercent}% off the counter total.
          </p>
          <Link
            href="/login"
            className="inline-flex min-h-11 items-center gap-2 font-mono text-[11px] uppercase tracking-[0.16em] text-brand underline decoration-brand/30 underline-offset-4 hover:decoration-brand"
          >
            Open your ledger
            <ArrowUpRight size={14} aria-hidden />
          </Link>
        </div>
      </div>
    </section>
  );
}
