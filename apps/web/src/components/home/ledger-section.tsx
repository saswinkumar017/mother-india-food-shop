import Link from "next/link";
import { ArrowUpRight, BookOpen } from "lucide-react";
import { formatINR, settlementDiscount } from "@/lib/money";

type LedgerSectionProps = {
  discountRateBps: number;
  sampleName: string;
  samplePricePaise: number;
  memberOfferCount: number;
};

export function LedgerSection({ discountRateBps, sampleName, samplePricePaise, memberOfferCount }: LedgerSectionProps) {
  const discountPercent = Math.round(discountRateBps / 100);
  const discountPaise = settlementDiscount(samplePricePaise, discountRateBps);
  const settledPaise = samplePricePaise - discountPaise;

  return (
    <section className="ledger-paper relative overflow-hidden bg-paper" aria-labelledby="ledger-heading">
      <div className="mx-auto max-w-[1440px] px-5 py-14 sm:px-8 lg:px-10 lg:py-20">
        <div className="grid items-center gap-10 lg:grid-cols-[0.95fr_1.05fr] lg:gap-16">
          <div>
            <p className="eyebrow text-brand">The regulars&rsquo; ledger</p>
            <h2
              id="ledger-heading"
              className="font-display mt-2 max-w-[14ch] text-[clamp(2.1rem,4vw,3.7rem)] font-black leading-[0.97] tracking-[-0.02em] text-pine"
            >
              Settle the tab, not every visit.
            </h2>
            <p className="mt-4 max-w-lg text-sm leading-relaxed text-ink/65">
              A house account for the counter&rsquo;s regulars. Take what you need on account,
              settle it in one go, and keep the regulars&rsquo; rate on the whole statement.
            </p>

            <dl className="mt-7 grid max-w-lg gap-0 border-t border-ink/15">
              <div className="flex items-baseline justify-between gap-4 border-b border-ink/10 py-3">
                <dt className="text-[12px] uppercase tracking-[0.12em] text-ink/45">Full settlement</dt>
                <dd className="font-display text-2xl font-bold text-brand">{discountPercent}% off</dd>
              </div>
              <div className="flex items-baseline justify-between gap-4 border-b border-ink/10 py-3">
                <dt className="text-[12px] uppercase tracking-[0.12em] text-ink/45">Statement</dt>
                <dd className="font-mono text-[13px] text-ink">One page, running balance</dd>
              </div>
              <div className="flex items-baseline justify-between gap-4 border-b border-ink/10 py-3">
                <dt className="text-[12px] uppercase tracking-[0.12em] text-ink/45">Regulars&rsquo; offers</dt>
                <dd className="font-mono text-[13px] text-ink">{memberOfferCount} on the card</dd>
              </div>
            </dl>

            <div className="mt-7 flex flex-wrap items-center gap-x-6 gap-y-3">
              <Link
                href="/login"
                className="inline-flex min-h-12 items-center gap-2 rounded-full bg-pine px-5 py-3 text-[13px] font-bold text-cream transition-colors hover:bg-brand"
              >
                <BookOpen size={15} aria-hidden />
                Sign in to your ledger
              </Link>
              <Link
                href="/account/card"
                className="group inline-flex min-h-11 items-center gap-2 text-[12.5px] font-semibold text-brand underline decoration-brand/30 underline-offset-4 hover:decoration-brand"
              >
                See the privilege card
                <ArrowUpRight size={14} aria-hidden className="transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
              </Link>
            </div>
          </div>

          <div className="relative mx-auto w-full max-w-[34rem] lg:mx-0">
            <div
              aria-hidden
              className="absolute -left-3 -top-3 hidden h-full w-full border-2 border-pine/25 sm:block"
            />
            <div className="relative -rotate-[0.4deg] border-2 border-pine/70 bg-cream px-5 py-6 shadow-[10px_12px_0_0_rgba(67,11,18,0.10)] sm:px-8 sm:py-8">
              <div className="flex items-start justify-between gap-6 border-b-2 border-pine pb-4">
                <div>
                  <p className="font-display text-xl font-black leading-none text-pine">Mother India</p>
                  <p className="mt-1 font-mono text-[9px] uppercase tracking-[0.18em] text-ink/50">
                    House account · Woraiyur
                  </p>
                </div>
                <span className="-rotate-6 border-2 border-brand px-2 py-1 font-mono text-[9px] font-bold uppercase tracking-[0.18em] text-brand">
                  Regulars
                </span>
              </div>

              <table className="mt-4 w-full border-collapse font-mono text-[11.5px] text-ink">
                <caption className="sr-only">Sample privilege statement, not a real account</caption>
                <tbody>
                  <tr className="border-b border-ink/15">
                    <th scope="row" className="py-2.5 text-left font-normal text-ink/70">
                      {sampleName} <span className="text-ink/40">× 1</span>
                    </th>
                    <td className="py-2.5 text-right">{formatINR(samplePricePaise)}</td>
                  </tr>
                  <tr className="border-b border-ink/15">
                    <th scope="row" className="py-2.5 text-left font-normal text-ink/70">
                      Regulars&rsquo; rate <span className="text-brand">−{discountPercent}%</span>
                    </th>
                    <td className="py-2.5 text-right text-brand">−{formatINR(discountPaise)}</td>
                  </tr>
                  <tr>
                    <th scope="row" className="py-3 text-left font-bold text-pine">You settle</th>
                    <td className="py-3 text-right text-base font-bold text-pine">{formatINR(settledPaise)}</td>
                  </tr>
                </tbody>
              </table>

              <div className="mt-4 border-t border-dashed border-ink/30 pt-3">
                <p className="font-mono text-[9px] uppercase tracking-[0.16em] text-ink/45">
                  Sample statement · real counter rate, example quantity
                </p>
                <p className="mt-1 text-[11px] leading-relaxed text-ink/55">
                  Your own lines and balance stay behind sign-in.
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
