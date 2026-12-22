import type { Campaign, CampaignSection, Theme } from "@/lib/types";

/** Asia/Kolkata is UTC+05:30 all year (no daylight saving). */
const SHOP_OFFSET_MS = 330 * 60 * 1000;

const PAD = (value: number) => String(value).padStart(2, "0");

/** ISO timestamp -> value for an `<input type="datetime-local">` in shop time. */
export function toShopInput(value: string): string {
  const ms = Date.parse(value);
  if (Number.isNaN(ms)) return "";
  const shop = new Date(ms + SHOP_OFFSET_MS);
  return `${shop.getUTCFullYear()}-${PAD(shop.getUTCMonth() + 1)}-${PAD(shop.getUTCDate())}T${PAD(shop.getUTCHours())}:${PAD(shop.getUTCMinutes())}`;
}

/** `<input type="datetime-local">` in shop time -> ISO timestamp (UTC). */
export function fromShopInput(value: string): string {
  const match = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::(\d{2}))?$/.exec(value.trim());
  if (!match) return "";
  const [, year, month, day, hour, minute, second = "00"] = match;
  const utcMs =
    Date.UTC(Number(year), Number(month) - 1, Number(day), Number(hour), Number(minute), Number(second)) -
    SHOP_OFFSET_MS;
  const parsed = new Date(utcMs);
  return Number.isNaN(parsed.getTime()) ? "" : parsed.toISOString();
}

/** Human-readable schedule in shop time for the campaign list. */
export function formatShopSchedule(campaign: Pick<Campaign, "startsAt" | "endsAt">): string {
  const start = Date.parse(campaign.startsAt);
  const end = Date.parse(campaign.endsAt);
  if (Number.isNaN(start) || Number.isNaN(end)) return "Schedule not set";
  const format = new Intl.DateTimeFormat("en-IN", {
    timeZone: "Asia/Kolkata",
    day: "numeric",
    month: "short",
    year: "numeric",
    hour: "numeric",
    minute: "2-digit",
  });
  return `${format.format(new Date(start))} - ${format.format(new Date(end))}`;
}

export type DiscountScope = "all" | "categories" | "products";

export function campaignDiscountLabel(
  campaign: Pick<Campaign, "discountPercent" | "discountProductIds" | "discountCategoryIds">,
): string {
  const percent = Math.min(100, Math.max(0, Math.trunc(campaign.discountPercent ?? 0)));
  if (percent <= 0) return "No discount";
  const products = campaign.discountProductIds?.length ?? 0;
  const categories = campaign.discountCategoryIds?.length ?? 0;
  const scope =
    products > 0
      ? `${products} ${products === 1 ? "product" : "products"}`
      : categories > 0
        ? `${categories} ${categories === 1 ? "category" : "categories"}`
        : "whole menu";
  return `${percent}% off - ${scope}`;
}

export function campaignSlugFrom(name: string): string {
  return name
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/(^-|-$)/g, "");
}

export interface CampaignFormState {
  name: string;
  slug: string;
  startsLocal: string;
  endsLocal: string;
  theme: Theme;
  hero: Campaign["hero"];
  sectionsText: string;
  discountPercent: string;
  discountScope: DiscountScope;
  discountCategoryIds: string[];
  discountProductIds: string[];
}

const DEFAULT_THEME: Theme = {
  primary: "#7e1d2d",
  accent: "#d99a1e",
  surface: "#fbf3e3",
  onSurface: "#2a1a13",
};

export function blankCampaignForm(now: Date = new Date()): CampaignFormState {
  const end = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
  return {
    name: "",
    slug: "",
    startsLocal: toShopInput(now.toISOString()),
    endsLocal: toShopInput(end.toISOString()),
    theme: { ...DEFAULT_THEME },
    hero: {
      title: "",
      subtitle: "",
      imageUrl: "/images/hero-festive-sweets.jpg",
      ctaLabel: "See the menu",
      ctaHref: "/menu",
    },
    sectionsText: "[]",
    discountPercent: "",
    discountScope: "all",
    discountCategoryIds: [],
    discountProductIds: [],
  };
}

export function formFromCampaign(campaign: Campaign): CampaignFormState {
  const productIds = campaign.discountProductIds ?? [];
  const categoryIds = campaign.discountCategoryIds ?? [];
  return {
    name: campaign.name,
    slug: campaign.slug,
    startsLocal: toShopInput(campaign.startsAt),
    endsLocal: toShopInput(campaign.endsAt),
    theme: { ...campaign.theme },
    hero: { ...campaign.hero },
    sectionsText: JSON.stringify(campaign.sections ?? [], null, 2),
    discountPercent: (campaign.discountPercent ?? 0) > 0 ? String(campaign.discountPercent) : "",
    discountScope: productIds.length > 0 ? "products" : categoryIds.length > 0 ? "categories" : "all",
    discountCategoryIds: [...categoryIds],
    discountProductIds: [...productIds],
  };
}

export interface EditableCampaignPayload {
  name: string;
  slug: string;
  startsAt: string;
  endsAt: string;
  theme: Theme;
  hero: Campaign["hero"];
  sections: CampaignSection[];
  discountPercent: number;
  discountProductIds: string[];
  discountCategoryIds: string[];
}

export type CampaignPayloadResult =
  | { ok: true; payload: EditableCampaignPayload }
  | { ok: false; error: string };

export function buildCampaignPayload(form: CampaignFormState): CampaignPayloadResult {
  const name = form.name.trim();
  if (!name) return { ok: false, error: "Enter a campaign name." };
  const slug = form.slug.trim() || campaignSlugFrom(name) || "festival";
  const startsAt = fromShopInput(form.startsLocal);
  if (!startsAt) return { ok: false, error: "Enter a start date and time." };
  const endsAt = fromShopInput(form.endsLocal);
  if (!endsAt) return { ok: false, error: "Enter an end date and time." };
  if (Date.parse(endsAt) <= Date.parse(startsAt)) {
    return { ok: false, error: "The end date must be after the start date." };
  }
  const hero = {
    title: form.hero.title.trim(),
    subtitle: form.hero.subtitle.trim(),
    imageUrl: form.hero.imageUrl.trim(),
    ctaLabel: form.hero.ctaLabel.trim(),
    ctaHref: form.hero.ctaHref.trim(),
  };
  if (!hero.title) return { ok: false, error: "Enter a headline for the main banner." };
  if (!hero.ctaLabel) return { ok: false, error: "Enter the text for the button." };
  if (!hero.ctaHref) return { ok: false, error: "Choose where the button goes, or add another link." };

  const rawPercent = form.discountPercent.trim();
  let discountPercent = 0;
  if (rawPercent !== "") {
    if (!/^\d+$/.test(rawPercent)) {
      return { ok: false, error: "Enter a whole-number discount between 0 and 100." };
    }
    discountPercent = Number(rawPercent);
    if (!Number.isInteger(discountPercent) || discountPercent < 0 || discountPercent > 100) {
      return { ok: false, error: "Enter a whole-number discount between 0 and 100." };
    }
  }
  const uniqueSorted = (ids: string[]) => [...new Set(ids)].sort();
  let discountProductIds: string[] = [];
  let discountCategoryIds: string[] = [];
  if (discountPercent > 0) {
    if (form.discountScope === "products") {
      discountProductIds = uniqueSorted(form.discountProductIds);
      if (discountProductIds.length === 0) {
        return { ok: false, error: "Choose at least one product for the discount, or apply it to the whole menu." };
      }
    } else if (form.discountScope === "categories") {
      discountCategoryIds = uniqueSorted(form.discountCategoryIds);
      if (discountCategoryIds.length === 0) {
        return { ok: false, error: "Choose at least one category for the discount, or apply it to the whole menu." };
      }
    }
  }

  let sections: CampaignSection[] = [];
  const rawSections = form.sectionsText.trim();
  if (rawSections !== "") {
    try {
      const parsed: unknown = JSON.parse(rawSections);
      if (!Array.isArray(parsed)) return { ok: false, error: "Sections must be a JSON list." };
      sections = parsed as CampaignSection[];
    } catch {
      return { ok: false, error: "Sections must be valid JSON. Check the brackets and quotes." };
    }
  }

  return {
    ok: true,
    payload: {
      name,
      slug,
      startsAt,
      endsAt,
      theme: { ...form.theme },
      hero,
      sections,
      discountPercent,
      discountProductIds,
      discountCategoryIds,
    },
  };
}
