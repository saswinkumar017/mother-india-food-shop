import type { Metadata } from "next";
import { PreorderFlow } from "@/components/preorder-flow";

export const metadata: Metadata = { title: "Preorder" };

export default function PreorderPage() {
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Cart → slot → note → confirm</p>
      <h1 className="font-display mt-4 text-[clamp(2.6rem,6vw,4.5rem)] leading-none tracking-[-0.03em]">Your <em>preorder.</em></h1>
      <div className="mt-10"><PreorderFlow /></div>
    </div>
  );
}
