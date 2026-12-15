import type { Metadata } from "next";
import { OffersPage } from "@/components/offers-page";
import { getOffersContent } from "@/lib/public-content";

export const metadata: Metadata = { title: "Offers" };

export default async function OffersRoute() {
  // Server-seeded public offers (schedule-filtered, seed fallback) so the
  // board is never blank while/unless the client fetch refreshes it.
  const { offers, memberOfferCount } = await getOffersContent();
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Offers · <span lang="ta">சலுகைகள்</span></p>
      <h1 className="font-display mt-4 text-[clamp(2.6rem,6vw,4.75rem)] leading-none tracking-[-0.03em]">A reason to <em>smile.</em></h1>
      <p className="mt-4 max-w-xl text-muted">Set by the shop, not by code. Regular customers see more during festivals.</p>
      <OffersPage initialOffers={offers} initialMemberCount={memberOfferCount} />
    </div>
  );
}
