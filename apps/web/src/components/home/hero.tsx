"use client";

import dynamic from "next/dynamic";
import Image from "next/image";
import Link from "next/link";
import { useState } from "react";
import { ArrowDown, ArrowUpRight, Clock3, Sparkles } from "lucide-react";
import { KolamDraw } from "@/components/kolam-draw";

const SweetScene = dynamic(() => import("@/components/three/sweet-scene"), { ssr: false });

const batches = [
  { time: "6 AM", label: "Halwa on the stove", note: "The first pot is stirred before the shutters open." },
  { time: "9 AM", label: "First bread batch", note: "Sweet bread and buns come out warm." },
  { time: "4 PM", label: "Murukku & mixture", note: "Crisp batches are packed for the evening rush." },
  { time: "7 PM", label: "Festive sweets", note: "Laddu and mysore pak are finished by hand." },
] as const;

function BatchClock() {
  const [active, setActive] = useState(0);
  return (
    <div className="mt-8 max-w-lg rounded-[1.5rem] border border-cream/20 bg-maroon/40 p-5 backdrop-blur-sm">
      <div className="flex items-center gap-2 text-marigold">
        <Clock3 size={15} aria-hidden />
        <span className="eyebrow">A day at the counter</span>
      </div>
      <div className="mt-4 flex items-center gap-5">
        <div className="relative h-20 w-20 shrink-0 rounded-full border border-cream/25">
          <div
            className="absolute inset-1 transition-transform duration-500 ease-out motion-reduce:transition-none"
            style={{ transform: `rotate(${active * 90}deg)` }}
          >
            {batches.map((batch, index) => (
              <span
                key={batch.time}
                className={`absolute left-1/2 top-1/2 h-2.5 w-2.5 -translate-x-1/2 -translate-y-1/2 rounded-full transition-colors ${
                  index === active ? "bg-marigold shadow-[0_0_12px_2px_rgba(230,164,28,0.55)]" : "bg-cream/35"
                }`}
                style={{ transform: `rotate(${index * 90}deg) translateY(-30px)` }}
              />
            ))}
          </div>
          <Sparkles className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 text-cream/70" size={20} aria-hidden />
        </div>
        <div className="min-w-0">
          <p className="font-display text-xl text-cream">{batches[active].label}</p>
          <p className="mt-1 text-sm text-cream/65">{batches[active].note}</p>
          <div className="mt-3 flex flex-wrap gap-2">
            {batches.map((batch, index) => (
              <button
                key={batch.time}
                type="button"
                onClick={() => setActive(index)}
                aria-pressed={active === index}
                className={`rounded-full border px-3 py-1 font-mono text-[11px] transition ${
                  active === index
                    ? "border-marigold bg-marigold text-ink"
                    : "border-cream/30 text-cream/70 hover:border-marigold hover:text-cream"
                }`}
              >
                {batch.time}
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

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
            <BatchClock />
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
