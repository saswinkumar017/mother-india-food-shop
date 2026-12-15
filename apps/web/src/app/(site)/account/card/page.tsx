import type { Metadata } from "next";
import { AccountView } from "@/components/account-view";

export const metadata: Metadata = { title: "Privilege card" };

export default function CardPage() {
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Privilege card</p>
      <h1 className="font-display mt-4 text-[clamp(2.6rem,6vw,4.5rem)] leading-none tracking-[-0.03em]">Your <em>card.</em></h1>
      <div className="mt-10"><AccountView focus="card" /></div>
    </div>
  );
}

