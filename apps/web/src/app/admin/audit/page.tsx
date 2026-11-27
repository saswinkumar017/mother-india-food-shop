import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { AuditPanel } from "@/components/admin/audit-panel";

export const metadata: Metadata = { title: "Audit log" };

export default function AuditPage() {
  return <AdminShell title="Audit log"><AuditPanel /></AdminShell>;
}
