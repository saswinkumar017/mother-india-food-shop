import "package:intl/intl.dart";

/// Small, pure helpers shared by the admin customer and campaign screens.
/// They live outside the widgets so behaviour such as search, schedule text
/// and audience filtering can be unit tested without a network or a device.

String adminDateLabel(Object? value, {String pattern = "d MMM yyyy"}) {
  final raw = value?.toString().trim() ?? "";
  if (raw.isEmpty) return "Not set";
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return "Not set";
  return DateFormat(pattern).format(parsed.toLocal());
}

String adminScheduleLabel(Map<String, dynamic> campaign) {
  final start = adminDateLabel(campaign["startsAt"]);
  final end = adminDateLabel(campaign["endsAt"]);
  return "$start – $end";
}

String campaignSlugFor(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9]+"), "-")
      .replaceAll(RegExp(r"^-+|-+$"), "");
  return slug.isEmpty ? "festival" : slug;
}

String productSlugFor(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9]+"), "-")
      .replaceAll(RegExp(r"^-+|-+$"), "");
  return slug.isEmpty ? "product" : slug;
}

/// Case-insensitive search across the English name, Tamil name and tags.
bool matchesProductQuery(Map<String, dynamic> product, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final tags = ((product["tags"] as List?) ?? const []).join(" ").toLowerCase();
  return (product["name"] as String? ?? "").toLowerCase().contains(needle) ||
      (product["nameTa"] as String? ?? "").toLowerCase().contains(needle) ||
      tags.contains(needle);
}

/// The fields the mobile editor owns. A new product also gets a slug; an
/// existing product keeps the slug it already has, so shared links keep
/// working after a rename. Fields the editor does not expose (Tamil
/// description, tags, featured flag) are left untouched by the partial update.
Map<String, dynamic> productPayloadFor({
  Map<String, dynamic>? existing,
  required String name,
  required String nameTa,
  required String description,
  required String categoryId,
  required int pricePaise,
  int? regularPricePaise,
  required String imageUrl,
  required bool isAvailable,
}) {
  return {
    if (existing == null) "slug": productSlugFor(name),
    "name": name.trim(),
    "nameTa": nameTa.trim(),
    "description": description.trim(),
    "categoryId": categoryId,
    "pricePaise": pricePaise,
    "regularPricePaise": regularPricePaise,
    "imageUrl": imageUrl.trim(),
    "isAvailable": isAvailable,
    // New products go to the end of the menu; an existing product keeps its
    // position. The API default would otherwise be 0 and jump the queue.
    "sortOrder": (existing?["sortOrder"] as num?)?.toInt() ?? 99,
  };
}

/// The whole offer record: the API validates create requests strictly and the
/// editor must not drop a schedule, banner or product list it does not show.
Map<String, dynamic> offerPayloadFor({
  Map<String, dynamic>? existing,
  required String title,
  required String titleTa,
  required String description,
  required String audience,
  required String kind,
  int? percentBps,
  int? flatOffPaise,
  required bool isActive,
  required DateTime now,
}) {
  return {
    "title": title.trim(),
    "titleTa": titleTa.trim(),
    "description": description.trim(),
    "audience": audience,
    "kind": kind,
    "percentBps": kind == "percent" ? percentBps : null,
    "flatOffPaise": kind == "flat" ? flatOffPaise : null,
    "productIds": (existing?["productIds"] as List?) ?? const <dynamic>[],
    "startsAt": existing?["startsAt"] ?? now.toUtc().toIso8601String(),
    "endsAt": existing?["endsAt"] ?? "2099-12-31T23:59:59+05:30",
    "isActive": isActive,
    "bannerImageUrl": existing?["bannerImageUrl"] ?? "/images/hero-festive-sweets.jpg",
    "sortOrder": (existing?["sortOrder"] as num?)?.toInt() ?? 99,
  };
}

/// Case-insensitive name/phone match. Phone matching ignores spaces, dashes
/// and country-code punctuation, so entering the last digits is enough.
bool matchesCustomerQuery(Map<String, dynamic> customer, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final name = (customer["name"] ?? "").toString().toLowerCase();
  final phone = (customer["phone"] ?? "").toString().toLowerCase();
  if (name.contains(needle) || phone.contains(needle)) return true;
  final needleDigits = needle.replaceAll(RegExp(r"\D"), "");
  if (needleDigits.isEmpty) return false;
  return phone.replaceAll(RegExp(r"\D"), "").contains(needleDigits);
}

/// `admin`, `regular` or `pending`. A row that is active but not explicitly an
/// admin is treated as a regular, matching the shop's role model.
String customerRoleOf(Map<String, dynamic> customer) {
  if (customer["role"] == "admin") return "admin";
  return customer["isActive"] == true ? "regular" : "pending";
}

String customerRoleLabel(Map<String, dynamic> customer) => switch (customerRoleOf(customer)) {
      "admin" => "ADMIN",
      "regular" => "REGULAR",
      _ => "PENDING",
    };

String campaignStatusOf(Map<String, dynamic> campaign) =>
    campaign["status"] == "published" ? "live" : "draft";

String campaignSectionLabel(String? type) => switch (type) {
      "productCarousel" => "Product carousel",
      "offerGrid" => "Offer grid",
      "regularOffers" => "Member offers",
      "textBlock" => "Text block",
      "banner" => "Banner",
      _ => "Section",
    };

/// The sections a customer in the chosen audience would see. The member-offer
/// block is the only audience-aware section today; guests never receive it.
List<Map<String, dynamic>> campaignSectionsFor(Map<String, dynamic> campaign, {required bool asMember}) {
  final raw = (campaign["sections"] as List?) ?? const [];
  final sections = <Map<String, dynamic>>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final section = item.map((key, value) => MapEntry(key.toString(), value));
    if (!asMember && section["type"] == "regularOffers") continue;
    sections.add(section);
  }
  return sections;
}
