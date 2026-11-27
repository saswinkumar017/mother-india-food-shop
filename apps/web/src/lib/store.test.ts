import { beforeEach, describe, expect, it } from "vitest";
import {
  createOrder, createSettlement, getCampaign, getCustomer, getMenu, publishCampaign,
  setCustomerRole, setOrderStatus, saveProduct, provisionCustomer,
} from "@/lib/store";
import { deriveBalance } from "@/lib/ledger";
import { ledgerFor, listProducts } from "@/lib/store";

const actor = { uid: "demo-admin", name: "Shop Owner", device: "web" };

beforeEach(() => {
  (globalThis as { __mifsStore?: unknown }).__mifsStore = undefined;
});

describe("ledger lifecycle", () => {
  it("approve → preorder → complete → charge → settle → zero with idempotency", () => {
    const customer = getCustomer("demo-regular")!;
    expect(customer.isActive).toBe(true);

    const first = createOrder({
      userId: customer.uid,
      items: [{ productId: "wheat-halwa", qty: 2 }],
      pickupAt: "2026-12-01T10:00:00+05:30",
      note: "",
      idempotencyKey: "key-1",
    }, actor);
    const replay = createOrder({
      userId: customer.uid,
      items: [{ productId: "wheat-halwa", qty: 2 }],
      pickupAt: "2026-12-01T10:00:00+05:30",
      note: "",
      idempotencyKey: "key-1",
    }, actor);
    expect(replay.replayed).toBe(true);
    expect(replay.order.id).toBe(first.order.id);

    setOrderStatus(first.order.id, "confirmed", actor);
    setOrderStatus(first.order.id, "ready", actor);
    const completed = setOrderStatus(first.order.id, "completed", actor);
    expect(completed.ledgerEntryId).toBeTruthy();
    expect(getCustomer(customer.uid)!.balancePaise).toBe(completed.totalPaise);

    const settlement = createSettlement({
      userId: customer.uid, mode: "full", method: "cash", note: "", idempotencyKey: "key-2",
    }, actor);
    expect(settlement.entry.discountPaise).toBe(Math.floor(completed.totalPaise * 0.1));
    expect(getCustomer(customer.uid)!.balancePaise).toBe(0);

    const replaySettlement = createSettlement({
      userId: customer.uid, mode: "full", method: "cash", note: "", idempotencyKey: "key-2",
    }, actor);
    expect(replaySettlement.replayed).toBe(true);
    expect(deriveBalance(ledgerFor(customer.uid))).toBe(0);
  });

  it("provisions a self-registered Firebase user as pending approval", () => {
    const customer = provisionCustomer("new-uid", "New User", "9000000003");
    expect(customer.role).toBe("regular");
    expect(customer.isActive).toBe(false);
    expect(getCustomer("new-uid")?.name).toBe("New User");
    expect(provisionCustomer("new-uid", "New User", "9000000003").uid).toBe("new-uid");
  });

  it("revoking a regular removes member access at the next check", () => {
    setCustomerRole("demo-regular", false, actor);
    expect(getCustomer("demo-regular")!.isActive).toBe(false);
  });

  it("publishing a campaign updates the snapshot and unpublish reverts it", () => {
    expect(getCampaign().payload).toBeNull();
    publishCampaign("festival-2026", actor, true);
    expect(getCampaign().payload?.status).toBe("published");
    publishCampaign("festival-2026", actor, false);
    expect(getCampaign().payload).toBeNull();
  });

  it("rebuilds the menu snapshot when a product changes", () => {
    const before = getMenu().version;
    const product = listProducts()[0];
    saveProduct({ ...product, name: "Updated pak" }, actor);
    expect(getMenu().version).toBeGreaterThan(before);
    expect(getMenu().payload.products[0].name).toBe("Updated pak");
  });
});
