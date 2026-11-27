export type Audience = "public" | "regular";

export interface Category {
  id: string;
  slug: string;
  name: string;
  nameTa: string;
  sortOrder: number;
  isActive: boolean;
}

export interface Product {
  id: string;
  slug: string;
  name: string;
  nameTa: string;
  description: string;
  descriptionTa: string;
  categoryId: string;
  pricePaise: number;
  regularPricePaise: number | null;
  imageUrl: string;
  isAvailable: boolean;
  sortOrder: number;
  tags: string[];
  isFeatured: boolean;
}

export interface Offer {
  id: string;
  title: string;
  titleTa: string;
  description: string;
  audience: Audience;
  kind: "percent" | "flat";
  percentBps: number | null;
  flatOffPaise: number | null;
  productIds: string[];
  startsAt: string;
  endsAt: string;
  isActive: boolean;
  bannerImageUrl: string;
  sortOrder: number;
}

export type CampaignSection =
  | { type: "productCarousel"; title: string; productIds: string[] }
  | { type: "offerGrid"; title: string; offerIds: string[] }
  | { type: "regularOffers"; title: string }
  | { type: "banner"; title: string; imageUrl: string; href: string }
  | { type: "textBlock"; title: string; body: string };

export interface Theme {
  primary: string;
  accent: string;
  surface: string;
  onSurface: string;
}

export interface Campaign {
  id: string;
  name: string;
  slug: string;
  status: "draft" | "published";
  publishedAt: string | null;
  publishedBy: string | null;
  startsAt: string;
  endsAt: string;
  theme: Theme;
  hero: { title: string; subtitle: string; imageUrl: string; ctaLabel: string; ctaHref: string };
  sections: CampaignSection[];
  version: number;
  updatedAt: string;
}

export interface ShopSettings {
  name: string;
  phone: string;
  address: string;
  hours: string;
  mapUrl: string;
  appDownloadUrl: string;
  whatsappNumber: string;
  discountRateBps: number;
  creditLimitPaise: number;
  defaultTheme: Theme;
}

export interface MenuPayload {
  categories: Category[];
  products: Product[];
}

export interface OffersPayload {
  offers: Offer[];
  memberOfferCount: number;
}

export type ShopPayload = ShopSettings;

export interface ContentSnapshot<T> {
  payload: T;
  version: number;
  updatedAt: string;
}

export type LedgerType = "charge" | "settlement" | "adjustment";

export interface LedgerEntry {
  id: string;
  userId: string;
  type: LedgerType;
  orderId: string | null;
  chargePaise: number;
  discountPaise: number;
  paidPaise: number;
  balanceAfterPaise: number;
  method: "cash" | "upi" | null;
  note: string;
  createdBy: string;
  createdByDevice: string | null;
  createdAt: string;
  idempotencyKey?: string;
}

export type OrderStatus = "placed" | "confirmed" | "ready" | "completed" | "cancelled" | "rejected";

export interface Order {
  id: string;
  userId: string;
  customerName: string;
  customerPhone: string;
  items: Array<{ productId: string; name: string; pricePaise: number; qty: number; lineTotalPaise: number }>;
  totalPaise: number;
  status: OrderStatus;
  pickupAt: string;
  note: string;
  ledgerEntryId: string | null;
  idempotencyKey: string;
  statusHistory: Array<{ status: OrderStatus; at: string; by: string }>;
  createdAt: string;
  updatedAt: string;
}

export interface Customer {
  uid: string;
  name: string;
  phone: string;
  role: "regular" | "admin";
  isActive: boolean;
  balancePaise: number;
  hasBalance: boolean;
  oldestUnpaidAt: string | null;
  mustChangePassword: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface AuditEntry {
  id: string;
  actorUid: string;
  actorName: string;
  action: string;
  entity: string;
  entityId: string;
  summary: string;
  device: string;
  at: string;
}

export interface StatementLine extends LedgerEntry {
  runningBalancePaise: number;
}
