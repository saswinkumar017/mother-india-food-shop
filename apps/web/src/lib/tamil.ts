/**
 * Data-driven copy (campaign, offers, products) may be authored in Tamil.
 * Detect Tamil script so it is announced correctly and set in the Tamil
 * face instead of inheriting a Latin-only display font.
 */
const TAMIL = /[\u0B80-\u0BFF]/;

export function isTamilText(value: string | null | undefined): boolean {
  return typeof value === "string" && TAMIL.test(value);
}

/** Props for a passage of data-driven text: lang + font class when Tamil. */
export function tamilTextProps(value: string | null | undefined) {
  return isTamilText(value)
    ? ({ lang: "ta" } as const)
    : ({} as const);
}
