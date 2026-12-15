import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { Dashboard } from "@/components/admin/dashboard";

export const metadata: Metadata = { title: "Admin dashboard" };

export default function AdminPage() {
  return <AdminShell title="Dashboard" subtitle="Today's orders, money outstanding, and what needs attention."><Dashboard /></AdminShell>;
}
