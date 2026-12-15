import type { MenuPayload } from "@/lib/types";

/**
 * The owner-approved Woraiyur reference has the only complete public menu
 * snapshot available while the content API's `menu` payload is empty. The
 * landing keeps that exact 21-line counter presentation and overlays live
 * values from getMenuContent() by slug/alias whenever the API returns them.
 */

export type LandingProduct = {
  refSlug: string;
  slug: string;
  group: string;
  name: string;
  nameTa: string;
  pricePaise: number;
  unit: string;
  image?: string;
  live: boolean;
  href: string;
};

export type LandingGroup = {
  id: string;
  en: string;
  ta: string;
  icon: "laddus" | "coil" | "glass";
  photo: string;
  compact?: string;
  items: LandingProduct[];
  lead: LandingProduct;
  minPricePaise: number;
};

type BaseProduct = {
  group: "sweets" | "snacks" | "beverages";
  slug: string;
  en: string;
  ta: string;
  pricePaise: number;
  unit: string;
  image?: string;
};

export const BASE_GROUPS = [
  { id: "sweets", en: "Sweets", ta: "இனிப்புகள்", lead: "ashoka-halwa", photo: "ashoka", icon: "laddus" as const },
  { id: "snacks", en: "Snacks", ta: "கார வகைகள்", lead: "butter-murukku", photo: "butter", icon: "coil" as const },
  { id: "beverages", en: "Beverages", ta: "பானங்கள்", lead: "rose-milk", photo: "rose", icon: "glass" as const },
];

export const BASE_MENU: BaseProduct[] = [
  { group: "sweets", slug: "ashoka-halwa", en: "Ashoka halwa", ta: "அசோகா அல்வா", pricePaise: 14000, unit: "250 g", image: "ashoka" },
  { group: "sweets", slug: "wheat-halwa", en: "Wheat halwa", ta: "கோதுமை அல்வா", pricePaise: 14000, unit: "250 g" },
  { group: "sweets", slug: "carrot-halwa", en: "Carrot halwa", ta: "கேரட் அல்வா", pricePaise: 14000, unit: "250 g" },
  { group: "sweets", slug: "mini-jangiri", en: "Mini jangiri", ta: "மினி ஜாங்கிரி", pricePaise: 13000, unit: "250 g", image: "jangiri" },
  { group: "sweets", slug: "laddu", en: "Regular laddu", ta: "லட்டு", pricePaise: 13000, unit: "250 g" },
  { group: "sweets", slug: "moti-laddu", en: "Moti laddu", ta: "மோதி லட்டு", pricePaise: 15000, unit: "250 g", image: "laddu" },
  { group: "sweets", slug: "mini-chandrakala", en: "Mini chandrakala", ta: "மினி சந்திரகலா", pricePaise: 15000, unit: "250 g" },
  { group: "snacks", slug: "butter-murukku", en: "Butter murukku", ta: "வெண்ணெய் முறுக்கு", pricePaise: 12000, unit: "250 g", image: "butter" },
  { group: "snacks", slug: "special-mixture", en: "Special mixture", ta: "ஸ்பெஷல் மிக்சர்", pricePaise: 12000, unit: "250 g", image: "mixture" },
  { group: "snacks", slug: "pepper-sev", en: "Pepper sev", ta: "மிளகு சேவு", pricePaise: 12000, unit: "250 g" },
  { group: "snacks", slug: "oma-sevu", en: "Oma sevu", ta: "ஓம சேவு", pricePaise: 10000, unit: "250 g" },
  { group: "snacks", slug: "regular-mixture", en: "Regular mixture", ta: "சாதா மிக்சர்", pricePaise: 10000, unit: "250 g" },
  { group: "snacks", slug: "butter-elladai", en: "Butter elladai", ta: "வெண்ணெய் எள்ளடை", pricePaise: 12000, unit: "250 g" },
  { group: "snacks", slug: "ribbon-pakoda", en: "Butter ribbon pakoda", ta: "வெண்ணெய் ரிப்பன் பக்கோடா", pricePaise: 10000, unit: "250 g" },
  { group: "snacks", slug: "onion-pakoda", en: "Onion pakoda", ta: "வெங்காய பக்கோடா", pricePaise: 10000, unit: "250 g" },
  { group: "beverages", slug: "rose-milk", en: "Rose milk", ta: "ரோஸ் மில்க்", pricePaise: 5000, unit: "200 ml", image: "rose" },
  { group: "beverages", slug: "pista-milk", en: "Pista milk", ta: "பிஸ்தா பால்", pricePaise: 5000, unit: "200 ml" },
  { group: "beverages", slug: "vanilla-milk", en: "Vanilla milk", ta: "வெண்ணிலா பால்", pricePaise: 5000, unit: "200 ml" },
  { group: "beverages", slug: "chocolate-milk", en: "Chocolate milk", ta: "சாக்லேட் பால்", pricePaise: 5000, unit: "200 ml" },
  { group: "beverages", slug: "badam-milk", en: "Badam milk", ta: "பாதாம் பால்", pricePaise: 6000, unit: "200 ml", image: "badam-milk" },
  { group: "beverages", slug: "ras-malai", en: "Ras malai", ta: "ரசமலாய்", pricePaise: 6000, unit: "100 ml" },
];

/** Reference keys whose live menu slug differs. */
const LIVE_ALIASES: Record<string, string[]> = {
  "butter-murukku": ["butter-murukku", "home-murukku"],
  "wheat-halwa": ["wheat-halwa", "wheat-halwa-sheet"],
  "carrot-halwa": ["carrot-halwa", "carrot-halwa-sheet"],
  "special-mixture": ["special-mixture", "special-mixture-sheet"],
  "regular-mixture": ["regular-mixture", "regular-mixture-sheet"],
  "ribbon-pakoda": ["ribbon-pakoda", "rippon-pakkoda"],
  "oma-sevu": ["oma-sevu", "omum-sev"],
  "onion-pakoda": ["onion-pakoda", "onion-pakkoda"],
  "moti-laddu": ["moti-laddu"],
  "laddu": ["laddu", "regular-laddu"],
};

export function buildLandingData(live: MenuPayload) {
  const bySlug = new Map<string, MenuPayload["products"][number]>();
  for (const product of live.products ?? []) {
    if (product.isAvailable === false) continue;
    if (product.slug) bySlug.set(product.slug, product);
  }

  const products: LandingProduct[] = BASE_MENU.map((base) => {
    const candidates = LIVE_ALIASES[base.slug] ?? [base.slug];
    const match = candidates.map((slug) => bySlug.get(slug)).find(Boolean);
    const slug = match?.slug || base.slug;
    return {
      refSlug: base.slug,
      slug,
      group: base.group,
      // The owner-approved landing copy is the approved listing label.
      // Live marketing names ("Special ...", "Ice Cold ...") are recorded in
      // the QA report; only the factual live price and destination are wired.
      name: base.en,
      nameTa: base.ta,
      pricePaise: typeof match?.pricePaise === "number" ? match.pricePaise : base.pricePaise,
      unit: base.unit,
      image: base.image,
      live: Boolean(match),
      href: match ? `/menu/${slug}` : "/menu",
    };
  });

  const groups: LandingGroup[] = BASE_GROUPS.map((base) => {
    const items = products.filter((product) => product.group === base.id);
    const lead = items.find((product) => product.refSlug === base.lead) ?? items[0];
    return {
      id: base.id,
      en: base.en,
      ta: base.ta,
      icon: base.icon,
      photo: `/images/${base.photo}.webp`,
      compact: base.photo === "ashoka" ? "/images/ashoka-compact.webp" : undefined,
      items,
      lead,
      minPricePaise: Math.min(...items.map((product) => product.pricePaise)),
    };
  });

  const storyA = products.find((product) => product.refSlug === "butter-murukku")!;
  const storyB = products.find((product) => product.refSlug === "rose-milk")!;

  return { products, groups, storyA, storyB };
}

export type LandingData = ReturnType<typeof buildLandingData>;
