"use client";

import { useMemo, useRef, useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import type { AdminNotification, Customer, NotificationKind, NotificationLinkScreen } from "@/lib/types";

interface NotificationsData { notifications: AdminNotification[] }
interface CustomersData { customers: Customer[] }

const KIND_LABELS: Record<NotificationKind, string> = {
  announcement: "Announcement",
  offer: "Offer",
  festival: "Festival",
};

const SCREEN_LABELS: Record<NotificationLinkScreen, string> = {
  notifications: "Notifications list",
  offers: "Offers board",
  orders: "My orders",
  order: "One order",
  offer: "One offer",
};

const SCREENS: NotificationLinkScreen[] = ["notifications", "offers", "orders", "order", "offer"];

function formatWhen(value: string): string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return date.toLocaleString("en-IN", { dateStyle: "medium", timeStyle: "short" });
}

export function NotificationsPanel() {
  const { api } = useSession();
  const sent = useAdminData<NotificationsData>("/admin/notifications");
  const customers = useAdminData<CustomersData>("/admin/customers");

  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [kind, setKind] = useState<NotificationKind>("announcement");
  const [audience, setAudience] = useState<"all" | "customer">("all");
  const [targetUserId, setTargetUserId] = useState("");
  const [screen, setScreen] = useState<NotificationLinkScreen>("notifications");
  const [orderId, setOrderId] = useState("");
  const [offerId, setOfferId] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<string | null>(null);
  // Reuse the same idempotency key while retrying an identical send, so a
  // network drop after the server stored the notification cannot duplicate it.
  const pendingSend = useRef<{ signature: string; key: string } | null>(null);

  const customerOptions = useMemo(
    () => (customers.data?.customers ?? []).filter((customer) => customer.isActive || customer.uid === targetUserId),
    [customers.data, targetUserId],
  );

  async function send(event: React.FormEvent) {
    event.preventDefault();
    if (busy) return;
    setError(null);
    setResult(null);

    if (audience === "customer" && !targetUserId) {
      setError("Choose the customer who should receive this notification.");
      return;
    }
    if (screen === "order" && !orderId.trim()) {
      setError("Enter the order id to open, or pick another destination.");
      return;
    }
    if (screen === "offer" && !offerId.trim()) {
      setError("Enter the offer id to open, or pick another destination.");
      return;
    }

    const link = screen === "notifications"
      ? undefined
      : {
          screen,
          ...(screen === "order" ? { orderId: orderId.trim() } : {}),
          ...(screen === "offer" ? { offerId: offerId.trim() } : {}),
        };

    const payload = {
      title: title.trim(),
      body: body.trim(),
      kind,
      audience,
      ...(audience === "customer" ? { targetUserId } : {}),
      ...(link ? { link } : {}),
    };

    const serialized = JSON.stringify(payload);
    const pending = pendingSend.current;
    const key = pending?.signature === serialized ? pending.key : crypto.randomUUID();
    pendingSend.current = { signature: serialized, key };

    setBusy(true);
    try {
      const response = await api("/admin/notifications", {
        method: "POST",
        headers: { "Idempotency-Key": key },
        body: serialized,
      });
      const data = await response.json().catch(() => null) as
        | { notification?: AdminNotification; error?: string; message?: string }
        | null;
      if (!response.ok) {
        // A rejected payload was not stored; a 5xx may have committed, so keep
        // the key for a safe retry in that case.
        if (response.status < 500) pendingSend.current = null;
        setError(data?.message || data?.error || "Could not send the notification. Try again.");
        return;
      }
      pendingSend.current = null;
      const notification = data?.notification;
      if (notification) {
        const failed = notification.failedCount > 0 ? `, ${notification.failedCount} failed` : "";
        const skipped = notification.skippedCount > 0 ? `, ${notification.skippedCount} skipped` : "";
        setResult(
          `Sent "${notification.title}". Device results: ${notification.deliveredCount} delivered${failed}${skipped} of ${notification.deliveryTotal}.`,
        );
      } else {
        setResult("Notification sent.");
      }
      setTitle("");
      setBody("");
      setScreen("notifications");
      setOrderId("");
      setOfferId("");
      sent.reload();
    } catch {
      setError("Network problem while sending. Check the sent list before retrying.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-8">
      <form className="space-y-5 rounded-[1.5rem] border border-line bg-card p-5 sm:p-6" onSubmit={send}>
        <div>
          <h2 className="font-display text-2xl">Send a notification</h2>
          <p className="mt-2 text-sm text-muted">
            It is saved to the in-app notification list first, then pushed to active registered phones. A push failure never removes it from the app.
          </p>
        </div>

        <label className="block text-sm font-medium">
          Title
          <input
            required
            maxLength={120}
            value={title}
            onChange={(event) => setTitle(event.target.value)}
            placeholder="Festival sweets are in"
            className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
          />
          <span className="mt-1 block text-xs font-normal text-muted">{title.length}/120</span>
        </label>

        <label className="block text-sm font-medium">
          Message
          <textarea
            required
            maxLength={1000}
            rows={4}
            value={body}
            onChange={(event) => setBody(event.target.value)}
            placeholder="Fresh Mysore pak from 8 AM at the counter."
            className="mt-2 w-full rounded-xl border border-line bg-cream p-3"
          />
          <span className="mt-1 block text-xs font-normal text-muted">{body.length}/1000</span>
        </label>

        <div className="grid gap-4 sm:grid-cols-2">
          <label className="text-sm font-medium">
            Kind
            <select
              value={kind}
              onChange={(event) => setKind(event.target.value as NotificationKind)}
              className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
            >
              {(Object.keys(KIND_LABELS) as NotificationKind[]).map((value) => (
                <option key={value} value={value}>{KIND_LABELS[value]}</option>
              ))}
            </select>
          </label>

          <label className="text-sm font-medium">
            Audience
            <select
              value={audience}
              onChange={(event) => setAudience(event.target.value as "all" | "customer")}
              className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
            >
              <option value="all">All active customers</option>
              <option value="customer">One customer</option>
            </select>
          </label>
        </div>

        {audience === "customer" && (
          <label className="block text-sm font-medium">
            Customer
            <select
              required
              value={targetUserId}
              onChange={(event) => setTargetUserId(event.target.value)}
              className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
            >
              <option value="">Choose a customer</option>
              {customerOptions.map((customer) => (
                <option key={customer.uid} value={customer.uid}>
                  {customer.name} · {customer.phone}{customer.role === "admin" ? " (admin)" : ""}
                </option>
              ))}
            </select>
            {customers.state === "error" && (
              <span className="mt-1 block text-xs font-normal text-brand">Customer list could not be loaded. Refresh and try again.</span>
            )}
          </label>
        )}

        <div className="grid gap-4 sm:grid-cols-2">
          <label className="text-sm font-medium">
            Opens in the app
            <select
              value={screen}
              onChange={(event) => setScreen(event.target.value as NotificationLinkScreen)}
              className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
            >
              {SCREENS.map((value) => (
                <option key={value} value={value}>{SCREEN_LABELS[value]}</option>
              ))}
            </select>
          </label>

          {screen === "order" && (
            <label className="text-sm font-medium">
              Order id
              <input
                required
                maxLength={128}
                value={orderId}
                onChange={(event) => setOrderId(event.target.value)}
                placeholder="ord-..."
                className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
              />
            </label>
          )}

          {screen === "offer" && (
            <label className="text-sm font-medium">
              Offer id
              <input
                required
                maxLength={128}
                value={offerId}
                onChange={(event) => setOfferId(event.target.value)}
                placeholder="offer-..."
                className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3"
              />
            </label>
          )}
        </div>

        <p className="text-xs text-muted">
          Push notices only say what you type here and which app screen to open. Never include OTPs, sensitive account details or full phone numbers.
        </p>

        {error && (
          <p role="alert" className="rounded-xl border border-brand/30 bg-cream px-4 py-3 text-sm text-brand">{error}</p>
        )}
        {result && (
          <p role="status" className="rounded-xl border border-leaf/30 bg-cream px-4 py-3 text-sm text-ink">{result}</p>
        )}

        <button type="submit" disabled={busy} className="button-primary disabled:opacity-60">
          {busy ? "Sending…" : audience === "customer" ? "Send to customer" : "Send to all customers"}
        </button>
        <p className="text-xs text-muted">Sends are limited to 20 per minute. Retrying the same send does not create a duplicate.</p>
      </form>

      <section aria-labelledby="sent-notifications-heading">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <h2 id="sent-notifications-heading" className="font-display text-2xl">Sent notifications</h2>
          <button type="button" onClick={() => { sent.reload(); customers.reload(); }} className="button-secondary !min-h-10 !px-4 !text-xs">
            Refresh
          </button>
        </div>

        {sent.state === "loading" && <div className="mt-5 h-40 animate-pulse rounded-2xl bg-sand" />}
        {sent.state === "error" && (
          <p className="mt-5 rounded-2xl border border-line bg-card p-5 text-sm text-muted">Could not load sent notifications.</p>
        )}
        {sent.state === "ready" && (sent.data?.notifications.length ?? 0) === 0 && (
          <p className="mt-5 rounded-2xl border border-line bg-card p-5 text-sm text-muted">Nothing sent yet.</p>
        )}
        {sent.state === "ready" && (sent.data?.notifications.length ?? 0) > 0 && (
          <div className="mt-5 space-y-3">
            {sent.data?.notifications.map((notification) => {
              const target = notification.targetUserId
                ? customers.data?.customers.find((customer) => customer.uid === notification.targetUserId)
                : null;
              return (
                <article key={notification.id} className="rounded-[1.25rem] border border-line bg-card p-5">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <h3 className="font-display text-lg break-words">{notification.title}</h3>
                        <span className="rounded-full bg-sand px-3 py-1 text-xs text-ink">{KIND_LABELS[notification.kind]}</span>
                      </div>
                      <p className="mt-2 whitespace-pre-line break-words text-sm text-muted">{notification.body}</p>
                    </div>
                    <p className="shrink-0 text-xs text-muted">{formatWhen(notification.createdAt)}</p>
                  </div>

                  <dl className="mt-4 flex flex-wrap gap-x-6 gap-y-2 border-t border-line pt-4 text-xs">
                    <div>
                      <dt className="text-muted">Audience</dt>
                      <dd className="mt-0.5 font-medium text-ink">
                        {notification.audience === "all"
                          ? "All active customers"
                          : `One customer${target ? ` · ${target.name}` : notification.targetUserId ? ` · ${notification.targetUserId}` : ""}`}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-muted">Delivered</dt>
                      <dd className="mt-0.5 font-medium text-leaf">{notification.deliveredCount}</dd>
                    </div>
                    <div>
                      <dt className="text-muted">Failed</dt>
                      <dd className={`mt-0.5 font-medium ${notification.failedCount > 0 ? "text-brand" : "text-ink"}`}>{notification.failedCount}</dd>
                    </div>
                    <div>
                      <dt className="text-muted">Skipped stale</dt>
                      <dd className="mt-0.5 font-medium text-ink">{notification.skippedCount}</dd>
                    </div>
                    <div>
                      <dt className="text-muted">Devices</dt>
                      <dd className="mt-0.5 font-medium text-ink">{notification.deliveryTotal}</dd>
                    </div>
                    {notification.link && (
                      <div>
                        <dt className="text-muted">Opens</dt>
                        <dd className="mt-0.5 font-medium text-ink">
                          {SCREEN_LABELS[notification.link.screen]}
                          {notification.link.orderId ? ` · ${notification.link.orderId}` : ""}
                          {notification.link.offerId ? ` · ${notification.link.offerId}` : ""}
                        </dd>
                      </div>
                    )}
                  </dl>
                </article>
              );
            })}
          </div>
        )}
      </section>
    </div>
  );
}
