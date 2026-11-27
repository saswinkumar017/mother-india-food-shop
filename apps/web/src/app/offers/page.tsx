import type { Metadata } from "next";
import { OffersPage } from "@/components/offers-page";

export const metadata: Metadata = { title: "Offers" };

export default function OffersRoute() {
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Offers · சலுகைகள்</p>
      <h1 className="font-display mt-4 text-[clamp(2.6rem,6vw,4.75rem)] leading-none tracking-[-0.03em]">A reason to <em>smile.</em></h1>
      <p className="mt-4 max-w-xl text-muted">Set by the shop, not by code. Regular customers see more during festivals.</p>
      <OffersPage />
    </div>
  );
}
