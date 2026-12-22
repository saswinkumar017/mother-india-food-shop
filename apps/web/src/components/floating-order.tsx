"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { MessageCircle } from "lucide-react";
import { isPlaceholderPhone, whatsappDialDigits } from "@/lib/contact";

/**
 * A quiet help link, not a second checkout. It stays off screens that already
 * have a primary action (menu cards, the account orders, admin tools) and
 * disappears while the footer is on screen so it never covers the address.
 */
export function FloatingOrder({ whatsappNumber }: { whatsappNumber: string }) {
  const pathname = usePathname();
  const [footerVisible, setFooterVisible] = useState(false);

  useEffect(() => {
    const footer = document.querySelector("footer");
    if (!footer) return;
    const observer = new IntersectionObserver(
      ([entry]) => setFooterVisible(entry.isIntersecting),
      { rootMargin: "0px 0px -15% 0px" },
    );
    observer.observe(footer);
    return () => observer.disconnect();
  }, []);

  const hidden =
    pathname.startsWith("/admin") ||
    pathname.startsWith("/login") ||
    pathname.startsWith("/preorder") ||
    pathname.startsWith("/menu") ||
    pathname.startsWith("/offers") ||
    pathname.startsWith("/visit") ||
    pathname.startsWith("/account") ||
    footerVisible;
  if (hidden) return null;

  // Never offer a chat with the seed placeholder number; the real shop
  // number is published in settings first (see lib/contact.ts).
  if (isPlaceholderPhone(whatsappNumber)) return null;

  const digits = whatsappDialDigits(whatsappNumber);
  if (digits.length < 11) return null;
  const href = `https://wa.me/${digits}?text=${encodeURIComponent("Hello Mother India Food Shop — I'd like to ask about an order.")}`;
  return (
    <Link href={href} target="_blank" rel="noreferrer" aria-label="Ask the shop about an order on WhatsApp" className="fixed bottom-5 right-5 z-40 hidden h-12 w-12 items-center justify-center gap-2 rounded-full bg-marigold text-sm font-semibold text-ink shadow-warm transition hover:-translate-y-0.5 sm:flex sm:h-auto sm:min-h-11 sm:w-auto sm:px-5 sm:py-3">
      <MessageCircle size={17} aria-hidden /><span className="hidden sm:inline">Order on WhatsApp</span>
    </Link>
  );
}
