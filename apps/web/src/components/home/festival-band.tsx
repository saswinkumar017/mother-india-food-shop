import Image from "next/image";
import Link from "next/link";
import { Reveal } from "@/components/reveal";
import { ThemeSwitcher } from "@/components/home/theme-switcher";
import type { Campaign } from "@/lib/types";

const words = ["PONGAL", "தைப்பொங்கல்", "DIWALI", "FESTIVE SWEETS", "நெய்", "CELEBRATE"];

export function FestivalBand({ campaign }: { campaign: Campaign | null }) {
  const hero = campaign?.hero ?? {
    title: "Festivals taste better together",
    subtitle: "A little extra sweetness when the house is full.",
    imageUrl: "/images/hero-festive-sweets.jpg",
    ctaLabel: "See the menu",
    ctaHref: "/menu",
  };
  return (
    <section className="campaign-theme noise relative overflow-hidden" style={{ background: "var(--campaign-primary)", color: "var(--campaign-on-surface)" }}>
      <div className="pointer-events-none absolute inset-0 opacity-30">
        <Image src={hero.imageUrl} alt="" fill sizes="100vw" className="object-cover parallax-slow" />
      </div>
      <div className="pointer-events-none absolute inset-0" style={{ background: "linear-gradient(100deg, var(--campaign-primary) 15%, color-mix(in srgb, var(--campaign-primary) 70%, transparent) 60%, color-mix(in srgb, var(--campaign-accent) 45%, transparent))" }} aria-hidden />
      <div className="kolam pointer-events-none absolute inset-0 opacity-[0.12]" aria-hidden />

      <div className="relative mx-auto max-w-7xl px-4 py-20 sm:px-6 sm:py-28">
        <Reveal>
          <p className="eyebrow" style={{ color: "var(--campaign-accent)" }}>04 · Seasonal counter</p>
          <h2 className="font-display mt-4 max-w-3xl text-[clamp(2.6rem,6vw,5rem)] leading-[0.98] tracking-[-0.03em]">{hero.title}</h2>
          <p className="mt-5 max-w-lg text-base leading-relaxed opacity-80">{hero.subtitle}</p>
          <Link href={hero.ctaHref} className="button-primary mt-8 !bg-[var(--campaign-accent)] !text-ink hover:!bg-cream">{hero.ctaLabel} →</Link>
          <ThemeSwitcher />
        </Reveal>
      </div>

      <div className="relative overflow-hidden border-y border-cream/20 bg-maroon/40 py-4" aria-hidden>
        <div className="marquee-track">
          {[0, 1].map((copy) => (
            <div key={copy} className="flex shrink-0 items-center gap-8 pr-8 font-display text-lg tracking-[0.14em]">
              {words.map((word) => <span key={`${copy}-${word}`} className="flex items-center gap-8">{word}<span className="text-marigold">✦</span></span>)}
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
