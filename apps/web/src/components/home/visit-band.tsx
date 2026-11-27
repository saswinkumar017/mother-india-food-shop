import Image from "next/image";
import Link from "next/link";
import { Clock, MapPin, Phone } from "lucide-react";
import { Reveal } from "@/components/reveal";
import { seedShop } from "@/lib/seed";

export function VisitBand() {
  return (
    <section className="border-t border-line bg-cream py-20 sm:py-28">
      <div className="mx-auto max-w-7xl px-4 sm:px-6">
        <Reveal>
          <div className="grid gap-8 lg:grid-cols-[1fr_1fr] lg:items-stretch">
            <div className="relative min-h-[360px] overflow-hidden rounded-[2rem] border border-line shadow-warm">
              <Image src="/images/shop-counter.jpg" alt="The Mother India food shop counter" fill sizes="(max-width: 1024px) 100vw, 50vw" className="object-cover parallax-slow" />
              <div className="absolute inset-0 bg-gradient-to-t from-maroon/50 to-transparent" aria-hidden />
            </div>
            <div className="flex flex-col justify-center rounded-[2rem] border border-line bg-card p-8 sm:p-12">
              <p className="eyebrow text-brand">06 · Come by</p>
              <h2 className="font-display mt-4 text-[clamp(2.2rem,4vw,3.4rem)] leading-[1.05] tracking-[-0.03em]">The counter is open.</h2>
              <div className="mt-8 space-y-6">
                {[
                  { icon: Clock, label: "Hours", value: seedShop.hours },
                  { icon: MapPin, label: "Address", value: seedShop.address },
                  { icon: Phone, label: "Phone", value: seedShop.phone },
                ].map((item) => (
                  <div key={item.label} className="flex gap-4">
                    <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-sand text-brand"><item.icon size={18} aria-hidden /></span>
                    <div><p className="eyebrow text-muted">{item.label}</p><p className="mt-1 text-base text-ink">{item.value}</p></div>
                  </div>
                ))}
              </div>
              <div className="mt-10 flex flex-wrap gap-3">
                <a href={`tel:${seedShop.phone.replace(/[^\d+]/g, "")}`} className="button-primary">Call the shop</a>
                <Link href={seedShop.mapUrl} target="_blank" rel="noreferrer" className="button-secondary">Open map →</Link>
              </div>
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
