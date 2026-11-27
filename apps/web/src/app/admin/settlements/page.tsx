import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { SettlementsPanel } from "@/components/admin/settlements-panel";

export const metadata: Metadata = { title: "Settlements" };

export default function SettlementsPage() {
  return <AdminShell title="Settlements"><SettlementsPanel /></AdminShell>;
}
