import Link from "next/link";
import { Check, Percent, RotateCcw, Wallet } from "lucide-react";
import { Reveal } from "@/components/reveal";

const steps = [
  { icon: Check, title: "Approved in person", body: "The shop owner adds you as a regular at the counter." },
  { icon: Wallet, title: "Preorder & collect", body: "Order in the app. Each completed order is added to your tab." },
  { icon: Percent, title: "Settle when you like", body: "Pay monthly or whenever suits you. Get 10% off the full balance." },
  { icon: RotateCcw, title: "Start fresh", body: "Your statement shows every charge, discount and payment." },
];

export function PrivilegeBand() {
  return (
    <section className="noise relative overflow-hidden bg-maroon py-20 text-cream sm:py-28">
      <div className="kolam pointer-events-none absolute inset-0 opacity-[0.06]" aria-hidden />
      <div className="relative mx-auto max-w-7xl px-4 sm:px-6">
        <Reveal>
          <div className="grid gap-12 lg:grid-cols-[0.9fr_1.1fr] lg:items-center">
            <div>
              <p className="eyebrow text-marigold">03 · The privilege card</p>
              <h2 className="font-display mt-4 text-[clamp(2.4rem,5vw,4rem)] leading-[1.02] tracking-[-0.03em]">
                The old card, <em>made honest.</em>
              </h2>
              <p className="mt-5 max-w-md text-base leading-relaxed text-cream/75">
                No paper, no guessing. Your balance is calculated from an unchangeable ledger — and you can see every line of it.
              </p>
              <Link href="/account/card" className="button-primary mt-8 !bg-marigold !text-ink hover:!bg-cream">Open my card →</Link>
            </div>

            <div className="relative mx-auto w-full max-w-md">
              <div className="float-slow relative overflow-hidden rounded-[2rem] border border-cream/20 bg-gradient-to-br from-brand to-maroon p-7 shadow-[0_40px_90px_-40px_rgba(0,0,0,0.8)]">
                <div className="flex items-start justify-between">
                  <span className="font-display text-lg text-cream">Mother India</span>
                  <span className="rounded-full border border-marigold/60 px-3 py-1 text-[10px] uppercase tracking-[0.2em] text-marigold">Regular</span>
                </div>
                <div className="mt-10">
                  <p className="text-xs uppercase tracking-[0.18em] text-cream/60">Outstanding balance</p>
                  <p className="font-display mt-1 text-5xl text-cream">₹0.00</p>
                </div>
                <div className="mt-8 grid grid-cols-2 gap-4 border-t border-cream/20 pt-5 text-sm">
                  <div><p className="text-cream/55">Settlement discount</p><p className="mt-1 font-mono text-marigold">10%</p></div>
                  <div><p className="text-cream/55">Oldest unpaid</p><p className="mt-1 font-mono text-cream">—</p></div>
                </div>
                <p className="font-tamil mt-7 text-sm text-cream/60">நம்பிக்கை, ஒவ்வொரு வரியிலும்.</p>
              </div>
              <div className="absolute -bottom-5 -left-6 rotate-[-6deg] rounded-full bg-marigold px-5 py-3 font-display text-sm text-ink shadow-warm">Ledger, not a guess</div>
            </div>
          </div>
        </Reveal>

        <div className="mt-20 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {steps.map((step, index) => (
            <Reveal key={step.title} delay={index * 0.07}>
              <div className="h-full rounded-[1.5rem] border border-cream/15 bg-cream/[0.04] p-6">
                <step.icon size={22} className="text-marigold" aria-hidden />
                <p className="font-mono mt-5 text-xs text-marigold">0{index + 1}</p>
                <h3 className="font-display mt-2 text-xl text-cream">{step.title}</h3>
                <p className="mt-3 text-sm leading-relaxed text-cream/65">{step.body}</p>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}
