/// Contact, hours and payment helpers shared by the customer and admin screens.
///
/// The bundled seed and the dev database ship with obviously fake numbers
/// (`+91 431 000 0000`, WhatsApp `914310000000`). Until the owner publishes
/// the real shop number, the app must not render those as tappable targets.
library;

/// True when [phone] is missing, too short, or ends in a long run of zeros.
bool isPlaceholderPhone(String? phone) {
  if (phone == null) return true;
  final digits = phone.replaceAll(RegExp(r"[^\d]"), "");
  if (digits.length < 7) return true;
  return RegExp(r"0{6,}$").hasMatch(digits);
}

/// Dial digits for the shop's phone number, or null when the stored value is
/// missing, a placeholder, or not a usable Indian number (10 digits, an
/// 11-digit number with a trunk `0`, or a 12-digit number with `91`).
String? shopPhoneDialDigits(String? phone) {
  if (isPlaceholderPhone(phone)) return null;
  final digits = (phone ?? "").replaceAll(RegExp(r"[^\d]"), "");
  if (digits.length == 10) return digits;
  if (digits.length == 11 && digits.startsWith("0")) return digits;
  if (digits.length == 12 && digits.startsWith("91")) return digits;
  return null;
}

/// True when [phone] can be shown as a tappable call target.
bool isValidShopPhone(String? phone) => shopPhoneDialDigits(phone) != null;

/// Dial digits for WhatsApp, or null when the number is missing/placeholder.
///
/// Indian numbers are stored without a country code in the shop settings, so
/// a bare 10-digit number gets `91` prefixed. Numbers that already carry a
/// country code are used as they are.
String? whatsappDialDigits(String? number) {
  final digits = (number ?? "").replaceAll(RegExp(r"[^\d]"), "");
  if (digits.length < 10 || isPlaceholderPhone(number)) return null;
  return digits.length == 10 ? "91$digits" : digits;
}

/// True when [number] is a complete Indian WhatsApp number for the shop form:
/// 10 digits, 11 digits with a trunk `0`, or 12 digits with `91`.
bool isValidShopWhatsapp(String? number) {
  if (isPlaceholderPhone(number)) return false;
  final digits = (number ?? "").replaceAll(RegExp(r"[^\d]"), "");
  if (digits.length == 10) return true;
  if (digits.length == 11 && digits.startsWith("0")) return true;
  if (digits.length == 12 && digits.startsWith("91")) return true;
  return false;
}

String _waMeLink(String digits, String? message) {
  final text = (message ?? "").trim();
  return "https://wa.me/$digits${text.isEmpty ? "" : "?text=${Uri.encodeComponent(text)}"}";
}

/// `https://wa.me/...` link with an optional prefilled message, or empty when
/// the number is not usable. Callers must keep the message free of personal
/// data: no names, phone numbers or amounts.
String whatsappLink(String? number, {String? message}) {
  final digits = whatsappDialDigits(number);
  if (digits == null) return "";
  return _waMeLink(digits, message);
}

/// Optional WhatsApp redirect number for a test build, supplied at compile
/// time with `--dart-define=WHATSAPP_TEST_NUMBER=917806802873`. Empty in normal
/// builds, so the shop's published contact stays untouched.
const whatsappTestNumber = String.fromEnvironment("WHATSAPP_TEST_NUMBER", defaultValue: "");

/// Digits the customer app should actually open for WhatsApp: the test-build
/// override when one is configured and usable, otherwise the shop's published
/// number. Returns null when neither is usable so the action stays hidden.
String? whatsappTargetDigits(String? publishedNumber, {String? testOverride = whatsappTestNumber}) {
  return whatsappDialDigits(testOverride) ?? whatsappDialDigits(publishedNumber);
}

/// Customer-facing `https://wa.me/...` link for the shop, honoring the
/// build-time test redirect without changing the stored shop contact.
String whatsappContactLink(String? publishedNumber, {String? message, String? testOverride = whatsappTestNumber}) {
  final digits = whatsappTargetDigits(publishedNumber, testOverride: testOverride);
  if (digits == null) return "";
  return _waMeLink(digits, message);
}

/// Best-effort open/closed state for the daily hours line shown on Visit.
class ShopOpenStatus {
  const ShopOpenStatus({required this.isOpen, required this.label});

  final bool isOpen;
  final String label;
}

final _dailyHoursPattern = RegExp(
  r"(\d{1,2})(?::(\d{2}))?\s*([ap])\.?m\.?\s*(?:-|–|—|\bto\b)\s*(\d{1,2})(?::(\d{2}))?\s*([ap])\.?m\.?",
  caseSensitive: false,
);

final _dailyDaysPattern = RegExp(
  r"daily|every\s*day|all\s*days|7\s*days|mon(?:day)?\s*(?:-|–|—|\bto\b)\s*sun(?:day)?",
  caseSensitive: false,
);

String _clockLabel(int hour24, int minute) {
  final suffix = hour24 >= 12 ? "PM" : "AM";
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return "$hour12:${minute.toString().padLeft(2, "0")} $suffix";
}

/// Reads a single daily time range such as `Daily, 8:00 AM - 9:00 PM` and
/// returns whether the shop is open right now in Indian Standard Time.
///
/// Returns null for free-text schedules that are not a single daily range, so
/// callers keep showing the owner's hours without guessing.
ShopOpenStatus? shopOpenStatus(String? hours, {DateTime? now}) {
  final text = (hours ?? "").trim();
  if (text.isEmpty || !_dailyDaysPattern.hasMatch(text)) return null;
  final match = _dailyHoursPattern.firstMatch(text);
  if (match == null) return null;
  final startHour = int.parse(match.group(1)!);
  final startMinute = int.parse(match.group(2) ?? "0");
  final endHour = int.parse(match.group(4)!);
  final endMinute = int.parse(match.group(5) ?? "0");
  if (startHour < 1 || startHour > 12 || endHour < 1 || endHour > 12) return null;
  if (startMinute > 59 || endMinute > 59) return null;

  int to24(int hour, String meridiem) {
    final base = hour % 12;
    return meridiem.toLowerCase() == "p" ? base + 12 : base;
  }

  final start = to24(startHour, match.group(3)!) * 60 + startMinute;
  final end = to24(endHour, match.group(6)!) * 60 + endMinute;
  if (start == end) return null;
  final opensLabel = _clockLabel(to24(startHour, match.group(3)!), startMinute);
  final closesLabel = _clockLabel(to24(endHour, match.group(6)!), endMinute);
  final ist = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));
  final current = ist.hour * 60 + ist.minute;
  final overnight = end <= start;
  final isOpen = overnight
      ? current >= start || current < end
      : current >= start && current < end;
  return ShopOpenStatus(
    isOpen: isOpen,
    label: isOpen ? "Open now · closes $closesLabel" : "Closed now · opens $opensLabel",
  );
}

final _upiPattern = RegExp(r"^[A-Za-z0-9._-]{2,}@[A-Za-z]{2,}$");

/// True for a single-`@` VPA such as `name@bank`.
bool isValidUpiId(String? value) {
  final text = (value ?? "").trim();
  return _upiPattern.hasMatch(text);
}

/// A `upi://pay` intent with the payee, amount and order reference.
/// The app never records a payment from the redirect; staff confirm at the counter.
String upiPayUri({
  required String upiId,
  required String payeeName,
  String note = "",
  int? amountPaise,
  String reference = "",
}) {
  final referenceId = _upiReference(reference);
  final amountRupees = amountPaise != null && amountPaise > 0 ? (amountPaise / 100).toStringAsFixed(2) : null;
  final params = <String, String>{
    "pa": upiId.trim(),
    "pn": payeeName.trim(),
    if (amountRupees != null) "am": amountRupees,
    if (amountRupees != null) "cu": "INR",
    if (referenceId.isNotEmpty) "tr": referenceId,
    if (note.trim().isNotEmpty) "tn": note.trim(),
  };
  final query = params.entries
      .map((entry) => "${entry.key}=${Uri.encodeComponent(entry.value)}")
      .join("&");
  return "upi://pay?$query";
}

String _upiReference(String value) {
  final cleaned = value.replaceAll(RegExp(r"[^A-Za-z0-9]"), "");
  return cleaned.length <= 35 ? cleaned : cleaned.substring(0, 35);
}
