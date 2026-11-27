import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { OrdersPanel } from "@/components/admin/orders-panel";

export const metadata: Metadata = { title: "Orders" };

export default function OrdersPage() {
  return <AdminShell title="Orders"><OrdersPanel /></AdminShell>;
}
