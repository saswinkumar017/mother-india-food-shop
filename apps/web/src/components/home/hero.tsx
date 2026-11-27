"use client";

import dynamic from "next/dynamic";
import Image from "next/image";
import Link from "next/link";
import { ArrowDown, ArrowUpRight } from "lucide-react";
import { KolamDraw } from "@/components/kolam-draw";

const SweetScene = dynamic(() => import("@/components/three/sweet-scene"), { ssr: false });

export function Hero({ headline, subtitle }: { headline: string; subtitle: string }) {
  return (
    <section className="noise relative min-h-[92vh] overflow-hidden bg-maroon text-cream">
      <div className="absolute inset-0" aria-hidden><SweetScene /></div>
      <div className="pointer-events-none absolute inset-0 bg-gradient-to-br from-maroon via-maroon/85 to-brand/55" aria-hidden />
      <div className="pointer-events-none absolute -left-32 top-1/3 h-72 w-72 rounded-full bg-marigold/20 blur-3xl" aria-hidden />
      <KolamDraw className="pointer-events-none absolute -right-40 -top-40 h-[640px] w-[640px] text-marigold/25 lg:right-[-8rem]" />

      <div className="relative mx-auto flex min-h-[92vh] max-w-7xl flex-col justify-center px-4 pb-16 pt-24 sm:px-6 lg:py-24">
        <div className="grid items-center gap-10 lg:grid-cols-[1.05fr_0.95fr]">
          <div className="reveal-up">
            <div className="flex items-center gap-3">
              <span className="h-px w-10 bg-marigold" aria-hidden />
              <p className="eyebrow text-marigold">Since 1998 · Made fresh daily</p>
            </div>
            <h1 className="font-display mt-6 max-w-3xl text-[clamp(3rem,7.6vw,6.4rem)] leading-[0.93] tracking-[-0.04em]">
              {headline}{" "}
              <em className="type-breathe text-marigold">every morning.</em>
            </h1>
            <p className="font-tamil mt-5 text-lg text-cream/80">அன்றுதொட்டு புதிதாக, எங்கள் அலமாரியில்.</p>
            <p className="mt-4 max-w-lg text-base leading-relaxed text-cream/75">{subtitle}</p>
            <div className="mt-9 flex flex-wrap gap-3">
              <Link href="/menu" className="button-primary !bg-marigold !text-ink hover:!bg-cream">
                See today&apos;s menu <ArrowUpRight size={17} aria-hidden />
              </Link>
              <Link href="/account/card" className="inline-flex min-h-11 items-center gap-2 rounded-full border border-cream/40 px-6 py-3 text-sm font-semibold text-cream transition hover:bg-cream/10">
                Your privilege card
              </Link>
            </div>
            <div className="mt-10 flex flex-wrap gap-x-8 gap-y-3 border-t border-cream/20 pt-6 text-xs text-cream/65">
              <span><strong className="font-mono text-marigold">10%</strong> off for regulars</span>
              <span><strong className="font-mono text-marigold">4</strong> counter categories</span>
              <span><strong className="font-mono text-marigold">Daily</strong> 8 AM – 9 PM</span>
            </div>
          </div>

          <div className="relative hidden h-[520px] lg:block" aria-hidden>
            <div className="parallax-slow absolute right-4 top-0 h-72 w-64 -rotate-6 overflow-hidden rounded-[2rem] border-[6px] border-cream/90 shadow-warm">
              <Image src="/images/halwa-carrot.jpg" alt="" fill sizes="260px" className="object-cover" priority />
            </div>
            <div className="parallax-fast absolute left-2 top-28 h-60 w-56 rotate-3 overflow-hidden rounded-[2rem] border-[6px] border-cream/90 shadow-warm">
              <Image src="/images/hero-jalebi.jpg" alt="" fill sizes="240px" className="object-cover" priority />
            </div>
            <div className="parallax-mid absolute bottom-2 right-16 h-64 w-72 rotate-2 overflow-hidden rounded-[2rem] border-[6px] border-cream/90 shadow-warm">
              <Image src="/images/mysore-pak.jpg" alt="" fill sizes="300px" className="object-cover" priority />
            </div>
            <div className="float-slow absolute bottom-24 left-0 rounded-full bg-marigold px-5 py-3 font-display text-sm text-ink shadow-warm">
              Made by hand, not by machine
            </div>
          </div>
        </div>

        <div className="mt-12 flex items-center gap-3 text-xs uppercase tracking-[0.2em] text-cream/50">
          <ArrowDown size={14} aria-hidden /> Scroll to the counter
        </div>
      </div>
    </section>
  );
}
