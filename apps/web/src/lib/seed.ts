import type {
  Campaign,
  Category,
  Offer,
  Product,
  ShopSettings,
} from "@/lib/types";

/**
 * Bundled public content used when the API is unreachable at build or request
 * time. The authoritative catalogue lives in D1; this seed mirrors its most
 * recognisable counter lines so the shop never renders an empty page.
 */
export const seedCategories: Category[] = [
  { id: "cat-sweets", slug: "sweets", name: "Sweets", nameTa: "இனிப்புகள்", sortOrder: 1, isActive: true },
  { id: "cat-halwa", slug: "halwa", name: "Halwa Family", nameTa: "அல்வா வகைகள்", sortOrder: 2, isActive: true },
  { id: "cat-savouries", slug: "savouries", name: "Murukku & Savouries", nameTa: "முறுக்கு & கார வகைகள்", sortOrder: 3, isActive: true },
  { id: "cat-bakery", slug: "bakery", name: "Bakery", nameTa: "பேக்கரி", sortOrder: 4, isActive: true },
];

const image = (name: string) => `/images/${name}`;
const regularPrice = (rupees: number) => Math.round(rupees * 0.9) * 100;

export const seedProducts: Product[] = [
  {
    id: "ghee-mysore-pak", slug: "ghee-mysore-pak", name: "Ghee Mysore Pak", nameTa: "நெய் மைசூர் பாக்",
    description: "Soft, ghee-rich Mysore pak made fresh every morning.",
    descriptionTa: "தினமும் காலையில் புதிதாகச் செய்யப்படும் நெய் மைசூர் பாக்.",
    categoryId: "cat-sweets", pricePaise: 11500, regularPricePaise: regularPrice(115),
    imageUrl: image("mysore-pak.jpg"), isAvailable: true, sortOrder: 1, tags: ["ghee", "sweet"], isFeatured: true,
  },
  {
    id: "diwali-laddu", slug: "diwali-laddu", name: "Festive Laddu", nameTa: "பண்டிகை லட்டு",
    description: "Hand-rolled laddu with roasted gram and cardamom.",
    descriptionTa: "வறுத்த கடலைமாவு மற்றும் ஏலக்காயுடன் கைகளால் உருட்டிய லட்டு.",
    categoryId: "cat-sweets", pricePaise: 9000, regularPricePaise: regularPrice(90),
    imageUrl: image("laddu.jpg"), isAvailable: true, sortOrder: 2, tags: ["festive", "laddu"], isFeatured: true,
  },
  {
    id: "wheat-halwa", slug: "wheat-halwa", name: "Wheat Halwa", nameTa: "கோதுமை அல்வா",
    description: "Slow-cooked wheat halwa with cashews and ghee.",
    descriptionTa: "முந்திரி மற்றும் நெய்யுடன் மெதுவாகச் சமைத்த கோதுமை அல்வா.",
    categoryId: "cat-halwa", pricePaise: 10000, regularPricePaise: regularPrice(100),
    imageUrl: image("halwa-wheat.jpg"), isAvailable: true, sortOrder: 3, tags: ["halwa", "ghee"], isFeatured: true,
  },
  {
    id: "carrot-halwa", slug: "carrot-halwa", name: "Carrot Halwa", nameTa: "கேரட் அல்வா",
    description: "Rich carrot halwa with milk, ghee, and nuts.",
    descriptionTa: "பால், நெய் மற்றும் முந்திரியுடன் செழுமையான கேரட் அல்வா.",
    categoryId: "cat-halwa", pricePaise: 12500, regularPricePaise: regularPrice(125),
    imageUrl: image("halwa-carrot.jpg"), isAvailable: true, sortOrder: 4, tags: ["halwa", "milk"], isFeatured: false,
  },
  {
    id: "moong-dal-halwa", slug: "moong-dal-halwa", name: "Moong Dal Halwa", nameTa: "பாசிப்பயறு அல்வா",
    description: "Roasted lentils and ghee, cooked until deeply golden.",
    descriptionTa: "வறுத்த பாசிப்பயறு மற்றும் நெய்யுடன் பொன்னிறமாகச் சமைத்த அல்வா.",
    categoryId: "cat-halwa", pricePaise: 14000, regularPricePaise: regularPrice(140),
    imageUrl: image("halwa-moong.jpg"), isAvailable: true, sortOrder: 5, tags: ["halwa", "lentil"], isFeatured: false,
  },
  {
    id: "badam-halwa", slug: "badam-halwa", name: "Badam Halwa", nameTa: "பாதாம் அல்வா",
    description: "Almond-rich halwa with raisins and a little ghee.",
    descriptionTa: "உலர்ந்த திராட்சை மற்றும் நெய்யுடன் பாதாம் நிறைந்த அல்வா.",
    categoryId: "cat-halwa", pricePaise: 16000, regularPricePaise: regularPrice(160),
    imageUrl: image("halwa-badam.jpg"), isAvailable: true, sortOrder: 6, tags: ["halwa", "almond"], isFeatured: false,
  },
  {
    id: "cashew-pakkoda", slug: "cashew-pakkoda", name: "Cashew Pakkoda", nameTa: "முந்திரி பக்கோடா",
    description: "Crispy savoury clusters loaded with cashews.",
    descriptionTa: "முந்திரி நிறைந்த மொறுமொறுப்பான கார பக்கோடா.",
    categoryId: "cat-savouries", pricePaise: 20000, regularPricePaise: regularPrice(200),
    imageUrl: image("pakoda.jpg"), isAvailable: true, sortOrder: 7, tags: ["savoury", "cashew"], isFeatured: true,
  },
  {
    id: "murukku", slug: "murukku", name: "Hand-twisted Murukku", nameTa: "கை முறுக்கு",
    description: "Rice and lentil flour twists, fried in small batches.",
    descriptionTa: "அரிசி மற்றும் பருப்பு மாவில் கையால் திருகி, சிறு தொகுதிகளில் பொரித்த முறுக்கு.",
    categoryId: "cat-savouries", pricePaise: 11000, regularPricePaise: regularPrice(110),
    imageUrl: image("murukku.jpg"), isAvailable: true, sortOrder: 8, tags: ["savoury", "murukku"], isFeatured: false,
  },
  {
    id: "special-mixture", slug: "special-mixture", name: "Special Mixture", nameTa: "ஸ்பெஷல் மிக்சர்",
    description: "House mixture with peanuts, sev, and curry leaf.",
    descriptionTa: "கடலை, சேவ் மற்றும் கறிவேப்பிலை சேர்த்த வீட்டு மிக்சர்.",
    categoryId: "cat-savouries", pricePaise: 8500, regularPricePaise: regularPrice(85),
    imageUrl: image("mixture.jpg"), isAvailable: true, sortOrder: 9, tags: ["savoury", "mixture"], isFeatured: false,
  },
  {
    id: "special-cookies", slug: "special-cookies", name: "Special Cookies", nameTa: "ஸ்பெஷல் குக்கீஸ்",
    description: "Buttery bakery cookies baked in small batches.",
    descriptionTa: "சிறு தொகுதிகளில் சுட்ட வெண்ணெய் குக்கீஸ்.",
    categoryId: "cat-bakery", pricePaise: 10000, regularPricePaise: regularPrice(100),
    imageUrl: image("cookies.jpg"), isAvailable: true, sortOrder: 10, tags: ["bakery", "cookie"], isFeatured: false,
  },
  {
    id: "sweet-bread", slug: "sweet-bread", name: "Sweet Bread", nameTa: "இனிப்பு பிரெட்",
    description: "Soft milk bread for breakfast and tea.",
    descriptionTa: "காலை உணவு மற்றும் தேநீருக்கு ஏற்ற மென்மையான இனிப்பு பிரெட்.",
    categoryId: "cat-bakery", pricePaise: 4000, regularPricePaise: regularPrice(40),
    imageUrl: image("bread-loaf.jpg"), isAvailable: true, sortOrder: 11, tags: ["bread", "bakery"], isFeatured: false,
  },
  {
    id: "jalebi", slug: "jalebi", name: "Fresh Jalebi", nameTa: "ஜிலேபி",
    description: "Crisp, syrup-soaked jalebi made through the day.",
    descriptionTa: "நாள் முழுவதும் புதிதாகச் செய்யப்படும் மொறுமொறுப்பான ஜிலேபி.",
    categoryId: "cat-sweets", pricePaise: 8000, regularPricePaise: regularPrice(80),
    imageUrl: image("hero-jalebi.jpg"), isAvailable: true, sortOrder: 12, tags: ["festive", "jalebi"], isFeatured: false,
  },
];

export const seedOffers: Offer[] = [
  {
    id: "festival-public", title: "Festival sweetness", titleTa: "பண்டிகை இனிப்பு",
    description: "10% off our sweet counter through the festival season.", audience: "public",
    kind: "percent", percentBps: 1000, flatOffPaise: null,
    productIds: ["ghee-mysore-pak", "diwali-laddu", "jalebi"],
    startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
    isActive: true, bannerImageUrl: image("hero-festive-sweets.jpg"), sortOrder: 1,
  },
  {
    id: "regular-halwa", title: "Regulars' halwa treat", titleTa: "அல்வா விசேஷம்",
    description: "An extra 5% on the halwa family, just for regulars.", audience: "regular",
    kind: "percent", percentBps: 500, flatOffPaise: null,
    productIds: ["wheat-halwa", "carrot-halwa", "moong-dal-halwa", "badam-halwa"],
    startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
    isActive: true, bannerImageUrl: image("halwa-carrot.jpg"), sortOrder: 2,
  },
  {
    id: "regular-mysore", title: "Mysore pak for members", titleTa: "மைசூர் பாக் சலுகை",
    description: "Flat ₹15 off a 250 g pack of ghee Mysore pak.", audience: "regular",
    kind: "flat", percentBps: null, flatOffPaise: 1500, productIds: ["ghee-mysore-pak"],
    startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
    isActive: true, bannerImageUrl: image("mysore-pak.jpg"), sortOrder: 3,
  },
];

export const seedShop: ShopSettings = {
  name: "Mother India Food Shop",
  phone: "+91 431 000 0000",
  address: "Woraiyur, Tiruchirappalli, Tamil Nadu 620003",
  hours: "Daily, 8:00 AM – 9:00 PM",
  mapUrl: "https://maps.google.com/?q=Woraiyur+Tiruchirappalli+Mother+India+Food+Shop",
  appDownloadUrl: "/app",
  whatsappNumber: "914310000000",
  discountRateBps: 1000,
  creditLimitPaise: 500000,
  defaultTheme: {
    primary: "#7e1d2d",
    accent: "#d99a1e",
    surface: "#fbf3e3",
    onSurface: "#2a1a13",
  },
};

export const seedCampaign: Campaign = {
  id: "festival-2026", name: "Festival of sweets", slug: "festival-of-sweets",
  status: "draft", publishedAt: null, publishedBy: null,
  startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
  theme: { primary: "#7e1d2d", accent: "#d99a1e", surface: "#fbf3e3", onSurface: "#fff8e7" },
  hero: {
    title: "A little sweetness, every day",
    subtitle: "Halwa, mysore pak and murukku — made fresh at our counter.",
    imageUrl: image("hero-festive-sweets.jpg"), ctaLabel: "See the menu", ctaHref: "/menu",
  },
  sections: [
    { type: "productCarousel", title: "From the counter", productIds: ["ghee-mysore-pak", "wheat-halwa", "murukku", "jalebi"] },
    { type: "offerGrid", title: "For everyone", offerIds: ["festival-public"] },
    { type: "regularOffers", title: "Extra for regulars" },
    { type: "textBlock", title: "The privilege card", body: "Regular customers settle monthly and get 10% off the full outstanding balance." },
    { type: "banner", title: "Get the app", imageUrl: image("shop-counter.jpg"), href: "/app" },
  ],
  version: 1,
  updatedAt: "2026-01-01T00:00:00Z",
};

// Customer accounts are never bundled: identity comes from Supabase and the
// authoritative role/approval state comes from D1.
