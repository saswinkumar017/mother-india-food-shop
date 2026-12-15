import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { CampaignsPanel } from "@/components/admin/campaigns-panel";

export const metadata: Metadata = { title: "Campaigns" };

export default function CampaignsPage() {
  return <AdminShell title="Campaigns"><CampaignsPanel /></AdminShell>;
}
