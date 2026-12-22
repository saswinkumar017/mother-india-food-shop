/// Contact and payment helpers shared by the customer and admin screens.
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

final _upiPattern = RegExp(r"^[A-Za-z0-9._-]{2,}@[A-Za-z]{2,}$");

/// True for a single-`@` VPA such as `name@bank`.
bool isValidUpiId(String? value) {
  final text = (value ?? "").trim();
  return _upiPattern.hasMatch(text);
}

/// A `upi://pay` intent with the payee and an optional reference note.
/// Deliberately never includes an amount: the customer pays at the counter.
String upiPayUri({required String upiId, required String payeeName, String note = ""}) {
  final params = <String, String>{
    "pa": upiId.trim(),
    "pn": payeeName.trim(),
    if (note.trim().isNotEmpty) "tn": note.trim(),
  };
  final query = params.entries
      .map((entry) => "${entry.key}=${Uri.encodeComponent(entry.value)}")
      .join("&");
  return "upi://pay?$query";
}
