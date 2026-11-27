import type { LedgerEntry, StatementLine } from "@/lib/types";

/** Balance is always derived from append-only rows, never by mutating one number. */
export function deriveBalance(entries: LedgerEntry[]): number {
  return entries.reduce(
    (sum, entry) => sum + entry.chargePaise - entry.discountPaise - entry.paidPaise,
    0,
  );
}

export function statement(entries: LedgerEntry[]): StatementLine[] {
  const ordered = [...entries].sort((a, b) => a.createdAt.localeCompare(b.createdAt));
  let running = 0;
  return ordered.map((entry) => {
    running += entry.chargePaise - entry.discountPaise - entry.paidPaise;
    return { ...entry, runningBalancePaise: running };
  });
}

export function oldestUnpaidAt(entries: LedgerEntry[]): string | null {
  const open = entries.filter((entry) => entry.createdAt.length > 0);
  if (deriveBalance(entries) === 0) return null;
  return open.length ? open[0].createdAt : null;
}
