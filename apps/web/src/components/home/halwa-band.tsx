import Image from "next/image";
import { Reveal } from "@/components/reveal";

const halwas = [
  { src: "/images/halwa-wheat.jpg", name: "Wheat Halwa", ta: "கோதுமை அல்வா", note: "Slow-cooked with ghee" },
  { src: "/images/halwa-carrot.jpg", name: "Carrot Halwa", ta: "காரட் அல்வா", note: "Milk, ghee and nuts" },
  { src: "/images/halwa-moong.jpg", name: "Moong Dal Halwa", ta: "பாசிப்பருப்பு அல்வா", note: "Roasted lentils" },
  { src: "/images/halwa-badam.jpg", name: "Badam Halwa", ta: "பாதாம் அல்வா", note: "Almond-rich and warm" },
];

export function HalwaBand() {
  return (
    <section className="relative overflow-hidden border-y border-line bg-sand py-20 sm:py-28">
      <div className="kolam pointer-events-none absolute inset-0 opacity-[0.05]" aria-hidden />
      <div className="relative mx-auto max-w-7xl px-4 sm:px-6">
        <Reveal>
          <div className="flex flex-wrap items-end justify-between gap-6">
            <div>
              <p className="eyebrow text-brand">02 · The halwa family</p>
              <h2 className="font-display mt-4 max-w-2xl text-[clamp(2.4rem,5vw,4rem)] leading-[1.02] tracking-[-0.03em]">
                Stirred slow. <em>Served warm.</em>
              </h2>
            </div>
            <p className="font-tamil max-w-sm text-sm text-muted">நெய், பால், பருப்பு — நேரம் எடுத்து சமைக்கப்பட்டது.</p>
          </div>
        </Reveal>
        <div className="mt-12 flex snap-x gap-4 overflow-x-auto pb-6">
          {halwas.map((halwa, index) => (
            <Reveal key={halwa.name} delay={index * 0.07} className="w-[78vw] shrink-0 snap-start sm:w-[44vw] lg:w-[23vw]">
              <article className="tilt-card h-full overflow-hidden rounded-[1.75rem] border border-line bg-card shadow-warm">
                <div className="relative aspect-[4/3]">
                  <Image src={halwa.src} alt={halwa.name} fill sizes="(max-width: 640px) 78vw, 23vw" className="object-cover parallax-mid" />
                </div>
                <div className="p-5">
                  <p className="font-tamil text-xs text-brand">{halwa.ta}</p>
                  <h3 className="font-display mt-1 text-2xl text-ink">{halwa.name}</h3>
                  <p className="mt-2 text-sm text-muted">{halwa.note}</p>
                </div>
              </article>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}
