import Link from "next/link";
import { MapPin, Phone, Clock } from "lucide-react";
import { KolamDraw } from "@/components/kolam-draw";
import { seedShop } from "@/lib/seed";

export function SiteFooter() {
  return (
    <footer className="relative overflow-hidden bg-maroon text-cream">
      <KolamDraw className="pointer-events-none absolute -right-24 -top-40 h-[520px] w-[520px] text-marigold/[0.08]" />
      <div className="noise pointer-events-none absolute inset-0 opacity-40" aria-hidden />

      <div className="relative overflow-hidden border-y border-cream/15 py-4" aria-hidden>
        <div className="marquee-track">
          {[0, 1].map((copy) => (
            <div key={copy} className="flex shrink-0 items-center gap-8 pr-8 font-display text-lg tracking-[0.16em]">
              {["COME BY", "PREORDER", "SETTLE", "REPEAT"].map((word) => (
                <span key={`${copy}-${word}`} className="flex items-center gap-8">{word}<span className="text-marigold">✦</span></span>
              ))}
            </div>
          ))}
        </div>
      </div>

      <div className="relative mx-auto max-w-7xl px-4 py-16 sm:px-6 sm:py-24">
        <div className="grid gap-12 lg:grid-cols-[1.3fr_1fr_1fr]">
          <div>
            <p className="eyebrow text-marigold">Mother India Food Shop</p>
            <h2 className="font-display mt-5 max-w-md text-4xl leading-[1.02] sm:text-5xl">
              Sweetness, <em>made fresh</em> every morning.
            </h2>
            <p className="mt-5 max-w-sm text-sm leading-relaxed text-cream/70">
              A small counter with a big habit: halwa, mysore pak and murukku, made the same way every day.
            </p>
          </div>
          <div>
            <p className="eyebrow text-marigold">Explore</p>
            <ul className="mt-5 space-y-3 text-sm">
              {[
                ["/menu", "Today's menu"], ["/offers", "Offers"], ["/visit", "Visit the shop"],
                ["/account/card", "Privilege card"], ["/app", "Get the app"], ["/admin", "Admin"],
              ].map(([href, label]) => (
                <li key={href}><Link href={href} className="text-cream/75 transition hover:text-marigold">{label}</Link></li>
              ))}
            </ul>
          </div>
          <div>
            <p className="eyebrow text-marigold">The counter</p>
            <ul className="mt-5 space-y-4 text-sm text-cream/75">
              <li className="flex gap-3"><MapPin size={16} className="mt-0.5 shrink-0 text-marigold" aria-hidden />{seedShop.address}</li>
              <li className="flex gap-3"><Clock size={16} className="mt-0.5 shrink-0 text-marigold" aria-hidden />{seedShop.hours}</li>
              <li className="flex gap-3"><Phone size={16} className="mt-0.5 shrink-0 text-marigold" aria-hidden />{seedShop.phone}</li>
            </ul>
          </div>
        </div>

        <p className="font-display mt-20 select-none text-[clamp(5rem,19vw,18rem)] leading-[0.72] tracking-[-0.07em] text-cream/[0.06]" aria-hidden>
          Mother India
        </p>

        <div className="mt-8 flex flex-wrap items-center justify-between gap-4 border-t border-cream/15 pt-6 text-xs text-cream/55">
          <p>© {new Date().getFullYear()} Mother India Food Shop. All rights reserved.</p>
          <p>Made with care at the counter · FSSAI licence details to be provided</p>
        </div>
      </div>
    </footer>
  );
}
