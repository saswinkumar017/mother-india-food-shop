"use client";

import Link from "next/link";
import { useState } from "react";
import { ArrowUpRight, Menu as MenuIcon, X } from "lucide-react";
import { useSession, type DemoRole } from "@/components/session-provider";

const links = [
  { href: "/", label: "Home" },
  { href: "/menu", label: "Menu" },
  { href: "/offers", label: "Offers" },
  { href: "/visit", label: "Visit" },
  { href: "/app", label: "Get the app" },
];

export function SiteHeader() {
  const { role, name, isFirebase, setRole, signOutUser } = useSession();
  const [open, setOpen] = useState(false);

  return (
    <header className="sticky top-0 z-50 border-b border-line/70 bg-cream/85 backdrop-blur-xl">
      <div className="mx-auto flex h-[72px] max-w-7xl items-center gap-4 px-4 sm:px-6">
        <Link href="/" className="group flex shrink-0 items-center gap-2.5" aria-label="Mother India Food Shop home">
          <span className="flex h-10 w-10 items-center justify-center rounded-full bg-maroon font-display text-lg text-marigold">M</span>
          <span className="hidden sm:block">
            <span className="font-display block text-[15px] leading-none tracking-tight text-ink">Mother India</span>
            <span className="eyebrow mt-1 block text-[9px] text-muted">Food Shop · est. 1998</span>
          </span>
        </Link>

        <nav aria-label="Main" className="ml-auto hidden items-center gap-1 lg:flex">
          {links.map((link) => (
            <Link key={link.href} href={link.href} className="rounded-full px-3.5 py-2 text-sm text-muted transition hover:bg-sand hover:text-ink">
              {link.label}
            </Link>
          ))}
        </nav>

        <div className="ml-auto flex items-center gap-2 lg:ml-0">
          {role === "guest" ? (
            <Link href="/login" className="button-primary !min-h-10 !px-4 !py-2">
              Sign in <ArrowUpRight size={15} aria-hidden />
            </Link>
          ) : (
            <div className="flex items-center gap-2">
              <Link href={role === "admin" ? "/admin" : "/account"} className="button-secondary !min-h-10 !px-3 !py-2 !text-xs">
                {name}
              </Link>
              <button type="button" onClick={() => { if (isFirebase) void signOutUser(); else setRole("guest"); }} className="text-xs text-muted underline underline-offset-4">
                Sign out
              </button>
            </div>
          )}
          <button type="button" onClick={() => setOpen((value) => !value)} aria-expanded={open} aria-label="Switch demo role" className="flex h-10 w-10 items-center justify-center rounded-full border border-line bg-card text-ink lg:hidden">
            {open ? <X size={18} /> : <MenuIcon size={18} />}
          </button>
        </div>
      </div>

      <div className="border-t border-line/60 lg:hidden">
        <div className="mx-auto flex max-w-7xl gap-2 overflow-x-auto px-4 py-2 sm:px-6">
          {links.map((link) => (
            <Link key={link.href} href={link.href} className="shrink-0 rounded-full bg-sand px-3.5 py-2 text-xs font-medium text-ink">
              {link.label}
            </Link>
          ))}
        </div>
      </div>

      {open && (
        <div className="border-t border-line bg-card px-4 py-4 lg:hidden">
          <p className="eyebrow mb-3 text-muted">Demo role</p>
          <div className="flex flex-wrap gap-2">
            {(["guest", "regular", "admin"] as DemoRole[]).map((option) => (
              <button key={option} type="button" onClick={() => { setRole(option); setOpen(false); }} className={`min-h-11 rounded-full px-4 text-sm ${role === option ? "bg-maroon text-cream" : "border border-line bg-cream text-ink"}`}>
                {option === "regular" ? "Regular customer" : option === "admin" ? "Admin" : "Guest"}
              </button>
            ))}
          </div>
        </div>
      )}
    </header>
  );
}
