/** All authoritative money values are integer paise. */
export function formatINR(paise: number): string {
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(paise / 100);
}

/** Compact label for badges: ₹1,100 rather than ₹1,100.00 when the amount is whole. */
export function formatINRCompact(paise: number): string {
  const whole = paise % 100 === 0;
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    minimumFractionDigits: whole ? 0 : 2,
    maximumFractionDigits: whole ? 0 : 2,
  }).format(paise / 100);
}

export function paiseToRupees(paise: number): string {
  return (paise / 100).toFixed(2);
}

export function rupeesToPaise(rupees: number): number {
  return Math.round(rupees * 100);
}

export function clampPaise(value: number): number {
  return Math.max(0, Math.round(value));
}
