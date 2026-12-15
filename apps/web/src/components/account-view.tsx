"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import Image from "next/image";
import { ArrowRight, BadgeCheck, CalendarClock, ReceiptText, Wallet } from "lucide-react";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { statement } from "@/lib/ledger";
import type { Customer, LedgerEntry, Order } from "@/lib/types";

interface MeResponse {
  session: { role: string; name: string };
  customer: Customer | null;
  balancePaise: number;
  ledger: LedgerEntry[];
  orders: Order[];
}

const statusTone: Record<string, string> = {
  placed: "bg-sand text-ink",
  confirmed: "bg-marigold/20 text-brand",
  ready: "bg-leaf/10 text-leaf",
  completed: "bg-leaf text-cream",
  cancelled: "bg-brand/10 text-brand",
  rejected: "bg-brand/10 text-brand",
};

function EmptyCard({ icon: Icon, title, body, action }: { icon: typeof Wallet; title: string; body: string; action?: React.ReactNode }) {
  return (
    <div className="rounded-[1.5rem] border border-dashed border-line bg-card/60 px-6 py-10 text-center">
      <span className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-sand text-brand"><Icon size={20} aria-hidden /></span>
      <h3 className="font-display mt-4 text-2xl text-ink">{title}</h3>
      <p className="mx-auto mt-2 max-w-sm text-sm text-muted">{body}</p>
      {action && <div className="mt-5">{action}</div>}
    </div>
  );
}

export function AccountView({ focus = "all" }: { focus?: "all" | "card" }) {
  const { api, role } = useSession();
  const router = useRouter();
  const [data, setData] = useState<MeResponse | null>(null);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  useEffect(() => {
    if (role === "guest") return;
    let live = true;
    api("/me")
      .then((response) => {
        if (!response.ok) throw new Error("me_failed");
        return response.json() as Promise<MeResponse>;
      })
      .then((value) => {
        if (live) {
          setData(value);
          setState("ready");
        }
      })
      .catch(() => {
        if (live) setState("error");
      });
    return () => { live = false; };
  }, [api, role]);

  if (role === "guest") {
    return (
      <div className="rounded-[1.75rem] border border-line bg-card p-8 text-center shadow-warm sm:p-12">
        <span className="mx-auto flex h-14 w-14 items-center justify-center rounded-full bg-sand text-brand"><Wallet size={24} aria-hidden /></span>
        <h2 className="font-display mt-5 text-3xl text-ink">Sign in to see your card</h2>
        <p className="mx-auto mt-2 max-w-sm text-sm text-muted">Your balance and statement are private to you.</p>
        <button type="button" onClick={() => router.push("/login")} className="button-primary mt-6">Sign in <ArrowRight size={16} aria-hidden /></button>
      </div>
    );
  }

  if (state === "loading") {
    return (
      <div className="space-y-4" aria-busy>
        <div className="h-64 animate-pulse rounded-[1.75rem] bg-maroon/20" />
        <div className="grid gap-4 sm:grid-cols-2">
          <div className="h-56 animate-pulse rounded-[1.5rem] bg-sand" />
          <div className="h-56 animate-pulse rounded-[1.5rem] bg-sand" />
        </div>
      </div>
    );
  }

  if (state === "error" || !data) {
    return (
      <div className="rounded-[1.75rem] border border-line bg-card p-8 text-center">
        <h2 className="font-display text-2xl text-ink">We couldn&apos;t load your account</h2>
        <p className="mt-2 text-sm text-muted">Check your connection and try again.</p>
        <button type="button" onClick={() => router.refresh()} className="button-primary mt-5">Try again</button>
      </div>
    );
  }

  const lines = statement(data.ledger).slice().reverse();
  const recentOrders = data.orders.slice(0, 6);
  const customerName = data.customer?.name ?? data.session.name;
  const cardRole = data.customer?.role === "admin" ? "Admin" : "Regular";
  const active = data.customer?.isActive ?? false;

  return (
    <div className="space-y-10">
      <section className="mi-account-card noise relative overflow-hidden p-6 text-cream sm:p-9">
        <div className="kolam pointer-events-none absolute inset-0 opacity-[0.08]" aria-hidden />
        <div className="relative grid gap-8 lg:grid-cols-[1.15fr_0.85fr] lg:items-end">
          <div>
            <div className="flex flex-wrap items-start justify-between gap-4">
              <div>
                <p className="eyebrow text-marigold">Mother India · Privilege card</p>
                <h2 className="font-display mt-2 text-3xl leading-none sm:text-4xl">{customerName}</h2>
              </div>
              <span className="inline-flex items-center gap-1.5 rounded-full border border-cream/20 bg-cream/10 px-3 py-1.5 text-[10px] font-bold uppercase tracking-[0.16em] text-cream">
                <BadgeCheck size={13} className="text-marigold" aria-hidden />{cardRole}
              </span>
            </div>
            <p className="mt-8 text-[10px] font-semibold uppercase tracking-[0.22em] text-cream/55">Outstanding balance</p>
            <p className="font-mono mt-2 text-[clamp(2.8rem,6vw,4.4rem)] leading-none text-cream">{formatINR(data.balancePaise)}</p>
            <p className="mt-3 text-xs text-cream/60">Settle in full to take 10% off the outstanding balance.</p>
          </div>

          <div className="grid gap-3 rounded-2xl border border-cream/15 bg-black/10 p-4 backdrop-blur-sm sm:grid-cols-3">
            <div className="flex items-center justify-between gap-3 sm:block">
              <p className="text-[9px] font-semibold uppercase tracking-[0.16em] text-cream/50">Discount</p>
              <p className="mt-0 text-sm font-semibold sm:mt-1">10%</p>
            </div>
            <div className="flex items-center justify-between gap-3 border-t border-cream/10 pt-3 sm:block sm:border-0 sm:pt-0">
              <p className="text-[9px] font-semibold uppercase tracking-[0.16em] text-cream/50">Oldest unpaid</p>
              <p className="mt-0 text-sm font-semibold sm:mt-1">{data.customer?.oldestUnpaidAt ? new Date(data.customer.oldestUnpaidAt).toLocaleDateString("en-IN", { day: "numeric", month: "short" }) : "—"}</p>
            </div>
            <div className="flex items-center justify-between gap-3 border-t border-cream/10 pt-3 sm:block sm:border-0 sm:pt-0">
              <p className="text-[9px] font-semibold uppercase tracking-[0.16em] text-cream/50">Card</p>
              <p className="mt-0 text-sm font-semibold sm:mt-1">{active ? "Active" : "Pending"}</p>
            </div>
          </div>
        </div>
      </section>

      {focus === "all" && (
        <>
          <section>
            <div className="flex flex-wrap items-end justify-between gap-3">
              <div>
                <p className="eyebrow text-brand">Preorders</p>
                <h2 className="font-display mt-2 text-3xl text-ink">Your orders</h2>
              </div>
              <button type="button" onClick={() => router.push("/menu")} className="text-sm font-semibold text-brand hover:underline">Start an order →</button>
            </div>
            <div className="mt-5">
              {recentOrders.length === 0 ? (
                <EmptyCard icon={CalendarClock} title="No preorders yet" body="Pick up something from today's counter and it will appear here." action={<button type="button" onClick={() => router.push("/menu")} className="button-primary">Browse the menu</button>} />
              ) : (
                <div className="grid gap-3 sm:grid-cols-2">
                  {recentOrders.map((order) => (
                    <article key={order.id} className="rounded-2xl border border-line bg-card p-5">
                      <div className="flex items-start justify-between gap-3">
                        <div className="min-w-0">
                          <p className="truncate text-sm font-semibold text-ink">{order.items.map((item) => item.name).join(", ")}</p>
                          <p className="mt-1 text-xs text-muted">Collect {new Date(order.pickupAt).toLocaleString("en-IN", { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" })}</p>
                        </div>
                        <span className={`shrink-0 rounded-full px-2.5 py-1 text-[9px] font-bold uppercase tracking-[0.12em] ${statusTone[order.status] ?? "bg-sand text-ink"}`}>{order.status}</span>
                      </div>
                      <p className="font-mono mt-4 text-lg text-brand">{formatINR(order.totalPaise)}</p>
                    </article>
                  ))}
                </div>
              )}
            </div>
          </section>

          <section>
            <div className="flex flex-wrap items-end justify-between gap-3">
              <div>
                <p className="eyebrow text-brand">The ledger</p>
                <h2 className="font-display mt-2 text-3xl text-ink">Your statement</h2>
              </div>
              <p className="text-xs text-muted">Newest first · balance after each line</p>
            </div>
            {lines.length === 0 ? (
              <div className="mt-5">
                <EmptyCard icon={ReceiptText} title="Your statement is empty" body="It fills up as the counter completes your preorders." />
              </div>
            ) : (
              <div className="mt-5 overflow-hidden rounded-[1.5rem] border border-line bg-card">
                <div className="hidden grid-cols-[1.1fr_1.4fr_0.8fr_0.8fr] gap-4 border-b border-line bg-sand/60 px-5 py-3 text-[10px] font-semibold uppercase tracking-[0.14em] text-muted sm:grid">
                  <span>Date</span><span>Entry</span><span className="text-right">Amount</span><span className="text-right">Balance</span>
                </div>
                <div className="divide-y divide-line">
                  {lines.map((line) => {
                    const debit = line.chargePaise > 0;
                    const amount = debit ? line.chargePaise : -(line.paidPaise + line.discountPaise);
                    return (
                      <div key={line.id} className="grid gap-2 px-5 py-4 sm:grid-cols-[1.1fr_1.4fr_0.8fr_0.8fr] sm:items-center sm:gap-4">
                        <p className="text-xs text-muted">{new Date(line.createdAt).toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" })}</p>
                        <div>
                          <p className="text-sm font-semibold text-ink">{line.type === "charge" ? "Order charge" : line.type === "settlement" ? "Payment" : "Adjustment"}</p>
                          {line.note && <p className="mt-0.5 text-xs text-muted">{line.note}</p>}
                        </div>
                        <p className={`font-mono text-sm sm:text-right ${debit ? "text-ink" : "text-leaf"}`}>{debit ? "+" : "−"}{formatINR(Math.abs(amount))}</p>
                        <p className="font-mono text-sm text-muted sm:text-right">{formatINR(line.runningBalancePaise)}</p>
                      </div>
                    );
                  })}
                </div>
              </div>
            )}
          </section>
        </>
      )}

      {focus === "card" && (
        <section className="grid gap-4 md:grid-cols-3">
          {[
            ["Completed preorders", "Each completed order lands on your tab, line by line. Nothing is edited after the fact."],
            ["Settle when you like", "Pay part or the full balance. Only a full settlement earns the 10% discount."],
            ["Keep the receipt", "Every charge, discount and payment stays on your statement with a running balance."],
          ].map(([title, body], index) => (
            <article key={title} className="rounded-[1.5rem] border border-line bg-card p-6">
              <span className="font-mono text-xs text-brand">0{index + 1}</span>
              <h3 className="font-display mt-3 text-xl text-ink">{title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-muted">{body}</p>
            </article>
          ))}
          <div className="md:col-span-3">
            <div className="relative overflow-hidden rounded-[1.5rem]">
              <Image src="/images/shop-counter.jpg" alt="The Mother India counter" width={1200} height={420} className="h-56 w-full object-cover" />
              <div className="absolute inset-0 bg-gradient-to-r from-maroon/85 to-maroon/20" aria-hidden />
              <div className="absolute inset-0 flex items-center p-8">
                <div className="max-w-md text-cream">
                  <p className="eyebrow text-marigold">At the counter</p>
                  <p className="font-display mt-2 text-2xl leading-tight">Questions about your card? Ask us in person.</p>
                </div>
              </div>
            </div>
          </div>
        </section>
      )}
    </div>
  );
}
