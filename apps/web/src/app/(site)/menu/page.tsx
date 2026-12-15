import type { Metadata } from "next";
import { MenuBrowser } from "@/components/menu-browser";
import { getMenuContent } from "@/lib/public-content";

export const metadata: Metadata = { title: "Today's menu" };

export default async function MenuPage({ searchParams }: { searchParams: Promise<{ category?: string }> }) {
  const [{ categories, products }, params] = await Promise.all([getMenuContent(), searchParams]);
  const requested = categories.find((category) => category.slug === params.category);
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">The menu · இன்று</p>
      <h1 className="font-display mt-4 text-[clamp(2.6rem,6vw,4.75rem)] leading-none tracking-[-0.03em]">Something for <em>every craving.</em></h1>
      <p className="mt-4 max-w-xl text-muted">Prices shown are set by the shop. Regular customers see their member prices automatically.</p>
      <MenuBrowser key={requested?.id ?? "all"} initialCategories={categories} initialProducts={products} initialCategory={requested?.id ?? "all"} />
    </div>
  );
}
