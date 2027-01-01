import type { Campaign, Theme } from "@/lib/types";

/**
 * Derives the subtle, structure-preserving campaign treatment for the landing
 * page from the currently live published campaign. A draft or out-of-window
 * campaign returns null so the default shop design stays untouched.
 */
export interface LandingCampaignView {
  name: string;
  badge: string;
  barText: string;
  barCtaLabel: string;
  barCtaHref: string;
  theme: Theme;
  celebration: "new-year" | "festive";
}

const NEW_YEAR = /new[\s-]?year|2027|புத்தாண்டு/i;

export function landingCampaignView(campaign: Campaign | null, now: number = Date.now()): LandingCampaignView | null {
  if (!campaign || campaign.status !== "published") return null;
  const start = Date.parse(campaign.startsAt);
  const end = Date.parse(campaign.endsAt);
  if (!Number.isNaN(start) && now < start) return null;
  if (!Number.isNaN(end) && now > end) return null;

  const name = campaign.name.trim() || "Festival campaign";
  const isNewYear = NEW_YEAR.test([name, campaign.slug, campaign.hero.title].join(" "));
  const badge = isNewYear ? "New Year 2027" : name;
  const percent = Math.min(100, Math.max(0, Math.trunc(Number(campaign.discountPercent) || 0)));
  const discountNote = percent > 0 ? `${percent}% off selected items. ` : "";
  const subtitle = campaign.hero.subtitle.trim();
  const barText = `${discountNote}${subtitle || "Sweet beginnings at Woraiyur, Trichy."}`;

  return {
    name,
    badge,
    barText,
    barCtaLabel: campaign.hero.ctaLabel.trim() || "Explore menu",
    barCtaHref: campaign.hero.ctaHref.trim() || "/menu",
    theme: { ...campaign.theme },
    celebration: isNewYear ? "new-year" : "festive",
  };
}
