import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { SettingsPanel } from "@/components/admin/settings-panel";

export const metadata: Metadata = { title: "Settings" };

export default function SettingsPage() {
  return <AdminShell title="Settings"><SettingsPanel /></AdminShell>;
}
