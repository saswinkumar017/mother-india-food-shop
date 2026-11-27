import { ok } from "@/lib/api";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export function GET() {
  return ok({ status: "ok", service: "mother-india-api", version: "1.0.0", time: new Date().toISOString() });
}
