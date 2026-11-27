"use client";

import { useRef } from "react";
import Image from "next/image";
import { motion, useReducedMotion, useScroll, useTransform, type MotionValue } from "framer-motion";

const chapters = [
  {
    number: "01",
    image: "/images/shop-counter.jpg",
    alt: "The Mother India counter in the morning",
    title: "The counter opens.",
    body: "Doors up, trays out. Everything you see is made here, in small batches, before the day begins.",
  },
  {
    number: "02",
    image: "/images/halwa-carrot.jpg",
    alt: "Carrot halwa being served",
    title: "The halwa is stirred.",
    body: "Ghee, milk, lentils, nuts — slow work that cannot be rushed. That is the whole secret.",
  },
  {
    number: "03",
    image: "/images/hero-festive-sweets.jpg",
    alt: "A spread of festive sweets",
    title: "Your tab grows.",
    body: "Regulars preorder and collect. Every completed order lands on the card, line by line.",
  },
  {
    number: "04",
    image: "/images/laddu.jpg",
    alt: "Hand-rolled laddu",
    title: "You settle, we smile.",
    body: "Once a month, or whenever you like. Full balance, 10% off, one clean line in the ledger.",
  },
];

const ranges = [
  [0, 0.06, 0.18, 0.28],
  [0.24, 0.31, 0.43, 0.53],
  [0.49, 0.56, 0.68, 0.78],
  [0.74, 0.81, 0.93, 1],
];

function Chapter({ progress, index }: { progress: MotionValue<number>; index: number }) {
  const item = chapters[index];
  const range = ranges[index];
  const opacity = useTransform(progress, range, [0, 1, 1, 0]);
  const scale = useTransform(progress, [range[0], range[3]], [1.12, 1]);
  const y = useTransform(progress, [range[0], range[3]], [30, 0]);

  return (
    <motion.div style={{ opacity }} className="absolute inset-0">
      <motion.div style={{ scale }} className="relative h-full w-full">
        <Image src={item.image} alt={item.alt} fill sizes="100vw" className="object-cover" />
      </motion.div>
      <motion.div style={{ y }} className="absolute inset-0 flex flex-col justify-end bg-gradient-to-t from-maroon via-maroon/55 to-transparent p-6 pb-20 sm:p-12 lg:p-20">
        <p className="font-mono text-xs text-marigold">{item.number} / 04</p>
        <h3 className="font-display mt-4 max-w-2xl text-[clamp(2.6rem,6vw,5rem)] leading-[0.98] text-cream">{item.title}</h3>
        <p className="mt-4 max-w-lg text-sm leading-relaxed text-cream/80 sm:text-base">{item.body}</p>
      </motion.div>
    </motion.div>
  );
}

export function CounterStory() {
  const ref = useRef<HTMLDivElement>(null);
  const reduced = useReducedMotion();
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end end"] });

  if (reduced) {
    return (
      <section className="mx-auto max-w-7xl px-4 py-20 sm:px-6">
        <p className="eyebrow text-brand">The counter · a day in four moments</p>
        <div className="mt-8 grid gap-6 sm:grid-cols-2">
          {chapters.map((item) => (
            <article key={item.number} className="surface-card overflow-hidden">
              <div className="relative aspect-[4/3]"><Image src={item.image} alt={item.alt} fill sizes="50vw" className="object-cover" /></div>
              <div className="p-6"><p className="font-mono text-xs text-brand">{item.number} / 04</p><h3 className="font-display mt-2 text-2xl">{item.title}</h3><p className="mt-2 text-sm text-muted">{item.body}</p></div>
            </article>
          ))}
        </div>
      </section>
    );
  }

  return (
    <section ref={ref} className="relative h-[400vh] bg-maroon" aria-label="A day at the counter">
      <div className="sticky top-0 h-screen overflow-hidden">
        <Chapter progress={scrollYProgress} index={0} />
        <Chapter progress={scrollYProgress} index={1} />
        <Chapter progress={scrollYProgress} index={2} />
        <Chapter progress={scrollYProgress} index={3} />
        <div className="pointer-events-none absolute bottom-8 left-1/2 z-10 h-1 w-32 -translate-x-1/2 overflow-hidden rounded-full bg-cream/20">
          <motion.div className="h-full bg-marigold" style={{ scaleX: scrollYProgress, transformOrigin: "left" }} />
        </div>
      </div>
    </section>
  );
}
