import Link from "next/link";
import { Clock, MapPin, Phone } from "lucide-react";
import { isPlaceholderPhone } from "@/lib/contact";
import { getShopContent } from "@/lib/public-content";

const exploreLinks = [
  ["/menu", "Today's menu"],
  ["/offers", "Offers"],
  ["/visit", "Visit the shop"],
  ["/account/card", "Privilege card"],
  ["/app", "Get the app"],
] as const;

export async function SiteFooter() {
  const shop = await getShopContent();
  const phoneIsReal = !isPlaceholderPhone(shop.phone);

  return (
    <footer className="relative overflow-hidden bg-pine-dark text-cream">
      <span
        aria-hidden
        lang="ta"
        className="font-baloo pointer-events-none absolute -bottom-14 right-2 select-none text-[9rem] font-bold leading-none text-cream/[0.06] sm:text-[12rem]"
      >
        இனிப்பு
      </span>
      <div className="relative mx-auto max-w-7xl px-4 pb-10 pt-16 sm:px-6">
        <div className="grid grid-cols-1 gap-12 lg:grid-cols-[1.3fr_1fr_1fr]">
          <div>
            <p className="font-baloo text-3xl font-bold leading-tight">Mother India Food Shop</p>
            <p className="mt-4 max-w-sm text-sm leading-relaxed text-cream/75">
              <span lang="ta" className="font-baloo text-base font-semibold text-banana">
                தினமும் காலையில் புதிதாக
              </span>{" "}
              — fresh every morning. A small counter in Woraiyur with a big habit: halwa,
              mysore pak and murukku, made the same way every day.
            </p>
          </div>

          <nav aria-label="Explore">
            <h2 className="eyebrow text-marigold">Explore</h2>
            <ul className="mt-3 text-sm">
              {exploreLinks.map(([href, label]) => (
                <li key={href}>
                  <Link href={href} className="-ml-2 inline-flex min-h-11 items-center px-2 text-cream/80 transition hover:text-marigold">
                    {label}
                  </Link>
                </li>
              ))}
            </ul>
          </nav>

          <div>
            <h2 className="eyebrow text-marigold">The counter</h2>
            <ul className="mt-3 space-y-3 text-sm text-cream/80">
              <li className="flex gap-3">
                <MapPin size={16} className="mt-0.5 shrink-0 text-marigold" aria-hidden />
                {shop.address}
              </li>
              <li className="flex gap-3">
                <Clock size={16} className="mt-0.5 shrink-0 text-marigold" aria-hidden />
                {shop.hours}
              </li>
              {phoneIsReal ? (
                <li className="flex items-center gap-3">
                  <Phone size={16} className="shrink-0 text-marigold" aria-hidden />
                  <a href={`tel:${shop.phone.replace(/[^\d+]/g, "")}`} className="inline-flex min-h-11 items-center transition hover:text-marigold">
                    {shop.phone}
                  </a>
                </li>
              ) : null}
            </ul>
          </div>
        </div>

        <div className="mt-14 flex flex-wrap items-center justify-between gap-4 border-t border-cream/15 pt-6 text-xs text-cream/60">
          <p>© {new Date().getFullYear()} Mother India Food Shop. All rights reserved.</p>
          <p>Fresh sweets, savouries and bakery · Tiruchirappalli</p>
        </div>
      </div>
    </footer>
  );
}
