import { z } from "zod";

export const orderSchema = z.object({
  userId: z.string().min(1),
  items: z.array(z.object({ productId: z.string().min(1), qty: z.number().int().positive() })).min(1),
  pickupAt: z.string().min(1),
  note: z.string().max(500).default(""),
});

export const statusSchema = z.object({
  status: z.enum(["placed", "confirmed", "ready", "completed", "cancelled", "rejected"]),
});

export const settlementSchema = z.object({
  userId: z.string().min(1),
  mode: z.enum(["full", "partial"]),
  paidPaise: z.number().int().positive().optional(),
  method: z.enum(["cash", "upi"]),
  note: z.string().max(300).default(""),
});

export const adjustmentSchema = z.object({
  userId: z.string().min(1),
  chargePaise: z.number().int().nonnegative().default(0),
  creditPaise: z.number().int().nonnegative().default(0),
  note: z.string().min(1).max(300),
});

export const productSchema = z.object({
  id: z.string().min(1),
  slug: z.string().min(1),
  name: z.string().min(1),
  nameTa: z.string().default(""),
  description: z.string().default(""),
  descriptionTa: z.string().default(""),
  categoryId: z.string().min(1),
  pricePaise: z.number().int().nonnegative(),
  regularPricePaise: z.number().int().nonnegative().nullable().default(null),
  imageUrl: z.string().min(1),
  isAvailable: z.boolean().default(true),
  sortOrder: z.number().int().default(0),
  tags: z.array(z.string()).default([]),
  isFeatured: z.boolean().default(false),
});

export const offerSchema = z.object({
  id: z.string().min(1),
  title: z.string().min(1),
  titleTa: z.string().default(""),
  description: z.string().default(""),
  audience: z.enum(["public", "regular"]),
  kind: z.enum(["percent", "flat"]),
  percentBps: z.number().int().min(0).max(10000).nullable().default(null),
  flatOffPaise: z.number().int().nonnegative().nullable().default(null),
  productIds: z.array(z.string()).default([]),
  startsAt: z.string().min(1),
  endsAt: z.string().min(1),
  isActive: z.boolean().default(true),
  bannerImageUrl: z.string().default(""),
  sortOrder: z.number().int().default(0),
});

export const categorySchema = z.object({
  id: z.string().min(1),
  slug: z.string().min(1),
  name: z.string().min(1),
  nameTa: z.string().default(""),
  sortOrder: z.number().int().default(0),
  isActive: z.boolean().default(true),
});

export const customerSchema = z.object({ name: z.string().min(1), phone: z.string().min(1) });
export const customerUpdateSchema = z.object({
  name: z.string().min(1).optional(),
  phone: z.string().min(1).optional(),
  isActive: z.boolean().optional(),
});
export const campaignSchema = z.object({
  id: z.string().min(1),
  name: z.string().min(1),
  slug: z.string().min(1),
  startsAt: z.string().min(1),
  endsAt: z.string().min(1),
  theme: z.object({ primary: z.string(), accent: z.string(), surface: z.string(), onSurface: z.string() }),
  hero: z.object({ title: z.string(), subtitle: z.string(), imageUrl: z.string(), ctaLabel: z.string(), ctaHref: z.string() }),
  sections: z.array(z.record(z.string(), z.unknown())),
});
export const settingsSchema = z.object({
  name: z.string().min(1), phone: z.string().min(1), address: z.string().min(1), hours: z.string().min(1),
  mapUrl: z.string().default(""), appDownloadUrl: z.string().default(""), whatsappNumber: z.string().min(1),
  discountRateBps: z.number().int().min(0).max(10000), creditLimitPaise: z.number().int().nonnegative(),
  defaultTheme: z.object({ primary: z.string(), accent: z.string(), surface: z.string(), onSurface: z.string() }),
});
