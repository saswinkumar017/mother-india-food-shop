import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { Clock, MapPin, MessageCircle, Phone } from "lucide-react";
import { contactActions } from "@/lib/contact";
import { getShopContent } from "@/lib/public-content";

export const metadata: Metadata = { title: "Visit the shop" };

export default async function VisitPage() {
  const shop = await getShopContent();
  const mapUrl = shop.mapUrl?.startsWith("http")
    ? shop.mapUrl
    : "https://maps.google.com/?q=Mother+India+Food+Shop+Tiruchirappalli";
  // Same suppression as the landing page: never publish the seed
  // placeholder number as tappable call/WhatsApp actions.
  const { phoneIsReal, whatsappIsReal, whatsappDigits, telHref } = contactActions(
    shop.phone,
    shop.whatsappNumber,
  );

  const rows = [
    { icon: Clock, label: "Hours", value: shop.hours },
    { icon: MapPin, label: "Address", value: shop.address },
    ...(phoneIsReal
      ? [{ icon: Phone, label: "Phone", value: shop.phone }]
      : []),
  ];

  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Visit · <span lang="ta">எங்கள் கடை</span></p>
      <h1 className="font-display mt-4 text-[clamp(2.8rem,6vw,5rem)] leading-none tracking-[-0.03em]">Come to the <em>counter.</em></h1>
      <div className="mt-10 grid gap-8 lg:grid-cols-[1.1fr_0.9fr]">
        <div className="relative order-2 min-h-[280px] overflow-hidden rounded-[2rem] border border-line shadow-warm sm:min-h-[420px] lg:order-1">
          <Image src="/images/shop-counter.jpg" alt="Mother India Food Shop counter" fill sizes="(max-width: 1024px) 100vw, 55vw" className="object-cover" priority />
        </div>
        <div className="order-1 rounded-[2rem] border border-line bg-card p-8 sm:p-10 lg:order-2">
          {rows.map((item) => (
            <div key={item.label} className="flex gap-4 border-b border-line py-5 first:pt-0 last:border-0">
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-sand text-brand"><item.icon size={18} aria-hidden /></span>
              <div>
                <p className="eyebrow text-muted">{item.label}</p>
                {item.label === "Phone" && telHref ? (
                  <a href={telHref} className="mt-1 inline-flex min-h-11 items-center text-base underline-offset-4 hover:underline">
                    {item.value}
                  </a>
                ) : (
                  <p className="mt-1 text-base">{item.value}</p>
                )}
              </div>
            </div>
          ))}
          {!phoneIsReal ? (
            <div className="flex gap-4 border-b border-line py-5">
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-sand text-brand"><Phone size={18} aria-hidden /></span>
              <div>
                <p className="eyebrow text-muted">Phone</p>
                <p className="mt-1 text-sm leading-relaxed text-muted">
                  Our phone number is being published soon — the map button below finds us fastest.
                </p>
              </div>
            </div>
          ) : null}
          <div className="mt-8 grid gap-3 sm:flex sm:flex-wrap">
            {phoneIsReal && telHref ? (
              <a href={telHref} className="button-primary justify-center">Call the shop</a>
            ) : null}
            {whatsappIsReal ? (
              <a
                href={`https://wa.me/${whatsappDigits}?text=${encodeURIComponent("Hello Mother India Food Shop — I'd like to ask about an order.")}`}
                target="_blank"
                rel="noreferrer"
                className="button-secondary justify-center"
              >
                <MessageCircle size={15} aria-hidden />WhatsApp
              </a>
            ) : null}
            <Link href={mapUrl} target="_blank" rel="noreferrer" className="button-secondary justify-center">Open map →</Link>
          </div>
        </div>
      </div>
    </div>
  );
}
