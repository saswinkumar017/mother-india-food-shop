"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { BarChart3, BadgePercent, ClipboardList, History, Package, Receipt, Settings, Users } from "lucide-react";
import { useSession } from "@/components/session-provider";

const items = [
  { href: "/admin", label: "Dashboard", icon: BarChart3 },
  { href: "/admin/orders", label: "Orders", icon: ClipboardList },
  { href: "/admin/settlements", label: "Settle", icon: Receipt },
  { href: "/admin/customers", label: "Customers", icon: Users },
  { href: "/admin/products", label: "Products", icon: Package },
  { href: "/admin/offers", label: "Offers", icon: BadgePercent },
  { href: "/admin/campaigns", label: "Campaigns", icon: SparklesIcon },
  { href: "/admin/audit", label: "Audit", icon: History },
  { href: "/admin/settings", label: "Settings", icon: Settings },
];

function SparklesIcon(props: React.ComponentProps<typeof BarChart3>) {
  return <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden {...props}><path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8L12 3Z" /><path d="M19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8L19 16Z" /></svg>;
}

export function AdminShell({ title, subtitle, children }: { title: string; subtitle?: string; children: React.ReactNode }) {
  const pathname = usePathname();
  const { role } = useSession();

  if (role !== "admin") {
    return (
      <div className="mx-auto max-w-lg px-4 py-20 text-center">
        <h1 className="font-display text-4xl">Admin access only</h1>
        <p className="mt-3 text-muted">Switch to the admin demo role or sign in with an admin account.</p>
        <Link href="/login" className="button-primary mt-6">Sign in as admin</Link>
      </div>
    );
  }

  return (
    <div className="mx-auto max-w-7xl px-4 py-10 sm:px-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div><p className="eyebrow text-brand">Admin · counter tools</p><h1 className="mi-admin-title font-display mt-3 text-[clamp(2.2rem,5vw,3.6rem)] leading-none tracking-[-0.03em] text-ink">{title}</h1>{subtitle && <p className="mi-admin-title mt-3 text-sm text-muted">{subtitle}</p>}</div>
      </div>
      <div className="mt-8 grid gap-6 lg:grid-cols-[220px_1fr]">
        <nav aria-label="Admin sections" className="mi-admin-nav hidden lg:block">
          <div className="sticky top-24 space-y-1 rounded-[1.5rem] border border-line bg-card p-3">
            {items.map((item) => {
              const active = pathname === item.href;
              return <Link key={item.href} href={item.href} aria-current={active ? "page" : undefined} className={`flex min-h-11 items-center gap-3 rounded-xl px-3 text-sm ${active ? "bg-maroon text-cream" : "text-muted hover:bg-sand hover:text-ink"}`}><item.icon size={17} aria-hidden />{item.label}</Link>;
            })}
          </div>
        </nav>
        <div className="min-w-0 pb-24 lg:pb-0">{children}</div>
      </div>
      <nav aria-label="Admin sections" className="fixed inset-x-0 bottom-0 z-40 border-t border-line bg-card/95 px-2 py-2 backdrop-blur-xl lg:hidden">
        <div className="flex justify-between">
          {items.slice(0, 5).map((item) => {
            const active = pathname === item.href;
            return <Link key={item.href} href={item.href} className={`flex min-w-14 flex-col items-center gap-1 rounded-xl px-1 py-2 text-[10px] ${active ? "bg-maroon text-cream" : "text-muted"}`}><item.icon size={18} aria-hidden />{item.label}</Link>;
          })}
        </div>
      </nav>
    </div>
  );
}
