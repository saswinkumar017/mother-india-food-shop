import { ok } from "@/lib/api";
import { getMenu } from "@/lib/store";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export function GET() {
  return ok(getMenu().payload);
}
