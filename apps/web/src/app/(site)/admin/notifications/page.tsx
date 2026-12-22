import type { Metadata } from "next";
import { AdminShell } from "@/components/admin/admin-shell";
import { NotificationsPanel } from "@/components/admin/notifications-panel";

export const metadata: Metadata = { title: "Notifications" };

export default function NotificationsPage() {
  return (
    <AdminShell
      title="Notifications"
      subtitle="Send an in-app notice with optional phone push, and see how each send reached devices."
    >
      <NotificationsPanel />
    </AdminShell>
  );
}
