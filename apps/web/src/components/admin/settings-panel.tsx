"use client";

import { useState } from "react";
import { Clock, MapPin, MessageCircle, Phone, QrCode, Store } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import type { ShopSettings } from "@/lib/types";

const UPI_PATTERN = /^[A-Za-z0-9._-]{2,}@[A-Za-z]{2,}$/;
const inputClass = "mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3";
const helperClass = "mt-1 block text-xs font-normal text-muted";

type Status = { kind: "error" | "success"; text: string };

function SettingsSection({
  id,
  icon: Icon,
  title,
  subtitle,
  children,
}: {
  id: string;
  icon: typeof Store;
  title: string;
  subtitle: string;
  children: React.ReactNode;
}) {
  return (
    <section aria-labelledby={id} className="rounded-[1.5rem] border border-line bg-card p-5 sm:p-6">
      <div className="flex items-start gap-3">
        <span className="grid size-9 shrink-0 place-items-center rounded-xl bg-brand/10 text-brand" aria-hidden>
          <Icon size={18} />
        </span>
        <div>
          <h2 id={id} className="font-display text-2xl">{title}</h2>
          <p className="mt-1 text-sm text-muted">{subtitle}</p>
        </div>
      </div>
      <div className="mt-5 grid gap-4 sm:grid-cols-2">{children}</div>
    </section>
  );
}

export function SettingsPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<ShopSettings>("/admin/settings");
  const [form, setForm] = useState<ShopSettings | null>(null);
  const [status, setStatus] = useState<Status | null>(null);
  const [busy, setBusy] = useState(false);
  const value = form ?? data;

  function update<K extends keyof ShopSettings>(key: K, next: ShopSettings[K]) {
    if (!value) return;
    setForm({ ...value, [key]: next });
  }

  async function save(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!value || busy) return;
    setStatus(null);

    const name = value.name.trim();
    const phone = value.phone.trim();
    const whatsappNumber = value.whatsappNumber.trim();
    const address = value.address.trim();
    const hours = value.hours.trim();
    const upiId = value.upiId.trim();

    if (!name || !phone || !whatsappNumber || !address || !hours) {
      setStatus({
        kind: "error",
        text: "Shop name, phone number, WhatsApp number, address and opening hours are required.",
      });
      return;
    }
    if (upiId && !UPI_PATTERN.test(upiId)) {
      setStatus({ kind: "error", text: "Enter a UPI ID like name@bank (one @)." });
      return;
    }

    // Only the six customer-facing fields are edited here. Spreading the
    // loaded settings keeps the map link, app link and default theme intact.
    const payload: ShopSettings = { ...value, name, phone, whatsappNumber, address, hours, upiId };
    setBusy(true);
    try {
      const response = await api("/admin/settings/shop", {
        method: "PATCH",
        body: JSON.stringify(payload),
      });
      if (!response.ok) {
        setStatus({ kind: "error", text: "Could not save settings." });
        return;
      }
      setForm(payload);
      setStatus({ kind: "success", text: "Settings saved." });
      reload();
    } catch {
      setStatus({ kind: "error", text: "Network problem while saving. Check your connection and try again." });
    } finally {
      setBusy(false);
    }
  }

  if (state === "loading") return <div className="h-48 max-w-3xl animate-pulse rounded-2xl bg-sand" />;
  if (!value) return <p className="text-muted">Settings unavailable.</p>;

  return (
    <form onSubmit={save} noValidate className="max-w-3xl space-y-5">
      <SettingsSection
        id="shop-details-heading"
        icon={Store}
        title="Shop details"
        subtitle="Shop identity and contact details."
      >
        <div className="text-sm font-medium">
          <label htmlFor="settings-name" className="flex items-center gap-1.5">
            <Store size={14} aria-hidden className="text-muted" />
            Shop name
          </label>
          <input
            id="settings-name"
            type="text"
            value={value.name}
            onChange={(event) => update("name", event.target.value)}
            aria-describedby="settings-name-help"
            className={inputClass}
          />
          <span id="settings-name-help" className={helperClass}>Used as the UPI payee name for preorder payments.</span>
        </div>

        <div className="text-sm font-medium">
          <label htmlFor="settings-phone" className="flex items-center gap-1.5">
            <Phone size={14} aria-hidden className="text-muted" />
            Phone number
          </label>
          <input
            id="settings-phone"
            type="tel"
            value={value.phone}
            onChange={(event) => update("phone", event.target.value)}
            aria-describedby="settings-phone-help"
            className={inputClass}
          />
          <span id="settings-phone-help" className={helperClass}>Shown on the Visit page with a tap-to-call button.</span>
        </div>

        <div className="text-sm font-medium sm:col-span-2">
          <label htmlFor="settings-whatsapp" className="flex items-center gap-1.5">
            <MessageCircle size={14} aria-hidden className="text-muted" />
            WhatsApp number
          </label>
          <input
            id="settings-whatsapp"
            type="tel"
            value={value.whatsappNumber}
            onChange={(event) => update("whatsappNumber", event.target.value)}
            aria-describedby="settings-whatsapp-help"
            className={inputClass}
          />
          <span id="settings-whatsapp-help" className={helperClass}>Customers message this number to order on WhatsApp.</span>
        </div>
      </SettingsSection>

      <SettingsSection
        id="visit-payment-heading"
        icon={MapPin}
        title="Visit & payment"
        subtitle="Address, hours and UPI shown to customers."
      >
        <div className="text-sm font-medium sm:col-span-2">
          <label htmlFor="settings-address" className="flex items-center gap-1.5">
            <MapPin size={14} aria-hidden className="text-muted" />
            Address
          </label>
          <textarea
            id="settings-address"
            rows={2}
            value={value.address}
            onChange={(event) => update("address", event.target.value)}
            aria-describedby="settings-address-help"
            className="mt-2 w-full rounded-xl border border-line bg-cream px-3 py-2.5"
          />
          <span id="settings-address-help" className={helperClass}>Shown on the Visit page and site footer.</span>
        </div>

        <div className="text-sm font-medium">
          <label htmlFor="settings-hours" className="flex items-center gap-1.5">
            <Clock size={14} aria-hidden className="text-muted" />
            Opening hours
          </label>
          <input
            id="settings-hours"
            type="text"
            value={value.hours}
            onChange={(event) => update("hours", event.target.value)}
            aria-describedby="settings-hours-help"
            className={inputClass}
          />
          <span id="settings-hours-help" className={helperClass}>Shown on the home screen and Visit page.</span>
        </div>

        <div className="text-sm font-medium">
          <label htmlFor="settings-upi" className="flex items-center gap-1.5">
            <QrCode size={14} aria-hidden className="text-muted" />
            UPI ID (optional)
          </label>
          <input
            id="settings-upi"
            type="text"
            inputMode="email"
            value={value.upiId}
            onChange={(event) => update("upiId", event.target.value)}
            aria-describedby="settings-upi-help"
            className={inputClass}
          />
          <span id="settings-upi-help" className={helperClass}>Used for preorder UPI payments in the app. Leave blank to hide the UPI option.</span>
        </div>
      </SettingsSection>

      {status?.kind === "error" && (
        <p role="alert" className="rounded-xl border border-brand/30 bg-card px-4 py-3 text-sm text-brand">{status.text}</p>
      )}
      {status?.kind === "success" && (
        <p role="status" className="rounded-xl border border-leaf/30 bg-card px-4 py-3 text-sm text-leaf">{status.text}</p>
      )}

      <div className="flex flex-wrap items-center gap-4">
        <button type="submit" disabled={busy} className="button-primary disabled:opacity-60">
          {busy ? "Saving…" : "Save settings"}
        </button>
        <p className="text-xs text-muted">Changes go live for customers as soon as you save.</p>
      </div>
    </form>
  );
}
