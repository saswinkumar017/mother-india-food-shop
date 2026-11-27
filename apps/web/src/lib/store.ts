import { seedCampaign, seedCategories, seedCustomers, seedOffers, seedProducts, seedShop } from "@/lib/seed";
import { deriveBalance, oldestUnpaidAt } from "@/lib/ledger";
import { calculateSettlement, type SettlementMode } from "@/lib/settlement";
import { bestPrice } from "@/lib/pricing";
import type {
  Audience,
  AuditEntry,
  Campaign,
  Category,
  ContentSnapshot,
  Customer,
  LedgerEntry,
  MenuPayload,
  Offer,
  OffersPayload,
  Order,
  OrderStatus,
  Product,
  ShopPayload,
  ShopSettings,
} from "@/lib/types";

interface StoreState {
  categories: Category[];
  products: Product[];
  offers: Offer[];
  campaigns: Campaign[];
  customers: Customer[];
  orders: Order[];
  ledger: LedgerEntry[];
  audit: AuditEntry[];
  settings: ShopSettings;
  snapshots: Record<string, ContentSnapshot<unknown>>;
  idempotency: Record<string, unknown>;
}

function initialState(): StoreState {
  const now = new Date().toISOString();
  const state: StoreState = {
    categories: structuredClone(seedCategories),
    products: structuredClone(seedProducts),
    offers: structuredClone(seedOffers),
    campaigns: structuredClone([seedCampaign]),
    customers: structuredClone(seedCustomers),
    orders: [],
    ledger: [],
    audit: [],
    settings: structuredClone(seedShop),
    snapshots: {},
    idempotency: {},
  };
  state.snapshots.menu = { payload: { categories: state.categories, products: state.products }, version: 1, updatedAt: now };
  state.snapshots.offers = {
    payload: {
      offers: state.offers.filter((offer) => offer.audience === "public"),
      memberOfferCount: state.offers.filter((offer) => offer.audience === "regular").length,
    },
    version: 1,
    updatedAt: now,
  };
  state.snapshots.offers_regular = {
    payload: { offers: state.offers.filter((offer) => offer.audience === "regular") },
    version: 1,
    updatedAt: now,
  };
  state.snapshots.shop = { payload: state.settings, version: 1, updatedAt: now };
  state.snapshots.campaign = { payload: null, version: 1, updatedAt: now };
  return state;
}

declare global {
  var __mifsStore: StoreState | undefined;
}

function state(): StoreState {
  if (!globalThis.__mifsStore) globalThis.__mifsStore = initialState();
  return globalThis.__mifsStore;
}

function bump(name: string, payload: unknown) {
  const current = state().snapshots[name];
  state().snapshots[name] = {
    payload: structuredClone(payload),
    version: (current?.version ?? 0) + 1,
    updatedAt: new Date().toISOString(),
  };
}

function rebuildContent() {
  const s = state();
  bump("menu", { categories: s.categories, products: s.products } satisfies MenuPayload);
  bump("offers", {
    offers: s.offers.filter((offer) => offer.audience === "public"),
    memberOfferCount: s.offers.filter((offer) => offer.audience === "regular").length,
  } satisfies OffersPayload);
  bump("offers_regular", { offers: s.offers.filter((offer) => offer.audience === "regular") });
  bump("shop", s.settings satisfies ShopPayload);
  const active = s.campaigns.find((campaign) => campaign.status === "published") ?? null;
  bump("campaign", active);
}

function audit(input: Omit<AuditEntry, "id" | "at">) {
  state().audit.unshift({ ...input, id: `audit-${state().audit.length + 1}`, at: new Date().toISOString() });
}

function id() {
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`;
}

export function getSnapshot<T>(name: string): ContentSnapshot<T> {
  const snapshot = state().snapshots[name];
  if (!snapshot) throw new Error("snapshot_not_found");
  return structuredClone(snapshot) as ContentSnapshot<T>;
}

export function getMenu(): ContentSnapshot<MenuPayload> {
  return getSnapshot<MenuPayload>("menu");
}
export function getPublicOffers(): ContentSnapshot<OffersPayload> {
  return getSnapshot<OffersPayload>("offers");
}
export function getMemberOffers(): ContentSnapshot<{ offers: Offer[] }> {
  return getSnapshot<{ offers: Offer[] }>("offers_regular");
}
export function getCampaign(): ContentSnapshot<Campaign | null> {
  return getSnapshot<Campaign | null>("campaign");
}
export function getShop(): ContentSnapshot<ShopPayload> {
  return getSnapshot<ShopPayload>("shop");
}

export function getAllOffers(): Offer[] {
  return structuredClone(state().offers);
}
export function listProducts(): Product[] {
  return structuredClone(state().products);
}
export function getProduct(productId: string): Product | undefined {
  return state().products.find((product) => product.id === productId || product.slug === productId);
}
export function listCategories(): Category[] {
  return structuredClone(state().categories);
}

export function listCustomers(): Customer[] {
  return state().customers.map((customer) => ({ ...customer }));
}
export function getCustomer(uid: string): Customer | undefined {
  return state().customers.find((customer) => customer.uid === uid);
}

export function ledgerFor(uid: string): LedgerEntry[] {
  return state().ledger.filter((entry) => entry.userId === uid).map((entry) => ({ ...entry }));
}
export function ordersFor(uid: string): Order[] {
  return state().orders.filter((order) => order.userId === uid).map((order) => ({ ...order }));
}
export function listOrders(status?: OrderStatus): Order[] {
  return state().orders.filter((order) => !status || order.status === status).map((order) => ({ ...order }));
}
export function listAudit(entity?: string): AuditEntry[] {
  return state().audit.filter((entry) => !entity || entry.entity === entity).map((entry) => ({ ...entry }));
}
export function getCampaigns(): Campaign[] {
  return structuredClone(state().campaigns);
}

function syncCustomer(uid: string) {
  const customer = getCustomer(uid);
  if (!customer) return;
  const entries = ledgerFor(uid);
  customer.balancePaise = deriveBalance(entries);
  customer.hasBalance = customer.balancePaise > 0;
  customer.oldestUnpaidAt = oldestUnpaidAt(entries);
  customer.updatedAt = new Date().toISOString();
}

type Actor = { uid: string; name: string; device?: string | null };

export interface CreateOrderInput {
  userId: string;
  items: Array<{ productId: string; qty: number }>;
  pickupAt: string;
  note: string;
  idempotencyKey: string;
}

export function createOrder(input: CreateOrderInput, actor: Actor): { order: Order; replayed: boolean } {
  const existing = state().idempotency[`order:${input.idempotencyKey}`] as Order | undefined;
  if (existing) return { order: structuredClone(existing), replayed: true };

  const customer = getCustomer(input.userId);
  if (!customer || !customer.isActive) throw new Error("customer_not_found");
  const regular = customer.role === "regular";
  const now = new Date().toISOString();
  const offers = state().offers;
  const items = input.items.map((line) => {
    const product = getProduct(line.productId);
    if (!product || !product.isAvailable) throw new Error("product_unavailable");
    if (!Number.isInteger(line.qty) || line.qty <= 0) throw new Error("invalid_quantity");
    const { pricePaise } = bestPrice(product, offers, { isRegular: regular }, new Date(input.pickupAt));
    return { productId: product.id, name: product.name, pricePaise, qty: line.qty, lineTotalPaise: pricePaise * line.qty };
  });
  if (items.length === 0) throw new Error("empty_order");

  const order: Order = {
    id: id(), userId: input.userId, customerName: customer.name, customerPhone: customer.phone,
    items, totalPaise: items.reduce((sum, item) => sum + item.lineTotalPaise, 0),
    status: "placed", pickupAt: input.pickupAt, note: input.note, ledgerEntryId: null,
    idempotencyKey: input.idempotencyKey,
    statusHistory: [{ status: "placed", at: now, by: actor.uid }],
    createdAt: now, updatedAt: now,
  };
  state().orders.unshift(order);
  state().idempotency[`order:${input.idempotencyKey}`] = order;
  audit({ actorUid: actor.uid, actorName: actor.name, action: "order.create", entity: "order", entityId: order.id, summary: `Preorder placed for ${customer.name}`, device: actor.device ?? "web" });
  return { order: structuredClone(order), replayed: false };
}

const allowedTransitions: Record<OrderStatus, OrderStatus[]> = {
  placed: ["confirmed", "cancelled", "rejected"],
  confirmed: ["ready", "cancelled", "rejected"],
  ready: ["completed", "rejected"],
  completed: [],
  cancelled: [],
  rejected: [],
};

export function setOrderStatus(orderId: string, next: OrderStatus, actor: Actor): Order {
  const order = state().orders.find((entry) => entry.id === orderId);
  if (!order) throw new Error("order_not_found");
  if (!allowedTransitions[order.status].includes(next)) throw new Error("invalid_transition");
  const now = new Date().toISOString();
  order.status = next;
  order.statusHistory.push({ status: next, at: now, by: actor.uid });
  order.updatedAt = now;

  if (next === "completed" && !order.ledgerEntryId) {
    const entry: LedgerEntry = {
      id: id(), userId: order.userId, type: "charge", orderId: order.id,
      chargePaise: order.totalPaise, discountPaise: 0, paidPaise: 0,
      balanceAfterPaise: 0, method: null, note: `Order ${order.id}`,
      createdBy: actor.uid, createdByDevice: actor.device ?? "web", createdAt: now,
    };
    state().ledger.unshift(entry);
    order.ledgerEntryId = entry.id;
    syncCustomer(order.userId);
  }

  audit({ actorUid: actor.uid, actorName: actor.name, action: `order.${next}`, entity: "order", entityId: order.id, summary: `Order moved to ${next}`, device: actor.device ?? "web" });
  return structuredClone(order);
}

export interface SettlementInput {
  userId: string;
  mode: SettlementMode;
  paidPaise?: number;
  method: "cash" | "upi";
  note: string;
  idempotencyKey: string;
}

export function createSettlement(input: SettlementInput, actor: Actor): { entry: LedgerEntry; replayed: boolean } {
  const existing = state().idempotency[`settlement:${input.idempotencyKey}`] as LedgerEntry | undefined;
  if (existing) return { entry: structuredClone(existing), replayed: true };

  const customer = getCustomer(input.userId);
  if (!customer) throw new Error("customer_not_found");
  const balance = deriveBalance(ledgerFor(input.userId));
  const result = calculateSettlement(balance, state().settings.discountRateBps, input.mode, input.paidPaise);
  const now = new Date().toISOString();
  const entry: LedgerEntry = {
    id: id(), userId: input.userId, type: "settlement", orderId: null,
    chargePaise: 0, discountPaise: result.discountPaise, paidPaise: result.paidPaise,
    balanceAfterPaise: result.balanceAfterPaise, method: input.method,
    note: input.note, createdBy: actor.uid, createdByDevice: actor.device ?? "web", createdAt: now,
    idempotencyKey: input.idempotencyKey,
  };
  state().ledger.unshift(entry);
  state().idempotency[`settlement:${input.idempotencyKey}`] = entry;
  syncCustomer(input.userId);
  audit({ actorUid: actor.uid, actorName: actor.name, action: "settlement.create", entity: "ledger", entityId: entry.id, summary: `Settlement of ₹${(result.paidPaise / 100).toFixed(2)} for ${customer.name}`, device: actor.device ?? "web" });
  return { entry: structuredClone(entry), replayed: false };
}

export function createAdjustment(input: { userId: string; chargePaise: number; creditPaise: number; note: string }, actor: Actor): LedgerEntry {
  const customer = getCustomer(input.userId);
  if (!customer) throw new Error("customer_not_found");
  if (!input.note.trim()) throw new Error("reason_required");
  if ((input.chargePaise > 0) === (input.creditPaise > 0)) throw new Error("adjustment_must_have_one_side");
  const now = new Date().toISOString();
  const entry: LedgerEntry = {
    id: id(), userId: input.userId, type: "adjustment", orderId: null,
    chargePaise: input.chargePaise, discountPaise: input.creditPaise, paidPaise: 0,
    balanceAfterPaise: 0, method: null, note: input.note,
    createdBy: actor.uid, createdByDevice: actor.device ?? "web", createdAt: now,
  };
  state().ledger.unshift(entry);
  syncCustomer(input.userId);
  entry.balanceAfterPaise = customer.balancePaise;
  audit({ actorUid: actor.uid, actorName: actor.name, action: "ledger.adjust", entity: "ledger", entityId: entry.id, summary: `Adjustment for ${customer.name}: ${input.note}`, device: actor.device ?? "web" });
  return structuredClone(entry);
}

export function saveProduct(product: Product, actor: Actor): Product {
  const index = state().products.findIndex((item) => item.id === product.id);
  if (index < 0) state().products.unshift(product);
  else state().products[index] = product;
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: index < 0 ? "product.create" : "product.update", entity: "product", entityId: product.id, summary: `${product.name} saved`, device: actor.device ?? "web" });
  return structuredClone(product);
}

export function deleteProduct(productId: string, actor: Actor) {
  state().products = state().products.filter((item) => item.id !== productId);
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: "product.delete", entity: "product", entityId: productId, summary: "Product archived", device: actor.device ?? "web" });
}

export function toggleProduct(productId: string, actor: Actor): Product {
  const product = getProduct(productId);
  if (!product) throw new Error("product_not_found");
  product.isAvailable = !product.isAvailable;
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: "product.availability", entity: "product", entityId: productId, summary: `${product.name} availability: ${product.isAvailable}`, device: actor.device ?? "web" });
  return structuredClone(product);
}

export function saveOffer(offer: Offer, actor: Actor): Offer {
  const index = state().offers.findIndex((item) => item.id === offer.id);
  if (index < 0) state().offers.unshift(offer);
  else state().offers[index] = offer;
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: index < 0 ? "offer.create" : "offer.update", entity: "offer", entityId: offer.id, summary: `${offer.title} saved`, device: actor.device ?? "web" });
  return structuredClone(offer);
}

export function deleteOffer(offerId: string, actor: Actor) {
  state().offers = state().offers.filter((item) => item.id !== offerId);
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: "offer.delete", entity: "offer", entityId: offerId, summary: "Offer removed", device: actor.device ?? "web" });
}

export function saveCategory(category: Category, actor: Actor): Category {
  const index = state().categories.findIndex((item) => item.id === category.id);
  if (index < 0) state().categories.unshift(category);
  else state().categories[index] = category;
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: "category.save", entity: "category", entityId: category.id, summary: `${category.name} saved`, device: actor.device ?? "web" });
  return structuredClone(category);
}

export function setCustomerRole(uid: string, isRegular: boolean, actor: Actor): Customer {
  const customer = getCustomer(uid);
  if (!customer) throw new Error("customer_not_found");
  customer.role = "regular";
  customer.isActive = isRegular;
  customer.updatedAt = new Date().toISOString();
  audit({ actorUid: actor.uid, actorName: actor.name, action: isRegular ? "customer.approve" : "customer.revoke", entity: "customer", entityId: uid, summary: `${customer.name} ${isRegular ? "approved" : "revoked"}`, device: actor.device ?? "web" });
  return { ...customer };
}

export function createCustomer(input: { name: string; phone: string }, actor: Actor): Customer {
  const customer: Customer = {
    uid: id(), name: input.name, phone: input.phone, role: "regular", isActive: false,
    balancePaise: 0, hasBalance: false, oldestUnpaidAt: null, mustChangePassword: true,
    createdAt: new Date().toISOString(), updatedAt: new Date().toISOString(),
  };
  state().customers.unshift(customer);
  audit({ actorUid: actor.uid, actorName: actor.name, action: "customer.create", entity: "customer", entityId: customer.uid, summary: `${customer.name} created, awaiting approval`, device: actor.device ?? "web" });
  return { ...customer };
}

/** A self-registered Firebase user starts pending; in-person approval still grants member rights. */
export function provisionCustomer(uid: string, name: string, phone = ""): Customer {
  const existing = getCustomer(uid);
  if (existing) return { ...existing };
  const customer: Customer = {
    uid, name, phone, role: "regular", isActive: false,
    balancePaise: 0, hasBalance: false, oldestUnpaidAt: null, mustChangePassword: false,
    createdAt: new Date().toISOString(), updatedAt: new Date().toISOString(),
  };
  state().customers.unshift(customer);
  audit({ actorUid: uid, actorName: name, action: "customer.register", entity: "customer", entityId: uid, summary: `${name} registered and awaiting approval`, device: "web" });
  return { ...customer };
}

export function saveShop(settings: ShopSettings, actor: Actor): ShopSettings {
  state().settings = structuredClone(settings);
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: "settings.update", entity: "settings", entityId: "shop", summary: "Shop settings updated", device: actor.device ?? "web" });
  return structuredClone(settings);
}

export function saveCampaign(campaign: Campaign, actor: Actor): Campaign {
  const index = state().campaigns.findIndex((item) => item.id === campaign.id);
  if (index < 0) state().campaigns.unshift(campaign);
  else state().campaigns[index] = campaign;
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: "campaign.save", entity: "campaign", entityId: campaign.id, summary: `${campaign.name} saved`, device: actor.device ?? "web" });
  return structuredClone(campaign);
}

export function publishCampaign(campaignId: string, actor: Actor, publish: boolean): Campaign {
  const campaign = state().campaigns.find((item) => item.id === campaignId);
  if (!campaign) throw new Error("campaign_not_found");
  const now = new Date().toISOString();
  if (publish) {
    state().campaigns.forEach((item) => {
      if (item.id !== campaignId && item.status === "published") {
        item.status = "draft";
        item.publishedAt = null;
      }
    });
    campaign.status = "published";
    campaign.publishedAt = now;
    campaign.publishedBy = actor.uid;
    campaign.version += 1;
  } else {
    campaign.status = "draft";
    campaign.publishedAt = null;
  }
  campaign.updatedAt = now;
  rebuildContent();
  audit({ actorUid: actor.uid, actorName: actor.name, action: publish ? "campaign.publish" : "campaign.unpublish", entity: "campaign", entityId: campaignId, summary: `${campaign.name} ${publish ? "published" : "unpublished"}`, device: actor.device ?? "web" });
  return structuredClone(campaign);
}

export function dashboard() {
  const s = state();
  const today = new Date().toISOString().slice(0, 10);
  const todayOrders = s.orders.filter((order) => order.createdAt.slice(0, 10) === today);
  const outstanding = s.customers.reduce((sum, customer) => sum + deriveBalance(ledgerFor(customer.uid)), 0);
  return {
    todayOrders: todayOrders.length,
    todayRevenuePaise: todayOrders.reduce((sum, order) => sum + order.totalPaise, 0),
    totalOutstandingPaise: outstanding,
    pendingApprovals: s.customers.filter((customer) => !customer.isActive).length,
    recentSettlements: s.ledger.filter((entry) => entry.type === "settlement").slice(0, 5),
  };
}

export function previewOffers(audience: Audience) {
  return audience === "regular" ? getAllOffers() : getPublicOffers().payload.offers;
}
