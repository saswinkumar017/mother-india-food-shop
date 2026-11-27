import type {
  Campaign,
  Category,
  Customer,
  Offer,
  Product,
  ShopSettings,
} from "@/lib/types";
import { sheetProducts } from "@/lib/menu-from-sheets";

export const seedCategories: Category[] = [
  { id: "sweets", slug: "sweets", name: "Special Sweets", nameTa: "சிறப்பு இனிப்புகள்", sortOrder: 1, isActive: true },
  { id: "halwa", slug: "halwa", name: "Halwa Family", nameTa: "ஹல்வா குடும்பம்", sortOrder: 2, isActive: true },
  { id: "savouries", slug: "savouries", name: "Murukku & Savouries", nameTa: "முறுக்கு & காரங்கள்", sortOrder: 3, isActive: true },
  { id: "bakery", slug: "bakery", name: "Bakery", nameTa: "பேக்கரி", sortOrder: 4, isActive: true },
];

const image = (name: string) => `/images/${name}`;

export const seedProducts: Product[] = [
  {
    id: "ghee-mysore-pak", slug: "ghee-mysore-pak", name: "Ghee Mysore Pak", nameTa: "நெய் மைசூர் பாக்",
    description: "Soft, ghee-rich Mysore pak made fresh every morning.",
    descriptionTa: "ஒவ்வொரு காலையும் புதிதாக தயாரிக்கப்படும் மென்மையான நெய் மைசூர் பாக்.",
    categoryId: "sweets", pricePaise: 11500, regularPricePaise: 10500,
    imageUrl: image("mysore-pak.jpg"), isAvailable: true, sortOrder: 1, tags: ["ghee", "sweet"], isFeatured: true,
  },
  {
    id: "diwali-laddu", slug: "diwali-laddu", name: "Festive Laddu", nameTa: "பண்டிகை லட்டு",
    description: "Hand-rolled laddu with roasted gram and cardamom.",
    descriptionTa: "வறுத்த பருப்பு மற்றும் ஏலக்காய் சேர்த்த கைகளால் உருட்டிய லட்டு.",
    categoryId: "sweets", pricePaise: 9000, regularPricePaise: 8200,
    imageUrl: image("laddu.jpg"), isAvailable: true, sortOrder: 2, tags: ["festive", "laddu"], isFeatured: true,
  },
  {
    id: "wheat-halwa", slug: "wheat-halwa", name: "Wheat Halwa", nameTa: "கோதுமை அல்வா",
    description: "Slow-cooked wheat halwa with cashews and ghee.",
    descriptionTa: "முந்திரி மற்றும் நெய் சேர்த்து மெதுவாக சமைக்கப்பட்ட கோதுமை அல்வா.",
    categoryId: "halwa", pricePaise: 10000, regularPricePaise: 9000,
    imageUrl: image("halwa-wheat.jpg"), isAvailable: true, sortOrder: 3, tags: ["halwa", "ghee"], isFeatured: true,
  },
  {
    id: "carrot-halwa", slug: "carrot-halwa", name: "Carrot Halwa", nameTa: "காரட் அல்வா",
    description: "Rich carrot halwa with milk, ghee, and nuts.",
    descriptionTa: "பால், நெய், பருப்பு சேர்த்த கெட்டியான காரட் அல்வா.",
    categoryId: "halwa", pricePaise: 12500, regularPricePaise: 11500,
    imageUrl: image("halwa-carrot.jpg"), isAvailable: true, sortOrder: 4, tags: ["halwa", "milk"], isFeatured: false,
  },
  {
    id: "moong-dal-halwa", slug: "moong-dal-halwa", name: "Moong Dal Halwa", nameTa: "பாசிப்பருப்பு அல்வா",
    description: "Roasted lentils and ghee, cooked until deeply golden.",
    descriptionTa: "வறுத்த பாசிப்பருப்பும் நெயும் பொன்னிறமாகும் வரை சமைக்கப்பட்ட அல்வா.",
    categoryId: "halwa", pricePaise: 14000, regularPricePaise: 12800,
    imageUrl: image("halwa-moong.jpg"), isAvailable: true, sortOrder: 5, tags: ["halwa", "lentil"], isFeatured: false,
  },
  {
    id: "badam-halwa", slug: "badam-halwa", name: "Badam Halwa", nameTa: "பாதாம் அல்வா",
    description: "Almond-rich halwa with raisins and a little ghee.",
    descriptionTa: "பாதாம், உலர்ந்த திராட்சை, சிறிது நெய் சேர்த்த அல்வா.",
    categoryId: "halwa", pricePaise: 16000, regularPricePaise: 14800,
    imageUrl: image("halwa-badam.jpg"), isAvailable: true, sortOrder: 6, tags: ["halwa", "almond"], isFeatured: false,
  },
  {
    id: "cashew-pakkoda", slug: "cashew-pakkoda", name: "Cashew Pakkoda", nameTa: "முந்திரி பக்கோடா",
    description: "Crispy savoury clusters loaded with cashews.",
    descriptionTa: "முந்திரி நிரம்பிய மொறுமொறுப்பான பக்கோடா.",
    categoryId: "savouries", pricePaise: 20000, regularPricePaise: 18500,
    imageUrl: image("pakoda.jpg"), isAvailable: true, sortOrder: 7, tags: ["savoury", "cashew"], isFeatured: true,
  },
  {
    id: "murukku", slug: "murukku", name: "Hand-twisted Murukku", nameTa: "கை முறுக்கு",
    description: "Rice and lentil flour twists, fried in small batches.",
    descriptionTa: "அரிசி, பருப்பு மாவால் கைகளால் பிழிந்து சிறு தொகுப்புகளாக பொரித்த முறுக்கு.",
    categoryId: "savouries", pricePaise: 11000, regularPricePaise: 10000,
    imageUrl: image("murukku.jpg"), isAvailable: true, sortOrder: 8, tags: ["savoury", "murukku"], isFeatured: false,
  },
  {
    id: "special-mixture", slug: "special-mixture", name: "Special Mixture", nameTa: "சிறப்பு மிக்சர்",
    description: "House mixture with peanuts, sev, and curry leaf.",
    descriptionTa: "கடலை, சேவ், கறிவேப்பிலை சேர்ந்த வீட்டு சிறப்பு மிக்சர்.",
    categoryId: "savouries", pricePaise: 8500, regularPricePaise: 7800,
    imageUrl: image("mixture.jpg"), isAvailable: true, sortOrder: 9, tags: ["savoury", "mixture"], isFeatured: false,
  },
  {
    id: "special-cookies", slug: "special-cookies", name: "Special Cookies", nameTa: "சிறப்பு குக்கீஸ்",
    description: "Buttery bakery cookies baked in small batches.",
    descriptionTa: "சிறிய தொகுப்புகளாக சுடப்படும் பட்டர் குக்கீஸ்.",
    categoryId: "bakery", pricePaise: 10000, regularPricePaise: 9200,
    imageUrl: image("cookies.jpg"), isAvailable: true, sortOrder: 10, tags: ["bakery", "cookie"], isFeatured: false,
  },
  {
    id: "sweet-bread", slug: "sweet-bread", name: "Sweet Bread", nameTa: "இனிப்பு பிரெட்",
    description: "Soft sweet bread for breakfast and tea.",
    descriptionTa: "காலை உணவு மற்றும் தேநீருக்கு மென்மையான இனிப்பு பிரெட்.",
    categoryId: "bakery", pricePaise: 4000, regularPricePaise: 3600,
    imageUrl: image("sweet-bread.jpg"), isAvailable: true, sortOrder: 11, tags: ["bread", "bakery"], isFeatured: false,
  },
  {
    id: "jalebi", slug: "jalebi", name: "Fresh Jalebi", nameTa: "புது ஜிலேபி",
    description: "Crisp, syrup-soaked jalebi made through the day.",
    descriptionTa: "நாள் முழுவதும் புதிதாக சுட்டு சீரோப்பில் மூழ்கடக்கப்பட்ட ஜிலேபி.",
    categoryId: "sweets", pricePaise: 8000, regularPricePaise: 7200,
    imageUrl: image("hero-jalebi.jpg"), isAvailable: true, sortOrder: 12, tags: ["festive", "jalebi"], isFeatured: false,
  },
  ...sheetProducts,
];

export const seedOffers: Offer[] = [
  {
    id: "festival-public", title: "Festival sweetness", titleTa: "பண்டிகை இனிப்பு",
    description: "10% off on all sweets during the festival window.", audience: "public",
    kind: "percent", percentBps: 1000, flatOffPaise: null, productIds: [],
    startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
    isActive: true, bannerImageUrl: image("hero-festive-sweets.jpg"), sortOrder: 1,
  },
  {
    id: "regular-halwa", title: "Regulars' halwa treat", titleTa: "நிரந்தர வாடிக்கையாளர்களுக்கு அல்வா",
    description: "An extra 5% on the halwa family, just for regulars.", audience: "regular",
    kind: "percent", percentBps: 500, flatOffPaise: null, productIds: ["wheat-halwa", "carrot-halwa", "moong-dal-halwa", "badam-halwa"],
    startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
    isActive: true, bannerImageUrl: image("halwa-carrot.jpg"), sortOrder: 2,
  },
  {
    id: "regular-mysore", title: "Mysore pak for members", titleTa: "உறுப்பினர்களுக்கு மைசூர் பாக்",
    description: "Flat ₹10 off a 250 g pack of ghee Mysore pak.", audience: "regular",
    kind: "flat", percentBps: null, flatOffPaise: 1000, productIds: ["ghee-mysore-pak"],
    startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
    isActive: true, bannerImageUrl: image("mysore-pak.jpg"), sortOrder: 3,
  },
];

export const seedShop: ShopSettings = {
  name: "Mother India Food Shop",
  phone: "+91 00000 00000",
  address: "Shop address to be confirmed",
  hours: "Daily, 8:00 AM – 9:00 PM",
  mapUrl: "https://maps.google.com/?q=Mother+India+Food+Shop",
  appDownloadUrl: "/app",
  whatsappNumber: "+910000000000",
  discountRateBps: 1000,
  creditLimitPaise: 500000,
  defaultTheme: {
    primary: "#a5121f",
    accent: "#e6a41c",
    surface: "#fbf4e6",
    onSurface: "#fff8e7",
  },
};

export const seedCampaign: Campaign = {
  id: "festival-2026", name: "Festival of sweets", slug: "festival-of-sweets",
  status: "draft", publishedAt: null, publishedBy: null,
  startsAt: "2020-01-01T00:00:00+05:30", endsAt: "2099-12-31T23:59:59+05:30",
  theme: { primary: "#a5121f", accent: "#e6a41c", surface: "#fbf4e6", onSurface: "#fff8e7" },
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

export const seedCustomers: Customer[] = [
  {
    uid: "demo-regular", name: "Demo Regular", phone: "9000000001", role: "regular", isActive: true,
    balancePaise: 0, hasBalance: false, oldestUnpaidAt: null, mustChangePassword: false,
    createdAt: "2026-01-01T00:00:00Z", updatedAt: "2026-01-01T00:00:00Z",
  },
  {
    uid: "demo-admin", name: "Shop Owner", phone: "9000000002", role: "admin", isActive: true,
    balancePaise: 0, hasBalance: false, oldestUnpaidAt: null, mustChangePassword: false,
    createdAt: "2026-01-01T00:00:00Z", updatedAt: "2026-01-01T00:00:00Z",
  },
];
