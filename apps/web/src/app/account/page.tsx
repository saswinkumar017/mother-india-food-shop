import type { Metadata } from "next";
import { AccountView } from "@/components/account-view";

export const metadata: Metadata = { title: "My account" };

export default function AccountPage() {
  return (
    <div className="mx-auto max-w-5xl px-4 py-12 sm:px-6 sm:py-16">
      <p className="mi-account-title eyebrow text-brand">Your account</p>
      <h1 className="mi-account-title font-display mt-4 text-[clamp(2.6rem,6vw,4.5rem)] leading-none tracking-[-0.03em]">Hello again.</h1>
      <div className="mt-10"><AccountView /></div>
    </div>
  );
}
