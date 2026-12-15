import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { CustomersPanel } from "@/components/admin/customers-panel";

export const metadata: Metadata = { title: "Customers" };

export default function CustomersPage() {
  return <AdminShell title="Customers"><CustomersPanel /></AdminShell>;
}
