import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/features/customer/pickup_slots.dart";

void main() {
  group("nextPickupSlot", () {
    test("uses today's first slot when it still leaves 30 minutes", () {
      expect(nextPickupSlot(DateTime(2026, 12, 10, 1, 40)), DateTime(2026, 12, 10, 9));
      expect(nextPickupSlot(DateTime(2026, 12, 10, 8, 29)), DateTime(2026, 12, 10, 9));
    });

    test("moves past a slot exactly 30 minutes away", () {
      expect(nextPickupSlot(DateTime(2026, 12, 10, 8, 30)), DateTime(2026, 12, 10, 11));
      expect(nextPickupSlot(DateTime(2026, 12, 10, 16, 36)), DateTime(2026, 12, 10, 18));
    });

    test("rolls over to the next day after the last slot", () {
      expect(nextPickupSlot(DateTime(2026, 12, 10, 20, 0)), DateTime(2026, 12, 11, 9));
      expect(nextPickupSlot(DateTime(2026, 12, 31, 23, 59)), DateTime(2027, 1, 1, 9));
    });
  });

  group("pickupSlotsFor", () {
    test("hides slots that are already past or too close", () {
      final now = DateTime(2026, 12, 10, 16, 36);
      expect(pickupSlotsFor(0, now), [18, 20]);
      expect(pickupSlotsFor(0, DateTime(2026, 12, 10, 20, 0)), isEmpty);
    });

    test("keeps every slot when none has passed", () {
      expect(pickupSlotsFor(0, DateTime(2026, 12, 10, 1, 40)), pickupHours);
    });

    test("later days keep the full counter schedule", () {
      final now = DateTime(2026, 12, 10, 23, 59);
      expect(pickupSlotsFor(1, now), pickupHours);
      expect(pickupSlotsFor(3, now), pickupHours);
    });
  });

  group("pickupDayOffset", () {
    test("compares calendar days, not elapsed hours", () {
      final now = DateTime(2026, 12, 10, 23, 30);
      expect(pickupDayOffset(DateTime(2026, 12, 11, 9), now), 1);
      expect(pickupDayOffset(DateTime(2026, 12, 10, 9), now), 0);
    });

    test("clamps to the four days the sheet shows", () {
      final now = DateTime(2026, 12, 10, 1, 40);
      expect(pickupDayOffset(DateTime(2026, 12, 13, 9), now), 3);
      expect(pickupDayOffset(DateTime(2026, 12, 20, 9), now), 3);
    });
  });

  group("isPickupSlotValid", () {
    test("requires more than 30 minutes of preparation", () {
      final slot = DateTime(2026, 12, 10, 9);
      expect(isPickupSlotValid(slot, DateTime(2026, 12, 10, 1, 40)), isTrue);
      expect(isPickupSlotValid(slot, DateTime(2026, 12, 10, 8, 29)), isTrue);
      expect(isPickupSlotValid(slot, DateTime(2026, 12, 10, 8, 30)), isFalse);
      expect(isPickupSlotValid(slot, DateTime(2026, 12, 10, 8, 31)), isFalse);
    });
  });
}
