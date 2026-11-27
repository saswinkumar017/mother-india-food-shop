import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { OffersPanel } from "@/components/admin/offers-panel";

export const metadata: Metadata = { title: "Offers" };

export default function OffersPage() {
  return <AdminShell title="Offers"><OffersPanel /></AdminShell>;
}
