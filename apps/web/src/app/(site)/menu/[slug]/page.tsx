import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ProductDetail } from "@/components/product-detail";
import { getMenuContent } from "@/lib/public-content";

export async function generateStaticParams() {
  const { products } = await getMenuContent();
  return products.map((product) => ({ slug: product.slug }));
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params;
  const { products } = await getMenuContent();
  const product = products.find((item) => item.slug === slug);
  return { title: product?.name ?? "Product" };
}

export default async function ProductPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { products } = await getMenuContent();
  const product = products.find((item) => item.slug === slug || item.id === slug);
  if (!product) notFound();
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <ProductDetail product={product} />
    </div>
  );
}
