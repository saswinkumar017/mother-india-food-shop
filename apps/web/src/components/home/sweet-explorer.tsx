"use client";

import { useState } from "react";
import Image from "next/image";
import Link from "next/link";
import dynamic from "next/dynamic";
import { AnimatePresence, motion } from "framer-motion";

const DisplacementGallery = dynamic(() => import("@/components/three/displacement-gallery"), { ssr: false });

const sweets = [
  { id: "wheat-halwa", name: "Wheat Halwa", ta: "கோதுமை அல்வா", note: "Slow-cooked with ghee until it turns deep amber.", image: "/images/halwa-wheat.jpg" },
  { id: "carrot-halwa", name: "Carrot Halwa", ta: "காரட் அல்வா", note: "Milk, ghee and nuts, stirred for hours.", image: "/images/halwa-carrot.jpg" },
  { id: "moong-dal-halwa", name: "Moong Dal Halwa", ta: "பாசிப்பருப்பு அல்வா", note: "Roasted lentils with a nutty, golden finish.", image: "/images/halwa-moong.jpg" },
  { id: "badam-halwa", name: "Badam Halwa", ta: "பாதாம் அல்வா", note: "Almond-rich, warm, and finished with raisins.", image: "/images/halwa-badam.jpg" },
];

export function SweetExplorer() {
  const [active, setActive] = useState(0);
  const sweet = sweets[active];

  return (
    <section className="overflow-hidden border-y border-line bg-sand py-20 sm:py-28">
      <div className="mx-auto max-w-7xl px-4 sm:px-6">
        <p className="eyebrow text-brand">Choose your halwa · உங்கள் அல்வா</p>
        <h2 className="font-display mt-4 max-w-2xl text-[clamp(2.4rem,5vw,4rem)] leading-[1.02] tracking-[-0.03em]">
          Pick a spoon. <em>We&apos;ll do the rest.</em>
        </h2>

        <div className="mt-12 grid gap-8 lg:grid-cols-[1.05fr_0.95fr] lg:items-center">
          <div className="relative h-[360px] overflow-hidden rounded-[2rem] border border-line bg-card shadow-warm sm:h-[480px]">
            <AnimatePresence mode="wait">
              <motion.div key={sweet.id} initial={{ opacity: 0, scale: 1.06 }} animate={{ opacity: 1, scale: 1 }} exit={{ opacity: 0, scale: 0.98 }} transition={{ duration: 0.55, ease: [0.2, 0.8, 0.2, 1] }} className="absolute inset-0">
                <Image src={sweet.image} alt={sweet.name} fill sizes="(max-width: 1024px) 100vw, 52vw" className="object-cover" />
              </motion.div>
            </AnimatePresence>
            <DisplacementGallery images={sweets.map((item) => item.image)} active={active} />
            <div className="pointer-events-none absolute inset-x-0 bottom-0 bg-gradient-to-t from-maroon/85 to-transparent p-6 pt-20 text-cream">
              <p className="font-tamil text-sm text-marigold">{sweet.ta}</p>
              <p className="font-display mt-1 text-3xl">{sweet.name}</p>
            </div>
          </div>

          <div>
            <AnimatePresence mode="wait">
              <motion.p key={sweet.id} initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: -10 }} transition={{ duration: 0.3 }} className="max-w-md text-lg leading-relaxed text-muted">
                {sweet.note}
              </motion.p>
            </AnimatePresence>
            <div className="mt-8 space-y-2">
              {sweets.map((item, index) => (
                <button key={item.id} type="button" onClick={() => setActive(index)} aria-pressed={active === index} className={`flex min-h-14 w-full items-center gap-4 rounded-[1.25rem] border px-5 text-left transition ${active === index ? "border-brand bg-card shadow-warm" : "border-transparent bg-card/50 hover:bg-card"}`}>
                  <span className="font-mono text-xs text-brand">0{index + 1}</span>
                  <span className="font-display flex-1 text-xl">{item.name}</span>
                  <span className="font-tamil hidden text-xs text-muted sm:block">{item.ta}</span>
                  <span className={`h-2.5 w-2.5 rounded-full ${active === index ? "bg-marigold" : "bg-border"}`} aria-hidden />
                </button>
              ))}
            </div>
            <Link href={`/menu/${sweet.id}`} className="button-primary mt-8">See today&apos;s price →</Link>
          </div>
        </div>
      </div>
    </section>
  );
}
