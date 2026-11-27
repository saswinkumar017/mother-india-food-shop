import { createHmac } from "node:crypto";
import type { NextRequest } from "next/server";
import { fail, ok } from "@/lib/api";
import { getSession } from "@/lib/auth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(request: NextRequest) {
  const session = await getSession(request);
  if (!session.isAdmin) return fail("forbidden_admin", "Admin only", 403);
  const apiKey = process.env.CLOUDINARY_API_KEY;
  const apiSecret = process.env.CLOUDINARY_API_SECRET;
  const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
  if (!apiKey || !apiSecret || !cloudName) {
    return fail("uploads_not_configured", "Cloudinary credentials are not configured", 503);
  }
  const timestamp = Math.floor(Date.now() / 1000);
  const folder = "mother-india/products";
  const signature = createHmac("sha256", apiSecret)
    .update(`folder=${folder}&timestamp=${timestamp}`)
    .digest("hex");
  return ok({ cloudName, apiKey, timestamp, folder, signature });
}
