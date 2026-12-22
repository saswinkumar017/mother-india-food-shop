import type { Metadata } from "next";
import Link from "next/link";
import { Download, Smartphone } from "lucide-react";
import { InstallPrompt } from "@/components/install-prompt";

export const metadata: Metadata = { title: "Get the app" };

const RELEASES_URL = "https://github.com/saswinkumar017/mother-india-food-shop/releases/latest";
const APK_URL = `${RELEASES_URL}/download/app-release.apk`;

export default function AppPage() {
  return (
    <div className="mx-auto max-w-7xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="eyebrow text-brand">Install · ஆப்</p>
      <h1 className="font-display mt-4 text-[clamp(2.8rem,6vw,4.75rem)] leading-none tracking-[-0.03em]">The counter, <em>in your pocket.</em></h1>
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
          <p className="mt-3 text-sm leading-relaxed text-muted">The signed Flutter build talks to the same shop API. Download the APK, open it on your phone, and allow installs from your browser when Android asks.</p>
          <div className="mt-6 flex flex-wrap items-center gap-4">
            <a href={APK_URL} className="button-primary" rel="noreferrer">Download APK</a>
            <a
              href={RELEASES_URL}
              className="inline-flex min-h-11 items-center text-sm font-semibold underline decoration-line underline-offset-4"
              target="_blank"
              rel="noreferrer"
            >
              Release notes
            </a>
          </div>
          <p className="mt-4 text-xs uppercase tracking-[0.16em] text-muted">Version 0.1.0 · Direct install</p>
        </div>
      </div>
    </div>
  );
}
