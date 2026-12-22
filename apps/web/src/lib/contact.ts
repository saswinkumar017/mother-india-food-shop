/**
 * Placeholder contact detection for shop settings. The bundled seed and the
 * dev database ship with obviously fake numbers (`+91 431 000 0000`); until
 * the owner publishes the real shop number, the landing page must not render
 * those as tappable tel:/WhatsApp targets or as JSON-LD telephone data.
 */
export function isPlaceholderPhone(phone: string | null | undefined): boolean {
  if (!phone) return true;
  const digits = phone.replace(/\D/g, "");
  if (digits.length < 7) return true;
  // Trailing run of six or more zeros (e.g. ...000 0000, ...0000000).
  return /0{6,}$/.test(digits);
}

/**
 * Dial digits for WhatsApp. Indian numbers stored without a country code get
 * `91` prefixed; numbers that already carry one are left alone.
 */
export function whatsappDialDigits(whatsappNumber: string | null | undefined): string {
  const digits = (whatsappNumber || "").replace(/\D/g, "");
  return digits.length === 10 ? `91${digits}` : digits;
}

export interface ContactActions {
  phoneIsReal: boolean;
  whatsappIsReal: boolean;
  whatsappDigits: string;
  /** tel: href when a real number is published, otherwise null. */
  telHref: string | null;
}

/**
 * Single source of truth for call/WhatsApp actions, shared by the landing
 * Visit band and the /visit page so placeholder numbers are hidden
 * everywhere the same way. WhatsApp additionally requires ≥11 digits.
 */
export function contactActions(
  phone: string | null | undefined,
  whatsappNumber: string | null | undefined,
): ContactActions {
  const phoneIsReal = !isPlaceholderPhone(phone);
  const whatsappDigits = whatsappDialDigits(whatsappNumber);
  const whatsappIsReal = whatsappDigits.length >= 11 && !isPlaceholderPhone(whatsappNumber);
  return {
    phoneIsReal,
    whatsappIsReal,
    whatsappDigits,
    telHref: phoneIsReal && phone ? `tel:${phone.replace(/[^\d+]/g, "")}` : null,
  };
}
