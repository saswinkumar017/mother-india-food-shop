"use client";

import Link from "next/link";
import { MessageCircle } from "lucide-react";
import { seedShop } from "@/lib/seed";

export function FloatingOrder() {
  const href = `https://wa.me/${seedShop.whatsappNumber.replace(/\D/g, "")}`;
  return (
    <Link href={href} target="_blank" rel="noreferrer" aria-label="Ask the shop about an order on WhatsApp" className="fixed bottom-5 right-5 z-40 flex min-h-12 items-center gap-2 rounded-full bg-marigold px-5 text-sm font-semibold text-ink shadow-warm transition hover:-translate-y-0.5">
      <MessageCircle size={17} aria-hidden /> Order on WhatsApp
    </Link>
  );
}
