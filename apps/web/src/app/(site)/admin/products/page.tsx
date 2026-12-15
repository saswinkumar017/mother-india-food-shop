import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { ProductsPanel } from "@/components/admin/products-panel";

export const metadata: Metadata = { title: "Products" };

export default function ProductsPage() {
  return <AdminShell title="Products"><ProductsPanel /></AdminShell>;
}
