"use client";
/* eslint-disable @next/next/no-html-link-for-pages */

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { BrandIcon } from "@/components/brand-icon";
import { announceLanguage, useLanguage } from "@/components/brand-language";
import { useSession } from "@/components/session-provider";

export type BrandHeaderVariant = "landing" | "site";

const NAV = [
  { href: "/", en: "Home", ta: "முகப்பு" },
  { href: "/menu", en: "Our menu", ta: "மெனு" },
  { href: "/offers", en: "Offers", ta: "சலுகைகள்" },
  { href: "/visit", en: "Visit us", ta: "முகவரி" },
  { href: "/app", en: "Get the app", ta: "செயலி" },
] as const;

const CLASSES = {
  landing: {
    header: undefined,
    head: "wrap head",
    logo: "logo",
    nav: undefined,
    utilities: "utilities",
    sign: "sign",
    signout: "signout",
    resolving: "sign-resolving",
    burger: "burger",
    mobileAuth: "mobile-auth",
    mobileLink: "mobile-auth-link",
  },
  site: {
    header: "mi-chrome",
    head: "mi-chrome-head",
    logo: "mi-chrome-logo",
    nav: "mi-chrome-nav",
    utilities: "mi-chrome-utilities",
    sign: "mi-chrome-sign",
    signout: "mi-chrome-signout",
    resolving: "mi-chrome-sign-resolving",
    burger: "mi-chrome-burger",
    mobileAuth: "mi-chrome-mobile-auth",
    mobileLink: "mi-chrome-mobile-auth-link",
  },
} as const;

function SignOutIcon() {
  return (
    <svg className="signout-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4" />
      <path d="m16 17 5-5-5-5M21 12H9" />
    </svg>
  );
}

function HeaderLink({
  landing,
  href,
  className,
  children,
  ...rest
}: React.AnchorHTMLAttributes<HTMLAnchorElement> & { landing: boolean; href: string }) {
  if (landing) {
    return (
      <a href={href} className={className} {...rest}>
        {children}
      </a>
    );
  }
  return (
    <Link href={href} className={className} {...rest}>
      {children}
    </Link>
  );
}

export function BrandHeader({ variant = "site" }: { variant?: BrandHeaderVariant }) {
  const C = CLASSES[variant];
  const landing = variant === "landing";
  const { role, name, ready, signOutUser } = useSession();
  const pathname = usePathname();
  const lang = useLanguage();
  const [open, setOpen] = useState(false);
  const [signingOut, setSigningOut] = useState(false);
  const [prevPathname, setPrevPathname] = useState(pathname);
  const headerRef = useRef<HTMLElement>(null);
  const burgerRef = useRef<HTMLButtonElement>(null);

  const isActive = (href: string) =>
    href === "/" ? pathname === "/" : pathname === href || pathname.startsWith(`${href}/`);

  // Close the panel whenever the route changes (adjusted during render, per React docs).
  if (pathname !== prevPathname) {
    setPrevPathname(pathname);
    setOpen(false);
  }

  useEffect(() => {
    if (!open) return;
    const close = () => setOpen(false);
    const onClick = (event: MouseEvent) => {
      if (!(event.target as Element | null)?.closest("[data-brand-burger]")) close();
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") {
        close();
        burgerRef.current?.focus();
      }
    };
    const onFocus = (event: FocusEvent) => {
      if (!headerRef.current?.contains(event.target as Node)) close();
    };
    document.addEventListener("click", onClick);
    document.addEventListener("keydown", onKey);
    document.addEventListener("focusin", onFocus);
    return () => {
      document.removeEventListener("click", onClick);
      document.removeEventListener("keydown", onKey);
      document.removeEventListener("focusin", onFocus);
    };
  }, [open]);

  function toggleLanguage() {
    const next = lang === "ta" ? "en" : "ta";
    announceLanguage(next);
    try {
      localStorage.setItem("mi-language", next);
    } catch {
      /* storage can be unavailable */
    }
  }

  async function signOut() {
    setSigningOut(true);
    try {
      await signOutUser();
      setOpen(false);
    } finally {
      setSigningOut(false);
    }
  }

  function bilingual(en: string, ta: string) {
    if (!landing) return en;
    return (
      <>
        <span className="lang-en" lang="en">{en}</span>
        <span className="lang-ta" lang="ta">{ta}</span>
      </>
    );
  }

  const accountHref = role === "admin" ? "/admin" : "/account";
  const accountLabel = role === "admin" ? "Admin console" : name;
  const accountAria = role === "admin" ? `Admin console — ${name}` : `Your account — ${name}`;
  const checkingLabel = landing
    ? lang === "ta" ? "உள்நுழைவு நிலை சரிபார்க்கப்படுகிறது" : "Checking sign-in status"
    : "Checking sign-in status";
  const burgerLabel = landing
    ? lang === "ta" ? "வழிசெலுத்தல்" : "Menu navigation"
    : open ? "Close menu" : "Open menu";

  return (
    <header ref={headerRef} className={C.header}>
      <div className={C.head}>
        <a className={C.logo} href="/" aria-label="Mother India Food Shop">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img width="55" height="55" alt="" src="/images/logo.png" />
          <span>
            Mother India
            <small>FOOD SHOP</small>
          </span>
        </a>

        <nav id="nav" className={[C.nav, open ? "open" : undefined].filter(Boolean).join(" ") || undefined}>
          {NAV.map((item) => (
            <HeaderLink
              landing={landing}
              key={item.href}
              href={item.href}
              aria-current={isActive(item.href) ? "page" : undefined}
            >
              {bilingual(item.en, item.ta)}
            </HeaderLink>
          ))}

          <div className={C.mobileAuth}>
            {open && ready && role === "guest" ? (
              <HeaderLink landing={landing} href="/login" className={C.mobileLink} onClick={() => setOpen(false)}>
                <BrandIcon name="user" />
                {bilingual("Sign in", "உள்நுழை")}
              </HeaderLink>
            ) : null}
            {open && ready && role !== "guest" ? (
              <>
                <HeaderLink landing={landing} href={accountHref} className={C.mobileLink} aria-label={accountAria} onClick={() => setOpen(false)}>
                  <BrandIcon name="user" />
                  <span className="account-name">{accountLabel}</span>
                  <small>{bilingual(role === "admin" ? "Admin console" : "Your account", role === "admin" ? "நிர்வாகம்" : "உங்கள் கணக்கு")}</small>
                </HeaderLink>
                <button type="button" className={C.mobileLink} onClick={() => void signOut()} disabled={signingOut}>
                  <SignOutIcon />
                  {bilingual("Sign out", "வெளியேறு")}
                </button>
              </>
            ) : null}
          </div>
        </nav>

        <div className={C.utilities}>
          {landing ? (
            <button type="button" data-lang lang={lang === "ta" ? "en" : "ta"} onClick={toggleLanguage}>
              <BrandIcon name="globe" />
              <span className="lang-en" lang="ta">தமிழ்</span>
              <span className="lang-ta" lang="en">English</span>
            </button>
          ) : null}

          {!ready ? (
            <span className={C.resolving} role="status" aria-label={checkingLabel} />
          ) : role === "guest" ? (
            <HeaderLink landing={landing} href="/login" className={C.sign} aria-label="Sign in">
              <BrandIcon name="user" />
              {landing ? bilingual("Sign in", "உள்நுழை") : <span className="sign-label">Sign in</span>}
            </HeaderLink>
          ) : (
            <>
              <HeaderLink landing={landing} href={accountHref} className={C.sign} aria-label={accountAria}>
                <BrandIcon name="user" />
                {role === "admin"
                  ? (landing ? bilingual("Admin console", "நிர்வாகம்") : <span className="sign-label">Admin console</span>)
                  : <span className="account-name">{name}</span>}
              </HeaderLink>
              <button
                type="button"
                className={C.signout}
                onClick={() => void signOut()}
                disabled={signingOut}
                aria-label="Sign out"
                title="Sign out"
              >
                <SignOutIcon />
                <span className="signout-label">Sign out</span>
              </button>
            </>
          )}

          <button
            ref={burgerRef}
            type="button"
            data-brand-burger
            className={C.burger}
            aria-label={burgerLabel}
            aria-expanded={open}
            aria-controls="nav"
            onClick={(event) => {
              event.stopPropagation();
              setOpen((value) => !value);
            }}
          >
            <BrandIcon name={open ? "close" : "menu"} />
          </button>
        </div>
      </div>
    </header>
  );
}

