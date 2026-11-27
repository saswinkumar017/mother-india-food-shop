import Image from "next/image";
import Link from "next/link";
import { Reveal } from "@/components/reveal";
import { seedCategories, seedProducts } from "@/lib/seed";

export function CounterBento() {
  const photos = ["/images/mysore-pak.jpg", "/images/halwa-carrot.jpg", "/images/murukku.jpg", "/images/sweet-bread.jpg"];
  return (
    <section className="mx-auto max-w-7xl px-4 py-20 sm:px-6 sm:py-28">
      <Reveal>
        <div className="flex flex-wrap items-end justify-between gap-6">
          <div>
            <p className="eyebrow text-brand">01 · The counter</p>
            <h2 className="font-display mt-4 max-w-2xl text-[clamp(2.4rem,5vw,4rem)] leading-[1.02] tracking-[-0.03em]">
              Four shelves. <em>One habit.</em>
            </h2>
          </div>
          <Link href="/menu" className="button-secondary">Browse everything →</Link>
        </div>
      </Reveal>

      <div className="mt-12 grid auto-rows-[220px] grid-cols-2 gap-3 sm:auto-rows-[260px] lg:grid-cols-4">
        {seedCategories.map((category, index) => {
          const count = seedProducts.filter((product) => product.categoryId === category.id).length;
          const feature = index === 0;
          return (
            <Reveal key={category.id} delay={index * 0.08} className={feature ? "col-span-2 row-span-2" : index === 3 ? "col-span-2 sm:col-span-1" : ""}>
              <Link href={`/menu?category=${category.slug}`} className="tilt-card relative block h-full overflow-hidden rounded-[1.75rem] border border-line bg-card shadow-warm">
                <Image src={photos[index]} alt="" fill sizes="(max-width: 640px) 50vw, 25vw" className="object-cover" />
                <div className="absolute inset-0 bg-gradient-to-t from-maroon via-maroon/25 to-transparent" aria-hidden />
                <div className="absolute inset-x-0 bottom-0 p-5 text-cream">
                  <p className="font-tamil text-xs text-marigold">{category.nameTa}</p>
                  <h3 className={`font-display mt-1 leading-none ${feature ? "text-4xl sm:text-5xl" : "text-2xl"}`}>{category.name}</h3>
                  <p className="mt-2 text-xs text-cream/70">{count} items on the shelf</p>
                </div>
              </Link>
            </Reveal>
          );
        })}
      </div>
    </section>
  );
}
