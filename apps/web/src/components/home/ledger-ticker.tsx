"use client";

import { useEffect, useRef } from "react";
import { animate, useInView } from "framer-motion";
import { formatINR } from "@/lib/money";

const rows = [
  { label: "Order completed", detail: "Wheat halwa × 2", value: 16200, sign: "+", tone: "text-cream" },
  { label: "Settlement discount", detail: "10% on the full tab", value: 1620, sign: "−", tone: "text-marigold" },
  { label: "Cash received", detail: "Recorded at the counter", value: 14580, sign: "−", tone: "text-cream" },
];

export function LedgerTicker() {
  const root = useRef<HTMLDivElement>(null);
  const inView = useInView(root, { once: true, margin: "-100px" });
  const values = useRef<Array<HTMLSpanElement | null>>([]);
  const balance = useRef<HTMLSpanElement>(null);

  useEffect(() => {
    if (!inView) return;
    const controls = rows.map((row, index) => animate(0, row.value, {
      duration: 1.1,
      delay: index * 0.28,
      ease: "easeOut",
      onUpdate: (latest) => {
        const element = values.current[index];
        if (element) element.textContent = `${row.sign} ${formatINR(latest)}`;
      },
    }));
    const balanceControl = animate(0, 1, {
      duration: 1.5,
      delay: 0.85,
      ease: "easeOut",
      onUpdate: (latest) => {
        if (!balance.current) return;
        const remaining = Math.max(0, Math.round(16200 * (1 - latest)));
        balance.current.textContent = formatINR(remaining);
      },
    });
    return () => {
      controls.forEach((control) => control.stop());
      balanceControl.stop();
    };
  }, [inView]);

  return (
    <section ref={root} className="relative overflow-hidden bg-maroon py-20 text-cream sm:py-28">
      <div className="pointer-events-none absolute inset-0 opacity-[0.07]" aria-hidden>
        <div className="font-display absolute -left-10 top-0 text-[24rem] leading-none text-marigold">10%</div>
      </div>
      <div className="relative mx-auto grid max-w-7xl gap-12 px-4 sm:px-6 lg:grid-cols-[0.9fr_1.1fr] lg:items-center">
        <div>
          <p className="eyebrow text-marigold">The privilege ledger</p>
          <h2 className="font-display mt-4 max-w-xl text-[clamp(2.4rem,5vw,4rem)] leading-[1.02] tracking-[-0.03em]">
            Every line stays. <em>Nothing is quietly edited.</em>
          </h2>
          <p className="mt-5 max-w-md text-sm leading-relaxed text-cream/70">
            A charge, a discount, a payment — each one a separate row. Your balance is always the sum of the story, never a single editable number.
          </p>
        </div>

        <div className="rounded-[2rem] border border-cream/15 bg-cream/[0.04] p-6 backdrop-blur-sm sm:p-8">
          <div className="flex items-center justify-between border-b border-cream/15 pb-5">
            <span className="eyebrow text-cream/55">Statement · demo</span>
            <span className="font-mono text-xs text-marigold">APPEND ONLY</span>
          </div>
          <div className="mt-2">
            {rows.map((row, index) => (
              <div key={row.label} className="flex items-center gap-4 border-b border-cream/10 py-5 last:border-0">
                <span className="font-mono text-xs text-marigold">0{index + 1}</span>
                <div className="flex-1">
                  <p className="font-display text-lg text-cream">{row.label}</p>
                  <p className="text-xs text-cream/50">{row.detail}</p>
                </div>
                <span ref={(element) => { values.current[index] = element; }} className={`font-mono text-sm ${row.tone}`}>
                  {row.sign} {formatINR(0)}
                </span>
              </div>
            ))}
          </div>
          <div className="mt-4 flex items-center justify-between rounded-[1.25rem] bg-marigold px-5 py-4 text-ink">
            <span className="font-display text-lg">Balance after</span>
            <span ref={balance} className="font-mono text-xl">{formatINR(16200)}</span>
          </div>
        </div>
      </div>
    </section>
  );
}
