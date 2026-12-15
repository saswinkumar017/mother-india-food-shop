import Link from "next/link";
import { ArrowUpRight, Smartphone } from "lucide-react";

export function AppStrip() {
  return (
    <section className="border-y-2 border-pine bg-marigold text-ink" aria-labelledby="app-heading">
      <div className="mx-auto flex max-w-[1440px] flex-wrap items-center gap-x-6 gap-y-3 px-5 py-6 sm:px-8 lg:px-10">
        <Smartphone size={22} aria-hidden className="shrink-0 text-pine" />
        <div className="min-w-0 flex-1">
          <p className="eyebrow text-pine/70">The card, in your pocket</p>
          <h2 id="app-heading" className="font-display mt-0.5 text-[1.25rem] font-bold leading-tight text-pine sm:text-[1.45rem]">
            Preorder, check your balance and settle your tab from your phone.
          </h2>
        </div>
        <Link
          href="/app"
          className="group inline-flex min-h-11 shrink-0 items-center gap-2 rounded-full bg-pine px-5 py-2.5 text-[12.5px] font-bold text-cream transition-colors hover:bg-brand"
        >
          Get the web app
          <ArrowUpRight size={15} aria-hidden className="transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5" />
        </Link>
      </div>
    </section>
  );
}
