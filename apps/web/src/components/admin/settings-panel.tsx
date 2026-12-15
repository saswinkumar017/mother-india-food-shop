"use client";

import { useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import type { ShopSettings } from "@/lib/types";

export function SettingsPanel() {
  const { api } = useSession();
  const { data, state } = useAdminData<ShopSettings>("/admin/settings");
  const [form, setForm] = useState<ShopSettings | null>(null);
  const [message, setMessage] = useState("");
  const value = form ?? data;

  async function save() {
    if (!value) return;
    setMessage("");
    const response = await api("/admin/settings/shop", { method: "PATCH", body: JSON.stringify(value) });
    setMessage(response.ok ? "Settings saved." : "Could not save settings.");
    if (response.ok) setForm(null);
  }

  if (state === "loading") return <div className="h-48 animate-pulse rounded-2xl bg-sand" />;
  if (!value) return <p className="text-muted">Settings unavailable.</p>;

  return (
    <div className="max-w-2xl space-y-4 rounded-[1.5rem] border border-line bg-card p-6">
      <h2 className="font-display text-2xl">Shop settings</h2>
      {([
        ["name", "Shop name", "text"],
        ["phone", "Phone number", "text"],
        ["address", "Address", "text"],
        ["hours", "Opening hours", "text"],
        ["whatsappNumber", "WhatsApp number", "text"],
        ["mapUrl", "Map URL", "url"],
        ["appDownloadUrl", "App download URL", "url"],
      ] as const).map(([key, label, type]) => (
        <label key={key} className="block text-sm font-medium">{label}<input type={type} value={value[key]} onChange={(e) => setForm({ ...value, [key]: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
      ))}
      <div className="grid gap-4 sm:grid-cols-2">
        <label className="text-sm font-medium">Discount (bps)<input type="number" value={value.discountRateBps} onChange={(e) => setForm({ ...value, discountRateBps: Number(e.target.value) })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
        <label className="text-sm font-medium">Credit cap (₹)<input type="number" value={value.creditLimitPaise / 100} onChange={(e) => setForm({ ...value, creditLimitPaise: Number(e.target.value) * 100 })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
      </div>
      <button type="button" onClick={save} className="button-primary">Save settings</button>
      {message && <p role="status" className="text-sm text-leaf">{message}</p>}
    </div>
  );
}
