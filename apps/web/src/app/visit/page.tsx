import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { Clock, MapPin, Phone } from "lucide-react";
import { seedShop } from "@/lib/seed";

export const metadata: Metadata = { title: "Visit the shop" };

export default function VisitPage() {
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Visit · எங்கள் கடை</p>
      <h1 className="font-display mt-4 text-[clamp(2.8rem,6vw,5rem)] leading-none tracking-[-0.03em]">Come to the <em>counter.</em></h1>
      <div className="mt-10 grid gap-8 lg:grid-cols-[1.1fr_0.9fr]">
        <div className="relative min-h-[420px] overflow-hidden rounded-[2rem] border border-line shadow-warm">
          <Image src="/images/shop-counter.jpg" alt="Mother India Food Shop counter" fill sizes="(max-width: 1024px) 100vw, 55vw" className="object-cover" priority />
        </div>
        <div className="rounded-[2rem] border border-line bg-card p-8 sm:p-10">
          {[
            { icon: Clock, label: "Hours", value: seedShop.hours },
            { icon: MapPin, label: "Address", value: seedShop.address },
            { icon: Phone, label: "Phone", value: seedShop.phone },
          ].map((item) => (
            <div key={item.label} className="flex gap-4 border-b border-line py-5 first:pt-0 last:border-0">
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-sand text-brand"><item.icon size={18} aria-hidden /></span>
              <div><p className="eyebrow text-muted">{item.label}</p><p className="mt-1 text-base">{item.value}</p></div>
            </div>
          ))}
          <div className="mt-8 flex flex-wrap gap-3">
            <a href={`tel:${seedShop.phone.replace(/[^\d+]/g, "")}`} className="button-primary">Call the shop</a>
            <Link href={seedShop.mapUrl} target="_blank" rel="noreferrer" className="button-secondary">Open map →</Link>
          </div>
        </div>
      </div>
    </div>
  );
}
