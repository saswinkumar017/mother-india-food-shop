import Image from "next/image";
import Link from "next/link";
import { ArrowUpRight, Clock, MapPin } from "lucide-react";

type VisitCounterProps = {
  address: string;
  hours: string;
  mapUrl: string;
};

export function VisitCounter({ address, hours, mapUrl }: VisitCounterProps) {
  return (
    <section className="relative overflow-hidden bg-pine text-cream" aria-labelledby="visit-heading">
      <div className="mx-auto max-w-[1440px] px-5 py-14 sm:px-8 lg:px-10 lg:py-20">
        <div className="grid gap-10 lg:grid-cols-[1.05fr_0.95fr] lg:items-center lg:gap-16">
          <div>
            <p className="eyebrow text-marigold">Visit the counter</p>
            <h2
              id="visit-heading"
              className="font-display mt-3 max-w-[12ch] text-[clamp(2.4rem,5vw,4.6rem)] font-black leading-[0.94] tracking-[-0.025em]"
            >
              Come to the counter.
            </h2>

            <address className="mt-6 max-w-xl not-italic">
              <span className="font-display block text-[clamp(1.25rem,2.1vw,1.8rem)] font-semibold leading-snug text-cream/90">
                {address}
              </span>
            </address>

            <dl className="mt-6 flex flex-col gap-3 border-t border-cream/20 pt-5 sm:flex-row sm:gap-10">
              <div>
                <dt className="font-mono text-[10px] uppercase tracking-[0.2em] text-cream/45">
                  <Clock size={12} aria-hidden className="mr-1.5 inline-block" />
                  Counter hours
                </dt>
                <dd className="mt-1 font-mono text-[13px] text-cream/85">{hours}</dd>
              </div>
              <div>
                <dt className="font-mono text-[10px] uppercase tracking-[0.2em] text-cream/45">Ordering</dt>
                <dd className="mt-1 text-[13px] text-cream/85">Walk in, or preorder for pickup.</dd>
              </div>
            </dl>

            <div className="mt-7 flex flex-wrap items-center gap-x-6 gap-y-3">
              <a
                href={mapUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="group inline-flex min-h-12 items-center gap-2 rounded-full bg-cream px-5 py-3 text-[13px] font-bold text-pine transition-colors hover:bg-marigold"
              >
                <MapPin size={15} aria-hidden />
                Get directions
                <ArrowUpRight size={15} aria-hidden className="transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
              </a>
              <Link
                href="/visit"
                className="group inline-flex min-h-11 items-center gap-2 font-mono text-[11px] uppercase tracking-[0.16em] text-cream/70 transition-colors hover:text-marigold"
              >
                The visit page
                <span aria-hidden className="h-px w-7 bg-cream/40 transition-all duration-300 group-hover:w-10 group-hover:bg-marigold" />
              </Link>
            </div>
          </div>

          <div className="relative">
            <span aria-hidden className="absolute -bottom-3 -right-3 hidden h-full w-full border-2 border-marigold/60 sm:block" />
            <div className="relative aspect-[4/3] overflow-hidden bg-pine-dark lg:aspect-[5/4]">
              <Image
                src="/images/rate-trays.jpg"
                alt="Trays of halwa, mysore pak, jangiri, laddu and murukku on the counter"
                fill
                sizes="(min-width: 1024px) 44vw, 100vw"
                className="object-cover"
              />
              <span aria-hidden className="absolute inset-0 bg-gradient-to-t from-pine/85 via-transparent to-transparent" />
              <p className="absolute bottom-4 left-4 right-4 font-mono text-[9.5px] uppercase leading-relaxed tracking-[0.18em] text-cream/80 sm:bottom-5 sm:left-5">
                The counter, from above <span className="mx-1 text-marigold">/</span> today&rsquo;s trays
              </p>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
