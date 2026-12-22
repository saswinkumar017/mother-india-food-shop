"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { BarChart3, BadgePercent, Bell, ChevronLeft, ChevronRight, ClipboardList, History, Package, Settings, Sparkles, Store, Users } from "lucide-react";
import { useSession } from "@/components/session-provider";

const items = [
  { href: "/admin", label: "Dashboard", icon: BarChart3 },
  { href: "/admin/orders", label: "Orders", icon: ClipboardList },
  { href: "/admin/customers", label: "Customers", icon: Users },
  { href: "/admin/products", label: "Products", icon: Package },
  { href: "/admin/offers", label: "Offers", icon: BadgePercent },
  { href: "/admin/campaigns", label: "Campaigns", icon: Sparkles },
  { href: "/admin/notifications", label: "Notify", icon: Bell },
  { href: "/admin/audit", label: "Audit", icon: History },
  { href: "/admin/settings", label: "Settings", icon: Settings },
];

export function AdminShell({ title, subtitle, children }: { title: string; subtitle?: string; children: React.ReactNode }) {
  const pathname = usePathname();
  const { role, ready } = useSession();
  const quickNav = useRef<HTMLDivElement>(null);
  const activeQuickLink = useRef<HTMLAnchorElement>(null);
  const [edges, setEdges] = useState({ left: false, right: false });

  useEffect(() => {
    const nav = quickNav.current;
    const link = activeQuickLink.current;
    if (!nav || !link) return;
    const left = link.offsetLeft - (nav.clientWidth - link.clientWidth) / 2;
    nav.scrollTo({ left: Math.max(0, left), behavior: "smooth" });
  }, [pathname, role]);

  useEffect(() => {
    const nav = quickNav.current;
    if (!nav) return;
    const update = () => setEdges({
      left: nav.scrollLeft > 4,
      right: nav.scrollLeft + nav.clientWidth < nav.scrollWidth - 4,
    });
    update();
    nav.addEventListener("scroll", update, { passive: true });
    const observer = new ResizeObserver(update);
    observer.observe(nav);
    return () => { nav.removeEventListener("scroll", update); observer.disconnect(); };
  }, [pathname, role]);

  if (!ready) {
    return (
      <div className="mx-auto max-w-lg px-4 py-20" aria-busy="true">
        <div className="h-8 w-40 animate-pulse rounded-full bg-sand" />
        <div className="mt-4 h-40 animate-pulse rounded-[1.5rem] bg-sand" />
        <span className="sr-only">Checking admin access</span>
      </div>
    );
  }

  if (role !== "admin") {
    return (
      <div className="mx-auto max-w-lg px-4 py-20 text-center">
        <h1 className="font-display text-4xl text-ink">Admin access only</h1>
        <p className="mt-3 text-sm text-muted">Sign in with an admin account to open the counter tools.</p>
        <Link href="/login" className="button-primary mt-6">Sign in as admin</Link>
      </div>
    );
  }

  return (
    <div className="mx-auto max-w-7xl px-4 pb-24 pt-8 sm:px-6 sm:pt-10 lg:pb-12">
      <header className="border-b border-line pb-6">
        <p className="eyebrow text-brand">Admin · counter tools</p>
        <div className="mt-3 flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
          <div>
            <h1 className="font-display text-[clamp(2.2rem,5vw,3.6rem)] leading-none tracking-[-0.03em] text-ink">{title}</h1>
            {subtitle && <p className="mt-3 max-w-2xl text-sm text-muted">{subtitle}</p>}
          </div>
          <Link href="/" className="button-secondary w-fit !min-h-11 shrink-0 !px-4 text-xs"><Store size={14} aria-hidden />View shop</Link>
        </div>
      </header>

      <div className="mt-8 grid gap-6 lg:grid-cols-[224px_minmax(0,1fr)] lg:items-start">
        <nav aria-label="Admin sections" className="hidden lg:block">
          <div className="sticky top-[calc(var(--mi-head)+1rem)] space-y-1 rounded-2xl border border-line bg-card p-2.5">
            {items.map((item) => {
              const active = pathname === item.href;
              const Icon = item.icon;
              return (
                <Link key={item.href} href={item.href} aria-current={active ? "page" : undefined} className={`flex min-h-11 items-center gap-3 rounded-xl px-3 text-sm font-medium transition ${active ? "bg-maroon text-cream" : "text-muted hover:bg-sand hover:text-ink"}`}>
                  <Icon size={16} className="shrink-0" aria-hidden />{item.label}
                </Link>
              );
            })}
          </div>
        </nav>
        <div className="min-w-0">{children}</div>
      </div>

      <nav aria-label="Admin quick links" className="admin-quick-nav fixed inset-x-0 bottom-0 z-40 border-t border-line bg-card/95 px-2 py-2 backdrop-blur-xl lg:hidden">
        <div className="relative mx-auto max-w-2xl">
          <div aria-hidden className={`pointer-events-none absolute inset-y-0 left-0 z-10 w-8 bg-gradient-to-r from-card to-transparent transition-opacity duration-200 ${edges.left ? "opacity-100" : "opacity-0"}`} />
          <div aria-hidden className={`pointer-events-none absolute inset-y-0 right-0 z-10 w-8 bg-gradient-to-l from-card to-transparent transition-opacity duration-200 ${edges.right ? "opacity-100" : "opacity-0"}`} />
          {edges.left && <button type="button" aria-label="Scroll admin tabs left" onClick={() => { const nav = quickNav.current; if (nav) nav.scrollTo({ left: nav.scrollLeft - 220, behavior: "smooth" }); }} className="absolute left-0 top-1/2 z-20 flex h-11 w-11 -translate-y-1/2 items-center justify-center rounded-r-full bg-card text-ink shadow-sm"><ChevronLeft size={16} aria-hidden /></button>}
          {edges.right && <button type="button" aria-label="Scroll admin tabs right" onClick={() => { const nav = quickNav.current; if (nav) nav.scrollTo({ left: nav.scrollLeft + 220, behavior: "smooth" }); }} className="absolute right-0 top-1/2 z-20 flex h-11 w-11 -translate-y-1/2 items-center justify-center rounded-l-full bg-card text-ink shadow-sm"><ChevronRight size={16} aria-hidden /></button>}
          <div ref={quickNav} className="flex scroll-px-3 justify-start gap-1 overflow-x-auto scroll-smooth px-3">
            {items.map((item) => {
              const active = pathname === item.href;
              const Icon = item.icon;
              return <Link ref={active ? activeQuickLink : undefined} key={item.href} href={item.href} aria-current={active ? "page" : undefined} className={`flex min-w-[68px] shrink-0 flex-col items-center gap-1 whitespace-nowrap rounded-xl px-1 py-2 text-[10px] font-medium ${active ? "bg-maroon text-cream" : "text-muted"}`}><Icon size={18} aria-hidden />{item.label}</Link>;
            })}
          </div>
        </div>
      </nav>
    </div>
  );
}
