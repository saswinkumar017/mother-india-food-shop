import type { Metadata } from "next";
import Link from "next/link";
import { Download, Smartphone } from "lucide-react";
import { InstallPrompt } from "@/components/install-prompt";

export const metadata: Metadata = { title: "Get the app" };

export default function AppPage() {
  return (
    <div className="mx-auto max-w-4xl px-4 py-16 sm:px-6">
      <p className="eyebrow text-brand">Install · ஆப்</p>
      <h1 className="font-display mt-4 text-[clamp(2.8rem,6vw,4.75rem)] leading-none tracking-[-0.03em]">Your card, <em>in your pocket.</em></h1>
      <div className="mt-10 grid gap-4 sm:grid-cols-2">
        <div className="rounded-[1.75rem] border border-line bg-card p-8">
          <Smartphone className="text-brand" size={24} aria-hidden />
          <h2 className="font-display mt-5 text-2xl">Install the web app</h2>
          <p className="mt-3 text-sm leading-relaxed text-muted">On Android Chrome: open the menu, tap the three dots, then “Install app”. It works offline for saved content.</p>
          <InstallPrompt />
          <Link href="/menu" className="button-primary mt-6">Open the menu</Link>
        </div>
        <div className="rounded-[1.75rem] border border-line bg-sand p-8">
          <Download className="text-brand" size={24} aria-hidden />
          <h2 className="font-display mt-5 text-2xl">Android app</h2>
          <p className="mt-3 text-sm leading-relaxed text-muted">The Flutter app is built from the same API contract. The Play Store link will appear here once the first build is published.</p>
          <p className="mt-6 text-xs uppercase tracking-[0.16em] text-muted">Coming to Play Store</p>
        </div>
      </div>
    </div>
  );
}
