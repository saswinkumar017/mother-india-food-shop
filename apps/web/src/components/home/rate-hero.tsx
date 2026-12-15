"use client";

import Image from "next/image";
import Link from "next/link";
import { ArrowDownRight, ArrowUpRight, MapPin } from "lucide-react";
import { useState } from "react";
import { formatINRCompact } from "@/lib/money";

export type RateHeroLead = {
  slug: string;
  name: string;
  description: string;
  pricePaise: number;
};

export type RateHeroCategory = {
  slug: string;
  name: string;
  nameTa: string;
  count: number;
  minPricePaise: number;
  art: { src: string; alt: string };
  lead: RateHeroLead | null;
};

export type RateHeroProps = {
  shopName: string;
  locality: string;
  hours: string;
  categories: RateHeroCategory[];
  campaign: { title: string; href: string } | null;
};

export function RateHero({ shopName, locality, hours, categories, campaign }: RateHeroProps) {
  const [active, setActive] = useState(0);
  const current = categories[Math.min(active, categories.length - 1)];

  return (
    <section className="relative overflow-hidden border-b-2 border-marigold/70 bg-pine text-cream" aria-labelledby="hero-title">
      <div className="mx-auto max-w-[1440px] px-5 sm:px-8 lg:px-10">
        <div className="flex flex-wrap items-baseline justify-between gap-x-8 gap-y-1 border-b border-cream/20 py-3.5 font-mono text-[10px] uppercase tracking-[0.22em] text-cream/60">
          <p className="hidden sm:block">
            {shopName} <span className="mx-1 text-marigold">/</span> {locality}
          </p>
          <p className="sm:hidden">
            <span className="text-cream/40">Open</span> <span className="text-cream/85">{hours}</span>
          </p>
          <p className="hidden sm:block">
            <span className="text-cream/40">Counter hours</span> <span className="text-cream/85">{hours}</span>
          </p>
        </div>

        <div className="grid md:grid-cols-[1.02fr_0.98fr] md:items-stretch">
          <div className="rise-in flex flex-col pt-6 md:py-8 md:pr-8 lg:py-9 lg:pr-10">
            <p className="eyebrow flex items-center gap-2.5 text-marigold">
              <span aria-hidden className="h-1.5 w-1.5 rounded-full bg-marigold" />
              The counter rate card
            </p>
            <h1
              id="hero-title"
              className="font-display mt-3 max-w-[13ch] text-[clamp(2.35rem,4.3vw,4.35rem)] font-black leading-[0.94] tracking-[-0.02em] text-cream"
            >
              The counter, printed to the rupee.
            </h1>
            <p className="mt-3 flex flex-wrap items-baseline gap-x-3 gap-y-1">
              <span lang="ta" className="font-tamil text-[1.2rem] font-medium text-cream/85">
                இனிப்பு
              </span>
              <span className="hidden font-mono text-[10.5px] uppercase tracking-[0.2em] text-cream/50 lg:inline">
                Sweets &amp; savouries, made in small batches
              </span>
            </p>

            <Link
              href="/menu"
              className="group mt-4 inline-flex min-h-12 w-fit items-center gap-2 rounded-full bg-marigold px-5 py-3 text-[13px] font-bold text-ink transition-colors hover:bg-cream md:hidden"
            >
              Shop the whole counter
              <ArrowUpRight size={16} aria-hidden className="transition-transform duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
            </Link>
          </div>

          <div className="relative mt-5 aspect-[4/3] overflow-hidden bg-pine-dark sm:aspect-[16/10] md:col-start-2 md:row-span-2 md:row-start-1 md:mt-0 md:aspect-auto md:h-full md:min-h-[440px] lg:min-h-[560px]">
            {categories.map((category, index) => (
              <Image
                key={category.slug}
                src={category.art.src}
                alt={category.art.alt}
                fill
                priority={index === 0}
                sizes="(min-width: 1024px) 48vw, 100vw"
                aria-hidden={active !== index}
                className={`object-cover transition-[opacity,transform] duration-700 ease-out ${
                  active === index ? "scale-100 opacity-100" : "pointer-events-none scale-[1.03] opacity-0"
                }`}
              />
            ))}
            <span aria-hidden className="absolute inset-x-0 bottom-0 h-[62%] bg-gradient-to-t from-pine via-pine/85 to-transparent" />

            <p className="absolute left-0 top-6 hidden bg-marigold px-2 py-3 font-mono text-[10px] font-medium uppercase tracking-[0.22em] text-ink [writing-mode:vertical-rl] md:block">
              Today at the counter
            </p>

            {current?.lead ? (
              <div className="absolute inset-x-0 bottom-0 z-10 p-4 sm:p-6 lg:p-7">
                <div className="flex items-end justify-between gap-4">
                  <div className="min-w-0">
                    <p className="font-mono text-[10.5px] uppercase tracking-[0.2em] text-marigold">
                      {current.name}
                    </p>
                    <Link
                      href={`/menu/${current.lead.slug}`}
                      className="font-display group mt-1 flex min-h-11 items-start gap-2 text-[clamp(1.35rem,2.3vw,2rem)] font-bold leading-tight text-cream"
                    >
                      <span className="decoration-marigold decoration-2 underline-offset-4 group-hover:underline">
                        {current.lead.name}
                      </span>
                      <ArrowUpRight
                        size={18}
                        aria-hidden
                        className="mt-1 shrink-0 text-marigold transition-transform duration-300 group-hover:-translate-y-1 group-hover:translate-x-1"
                      />
                    </Link>
                    <p className="mt-1 line-clamp-2 max-w-[34ch] text-[13px] leading-relaxed text-cream/75">
                      {current.lead.description}
                    </p>
                  </div>
                  <p className="shrink-0 font-mono text-xl text-marigold">{formatINRCompact(current.lead.pricePaise)}</p>
                </div>
              </div>
            ) : null}
          </div>

          <div className="rise-in pb-5 md:pb-8 md:pr-8 lg:pb-9 lg:pr-10" style={{ animationDelay: "80ms" }}>
            <nav aria-label="Counter categories" className="mt-5 border-t border-cream/20 md:mt-5 lg:mt-7">
              {categories.map((category, index) => (
                <Link
                  key={category.slug}
                  href={`/menu?category=${category.slug}`}
                  onMouseEnter={() => setActive(index)}
                  onFocus={() => setActive(index)}
                  className="group grid grid-cols-[1fr_auto] items-center gap-x-3 gap-y-0.5 border-b border-cream/15 py-2.5 transition-colors hover:bg-cream/[0.04] lg:py-3"
                >
                  <span className="min-w-0">
                    <span className="font-display block text-[clamp(1.4rem,2.6vw,2.35rem)] font-black uppercase leading-[1.04] tracking-[-0.01em] text-cream transition-colors group-hover:text-marigold">
                      {category.name}
                    </span>
                    <span lang="ta" className="font-tamil mt-0.5 block text-[12px] leading-tight text-cream/65">
                      {category.nameTa}
                    </span>
                  </span>
                  <span className="text-right font-mono text-[11px] leading-relaxed text-cream/60">
                    {category.count} lines
                    <br />
                    <span className="text-marigold/90">from {formatINRCompact(category.minPricePaise)}</span>
                  </span>
                </Link>
              ))}
            </nav>

            <div className="mt-5 flex flex-wrap items-center gap-x-6 gap-y-3">
              <Link
                href="/menu"
                className="group hidden min-h-12 items-center gap-2 rounded-full bg-marigold px-5 py-3 text-[13px] font-bold text-ink transition-colors hover:bg-cream md:inline-flex"
              >
                Shop the whole counter
                <ArrowUpRight size={16} aria-hidden className="transition-transform duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
              </Link>
              <Link
                href="/visit"
                className="inline-flex min-h-11 items-center gap-2 text-[12.5px] font-semibold text-cream/75 underline decoration-cream/30 underline-offset-4 transition-colors hover:text-marigold hover:decoration-marigold"
              >
                <MapPin size={14} aria-hidden />
                Find the shop
              </Link>
            </div>
          </div>
        </div>

      </div>

      {campaign ? (
        <Link
          href={campaign.href}
          className="flex min-h-11 items-center justify-center gap-2 border-t border-pine-dark/20 bg-marigold px-4 py-2 text-center text-[12px] font-bold text-ink transition-colors hover:bg-cream"
        >
          <span className="h-1.5 w-1.5 shrink-0 rounded-full bg-brand" aria-hidden />
          {campaign.title}
          <ArrowDownRight size={14} aria-hidden />
        </Link>
      ) : null}
    </section>
  );
}
