/// Counter pickup hours, shared by the basket and the slot sheet.
const pickupHours = <int>[9, 11, 13, 16, 18, 20];

/// How many minutes the counter needs before a pickup can be ready.
const pickupPreparationMinutes = 30;

/// The next counter slot that still leaves [pickupPreparationMinutes] to
/// prepare. After the last slot the first slot of the next day is used, never
/// a late-night pickup.
DateTime nextPickupSlot(DateTime now) {
  final earliest = now.add(const Duration(minutes: pickupPreparationMinutes));
  for (final hour in pickupHours) {
    final candidate = DateTime(now.year, now.month, now.day, hour);
    if (candidate.isAfter(earliest)) return candidate;
  }
  final tomorrow = now.add(const Duration(days: 1));
  return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, pickupHours.first);
}

/// Counter slots for a day offset from [now]. Past slots are not offered for
/// today; later days keep the full counter schedule.
List<int> pickupSlotsFor(int dayOffset, DateTime now) {
  if (dayOffset != 0) return pickupHours;
  final cutoff = now.add(const Duration(minutes: pickupPreparationMinutes));
  return pickupHours
      .where((hour) => DateTime(now.year, now.month, now.day, hour).isAfter(cutoff))
      .toList(growable: false);
}

/// Calendar-day offset of [initial] from [now], clamped to the four days the
/// sheet shows. Comparing calendar days matters: tomorrow 9 AM is often less
/// than 24 hours away and would otherwise count as "today".
int pickupDayOffset(DateTime initial, DateTime now) {
  final days = DateTime(initial.year, initial.month, initial.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;
  return days.clamp(0, 3);
}

/// A slot is usable only while it is more than [pickupPreparationMinutes] away.
bool isPickupSlotValid(DateTime slot, DateTime now) =>
    slot.isAfter(now.add(const Duration(minutes: pickupPreparationMinutes)));
